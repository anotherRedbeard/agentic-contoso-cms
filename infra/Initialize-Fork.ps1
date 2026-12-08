#Requires -Version 7.0
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidateSet('Plan', 'Provision', 'Initialize', 'Finalize', 'Verify')]
    [string] $Stage = 'Plan',
    [string] $SubscriptionId,
    [string] $WebRepository,
    [string] $EnvironmentName,
    [string] $Location,
    [string] $SqlLocation,
    [switch] $UseFreeSqlDatabase,
    [switch] $Replan,
    [string] $OperatorIpAddress,
    [string] $WebPath,
    [switch] $UseManagedSqlNetworking,
    [string] $SqlClientAssemblyPath
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot -Parent
$directory = Join-Path $root '.contoso'
$stateFile = Join-Path $directory 'onboarding.json'
$parametersFile = Join-Path $directory 'bootstrap.parameters.json'

function Invoke-Checked([string] $Tool, [string[]] $Arguments) {
    & $Tool @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Tool $($Arguments[0]) failed. Stop and resolve the error before continuing." }
}

function Invoke-Json([string] $Tool, [string[]] $Arguments) {
    $result = Invoke-Checked $Tool $Arguments
    $result | ConvertFrom-Json -AsHashtable
}

function Get-Origin([string] $Path) {
    $origin = Invoke-Checked git @('-C', $Path, 'remote', 'get-url', 'origin')
    if ($origin -notmatch '^(https://github\.com/|git@github\.com:)([^/]+/[^/]+?)(?:\.git)?/?$') {
        throw 'Use a GitHub.com HTTPS or SSH origin remote pointing to your fork.'
    }
    $Matches[2]
}

function Get-Fork([string] $Repository, [string] $Upstream) {
    if ($Repository -ieq $Upstream) { throw 'Refusing to bootstrap the upstream repository. Clone your own fork first.' }
    $repositoryInfo = Invoke-Json gh @('api', "repos/$Repository")
    if (!$repositoryInfo.fork -or $repositoryInfo.source.full_name -ine $Upstream -or !$repositoryInfo.permissions.admin) {
        throw "$Repository must be a fork of $Upstream that you administer."
    }
    $repositoryInfo
}

function Get-SubjectPrefix([string] $Repository) {
    $oidc = Invoke-Json gh @('api', "repos/$Repository/actions/oidc/customization/sub")
    if (!$oidc.use_default -or !$oidc.sub_claim_prefix) {
        throw "Review custom OIDC settings for $Repository; this bootstrap requires the GitHub default subject."
    }
    $oidc.sub_claim_prefix
}

function Save-State {
    [IO.Directory]::CreateDirectory($directory) > $null
    [IO.File]::WriteAllText($stateFile, ($state | ConvertTo-Json -Depth 10))
}

function Get-Deployment {
    $deployment = Invoke-Json az @('deployment', 'sub', 'show', '--name', $state.deploymentName, '-o', 'json')
    if ($deployment.properties.provisioningState -ne 'Succeeded') { throw 'Provision this fork successfully first.' }
    $outputs = $deployment.properties.outputs
    if ($outputs.hosting.value.cmsRepository -ine $cms.full_name -or
        $outputs.hosting.value.webRepository -ine $web.full_name -or
        $outputs.resourceGroup.value -ne $groupName) {
        throw 'Deployment outputs do not match this fork pair and resource group.'
    }
    $outputs.hosting.value
}

function Wait-ForCatalog([string] $BaseUrl, [bool] $RequireSamples) {
    for ($attempt = 0; $attempt -lt 24; $attempt++) {
        try {
            $catalog = Invoke-RestMethod "$BaseUrl/umbraco/delivery/api/v2/content?filter=contentType:product&take=100" -TimeoutSec 10
            if ($null -ne $catalog.total -and $null -ne $catalog.items -and (!$RequireSamples -or $catalog.total -ge 3)) {
                return
            }
        }
        catch { }
        Start-Sleep -Seconds 10
    }
    throw 'The hosted catalog is not ready. Inspect application logs; do not reset SQL or enable installation on an existing site.'
}

function Publish-App([string] $RepositoryPath, [string] $Project, [string] $AppName, [bool] $IsCms) {
    $artifacts = Join-Path $directory "artifacts/$([guid]::NewGuid().ToString('N'))"
    $publish = Join-Path $artifacts 'publish'
    $archive = Join-Path $artifacts 'application.zip'
    Invoke-Checked dotnet @('publish', (Join-Path $RepositoryPath "src/$Project"), '--configuration', 'Release',
        '--runtime', 'linux-x64', '--self-contained', 'false', '--output', $publish)
    Remove-Item -LiteralPath (Join-Path $publish 'appsettings.Development.json') -ErrorAction SilentlyContinue
    $localState = Get-ChildItem $publish -Recurse -File | Where-Object {
        $_.Name -match '\.(db(-wal|-shm)?|sqlite3?|key)$|^appsettings\.Local\.json$' -or
        $_.FullName -match '[/\\]umbraco[/\\]Data[/\\]|[/\\]wwwroot[/\\]media[/\\]'
    }
    if ($localState) { throw 'Refusing to deploy local database, media, keys or configuration.' }
    [IO.Compression.ZipFile]::CreateFromDirectory($publish, $archive)
    $arguments = @('webapp', 'deploy', '--resource-group', $groupName, '--name', $AppName,
        '--src-path', $archive, '--type', 'zip', '--clean', 'true', '--timeout', '600000', '--output', 'none')
    if ($IsCms) {
        Invoke-Checked az @('webapp', 'stop', '-g', $groupName, '-n', $AppName, '-o', 'none')
        try { Invoke-Checked az ($arguments + @('--restart', 'false', '--track-status', 'false')) }
        finally { Invoke-Checked az @('webapp', 'start', '-g', $groupName, '-n', $AppName, '-o', 'none') }
    }
    else { Invoke-Checked az ($arguments + @('--restart', 'true')) }
}

$cmsRepository = Get-Origin $root
$cms = Get-Fork $cmsRepository 'anotherRedbeard/agentic-contoso-cms'
$state = if (Test-Path -LiteralPath $stateFile) { Get-Content $stateFile -Raw | ConvertFrom-Json -AsHashtable } else { $null }
if ($state -and $state.cmsRepository -ine $cms.full_name) { throw 'Saved onboarding belongs to another fork.' }
if (!$state -and $Stage -ne 'Plan') { throw 'Run Stage Plan with your subscription and website fork first.' }
if ($Replan -and ($Stage -ne 'Plan' -or !$state -or $state.initialized -or $state.finalized -or
    $state.ContainsKey('provisionedOperatorIpAddress'))) {
    throw 'Replan is only supported by Stage Plan for an existing, never-provisioned plan.'
}
if ($state -and !$state.ContainsKey('useFreeSqlDatabase')) { $state.useFreeSqlDatabase = $false }
$replanned = @{}
foreach ($entry in @{
    subscriptionId = $SubscriptionId; webRepository = $WebRepository; environmentName = $EnvironmentName
    location = $Location; sqlLocation = $SqlLocation
}.GetEnumerator()) {
    if ($state -and $entry.Value -and $entry.Value -ine $state[$entry.Key]) {
        if ($Replan -and $entry.Key -in @('location', 'sqlLocation')) {
            $replanned[$entry.Key] = $entry.Value
        }
        else { throw "Saved $($entry.Key) differs. Do not silently retarget or replace an existing environment." }
    }
    if ($state -and $OperatorIpAddress -and $OperatorIpAddress -ne $state.operatorIpAddress) {
        if ($Stage -ne 'Plan' -or $state.initialized -or $state.finalized) {
            throw 'Change the setup IP only through Stage Plan before initialization, then review and rerun Provision.'
        }
        $state.operatorIpAddress = $OperatorIpAddress
    }
}
if ($state -and $PSBoundParameters.ContainsKey('UseFreeSqlDatabase') -and
    $UseFreeSqlDatabase.IsPresent -ne $state.useFreeSqlDatabase) {
    if (!$Replan) { throw 'Saved SQL free-limit choice differs. Do not silently retarget an existing environment.' }
    $replanned.useFreeSqlDatabase = $UseFreeSqlDatabase.IsPresent
}
if (!$state) {
    if (!$SubscriptionId -or !$WebRepository -or !$OperatorIpAddress) {
        throw 'Plan requires SubscriptionId, WebRepository and the exact public IPv4 OperatorIpAddress for temporary SQL setup.'
    }
    $state = @{
        subscriptionId = $SubscriptionId; cmsRepository = $cms.full_name; webRepository = $WebRepository
        environmentName = $(if ($EnvironmentName) { $EnvironmentName } else { "contoso-$($cms.id)" })
        location = $(if ($Location) { $Location } else { 'eastus2' })
        sqlLocation = $(if ($SqlLocation) { $SqlLocation } elseif ($Location) { $Location } else { 'eastus2' })
        useFreeSqlDatabase = $UseFreeSqlDatabase.IsPresent
        operatorIpAddress = $OperatorIpAddress
        sessionId = [guid]::NewGuid().ToString(); createdAt = [DateTime]::UtcNow.ToString('yyyyMMddTHHmmssZ')
        initialized = $false; finalized = $false
    }
    $state.deploymentName = "$($state.environmentName)-bootstrap"
}
if ($state.environmentName -notmatch '^[a-z][a-z0-9]*(?:-[a-z0-9]+)*$' -or
    $state.environmentName.Length -gt 18 -or $state.environmentName -eq 'contoso-dev-afee') {
    throw 'EnvironmentName must be a lowercase name up to 18 characters, without consecutive/trailing hyphens; upstream names are forbidden.'
}
$address = $null
if (![Net.IPAddress]::TryParse($state.operatorIpAddress, [ref] $address) -or
    $address.AddressFamily -ne [Net.Sockets.AddressFamily]::InterNetwork -or
    $address.ToString() -ne $state.operatorIpAddress -or [Net.IPAddress]::IsLoopback($address) -or
    $state.operatorIpAddress -match '^(0|10|127)\.|^169\.254\.|^172\.(1[6-9]|2\d|3[01])\.|^192\.168\.|^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\.' -or
    $address.GetAddressBytes()[0] -ge 224) { throw 'Specify one exact public IPv4 address, never a private address, range or allow-all rule.' }

$web = Get-Fork $state.webRepository 'anotherRedbeard/agentic-contoso-web'
$cmsPrefix = Get-SubjectPrefix $cms.full_name
$webPrefix = Get-SubjectPrefix $web.full_name
$account = Invoke-Json az @('account', 'show', '-o', 'json')
if ($account.id -ne $state.subscriptionId) { throw 'Active Azure subscription differs. Select the intended subscription yourself and rerun.' }
$operator = Invoke-Json az @('ad', 'signed-in-user', 'show', '-o', 'json')
if ($state.ContainsKey('deployerObjectId') -and $state.deployerObjectId -ne $operator.id) {
    throw 'The deployment operator changed. Review SQL administrator and IAM ownership rather than replacing them automatically.'
}
$state.deployerObjectId = $operator.id
$groupName = "rg-$($state.environmentName)"
$exists = Invoke-Checked az @('group', 'exists', '--name', $groupName, '-o', 'tsv')
if ($Replan) {
    if ($exists -ne 'false') { throw 'Replan requires the fork resource group to be absent; preserve and inspect existing resources.' }
    $deployments = @(Invoke-Checked az @('deployment', 'sub', 'list', '--query', "[?name=='$($state.deploymentName)'].name", '-o', 'tsv'))
    if ($deployments.Count) { throw 'A bootstrap deployment already exists. Replan cannot retarget it.' }
    foreach ($entry in $replanned.GetEnumerator()) { $state[$entry.Key] = $entry.Value }
}
$groupTags = @{}
if ($exists -eq 'true') {
    $group = Invoke-Json az @('group', 'show', '--name', $groupName, '-o', 'json')
    $groupTags = $group.tags ?? @{}
    if ($groupTags['contoso-cms-repository'] -ine $cms.full_name -or
        $groupTags['contoso-web-repository'] -ine $web.full_name -or $group.location -ne $state.location) {
        throw 'Resource group is not owned by this fork pair in the expected region. Refusing to adopt or modify it.'
    }
}
$groupTags['contoso-cms-repository'] = $cms.full_name
$groupTags['contoso-web-repository'] = $web.full_name
$initialInstall = !$state.initialized -and !$state.finalized -and $Stage -ne 'Finalize'
$parameters = @{
    resourceGroupName = $groupName; resourceGroupTags = $groupTags; environmentName = $state.environmentName
    location = $state.location; sqlLocation = $state.sqlLocation
    useFreeSqlDatabase = $state.useFreeSqlDatabase
    sqlServerName = "sql-$($state.environmentName)"; insightsName = "appi-$($state.environmentName)-cms"
    cmsRepository = $cms.full_name; webRepository = $web.full_name
    cmsOidcSubjectPrefix = $cmsPrefix; webOidcSubjectPrefix = $webPrefix
    deployedBy = $operator.displayName; deployerObjectId = $operator.id; operatorName = $operator.displayName
    sessionId = $state.sessionId; createdAt = $state.createdAt
    initializeCms = $initialInstall
    operatorIpAddress = $(if ($initialInstall) { $state.operatorIpAddress } else { '' })
}
$document = @{
    '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'
    contentVersion = '1.0.0.0'
    parameters = @{}
}
foreach ($entry in $parameters.GetEnumerator()) { $document.parameters[$entry.Key] = @{ value = $entry.Value } }
Save-State
[IO.File]::WriteAllText($parametersFile, ($document | ConvertTo-Json -Depth 10))
$deploymentArguments = @('--name', $state.deploymentName, '--location', $state.location,
    '--template-file', (Join-Path $PSScriptRoot 'main.bicep'), '--parameters', "@$parametersFile")
Write-Host "Fork pair: $($cms.full_name), $($web.full_name)"
Write-Host "Subscription: $($account.name) ($($account.id)); group: $groupName"
$sqlDescription = if ($state.useFreeSqlDatabase) { 'free-limit serverless SQL (pauses at the monthly limit; no paid overages)' } else { 'SQL S0' }
Write-Host "Regions: $($state.location); SQL: $($state.sqlLocation). Shared B2 + $sqlDescription; hosting and other usage incur charges."

if ($Stage -in @('Plan', 'Provision', 'Finalize')) {
    if ($Stage -eq 'Provision' -and ($state.initialized -or $state.finalized)) {
        throw 'First deployment is already initialized. Use normal GitHub Actions for subsequent deployments.'
    }
    if ($Stage -eq 'Finalize' -and !$state.initialized) { throw 'Complete Stage Initialize before disabling first-install settings.' }
    Invoke-Checked az @('bicep', 'build', '--file', (Join-Path $PSScriptRoot 'main.bicep'), '--stdout') > $null
    Invoke-Checked az (@('deployment', 'sub', 'what-if') + $deploymentArguments)
    if ($Stage -eq 'Plan') {
        Write-Host "Read-only cloud preview complete. Parameters/state are ignored under $directory. Review costs, policies and the preview before Provision."
        return
    }
    if (!$PSCmdlet.ShouldProcess("$($state.subscriptionId)/$groupName", "$Stage fork hosting; approved regions/SKUs only")) { return }
    Invoke-Checked az (@('deployment', 'sub', 'create') + $deploymentArguments + @('--query', 'properties.provisioningState', '-o', 'tsv'))
    if ($Stage -eq 'Provision') {
        $state.provisionedOperatorIpAddress = $state.operatorIpAddress
        Save-State
    }
}

if ($Stage -eq 'Initialize') {
    if ($state.initialized) { Write-Host 'Already initialized; no SQL, secrets or code changed. Continue with Finalize or Verify.'; return }
    if (!$state.ContainsKey('provisionedOperatorIpAddress') -or $state.provisionedOperatorIpAddress -ne $state.operatorIpAddress) {
        throw 'Run Provision successfully for the current setup IP before Initialize.'
    }
    if (!$WebPath) { $WebPath = Join-Path (Split-Path $root -Parent) $web.name }
    if ((Get-Origin $WebPath) -ine $web.full_name) { throw 'WebPath must be a local checkout of the selected website fork.' }
    $config = Get-Deployment
    if (!$SqlClientAssemblyPath -and !(Get-Module -ListAvailable SqlServer | Where-Object Version -ge ([version] '22.0.0'))) {
        throw 'Install SqlServer PowerShell module 22+ with approval, or provide SqlClientAssemblyPath as documented.'
    }
    Invoke-Checked dotnet @('--version')
    if (!$PSCmdlet.ShouldProcess("$($state.subscriptionId)/$groupName", 'Initialize hosted SQL/secrets and deploy both fork checkouts; brief app downtime')) { return }
    $initializeArguments = @{ DeploymentName = $state.deploymentName }
    if ($SqlClientAssemblyPath) { $initializeArguments.SqlClientAssemblyPath = $SqlClientAssemblyPath }
    if ($UseManagedSqlNetworking) { $initializeArguments.UseManagedSqlNetworking = $true }
    & (Join-Path $PSScriptRoot 'Initialize-Azure.ps1') @initializeArguments
    Publish-App $root 'Contoso.Cms' $config.cms.appName $true
    Wait-ForCatalog "https://$($config.cms.hostName)" $true
    Publish-App $WebPath 'Contoso.Web' $config.web.appName $false
    & (Join-Path $WebPath 'scripts/Test-Website.ps1') -WebBaseUrl "https://$($config.web.hostName)" -CmsBaseUrl "https://$($config.cms.hostName)"
    $state.initialized = $true
    Save-State
    Write-Host 'First hosted deployment verified. Run Finalize now to remove installation settings and temporary SQL access.'
    return
}

if ($Stage -eq 'Finalize') {
    $config = Get-Deployment
    $settings = Invoke-Json az @('webapp', 'config', 'appsettings', 'list', '-g', $groupName, '-n', $config.cms.appName, '-o', 'json')
    $rules = Invoke-Json az @('sql', 'server', 'firewall-rule', 'list', '-g', $groupName, '--server', $config.sqlServerName, '-o', 'json')
    if (@($rules | Where-Object name -eq 'setup-operator').Count) {
        Invoke-Checked az @('sql', 'server', 'firewall-rule', 'delete', '-g', $groupName, '--server', $config.sqlServerName, '--name', 'setup-operator', '-o', 'none')
    }
    if (@($settings | Where-Object { $_.name -like 'Umbraco__CMS__Unattended__UnattendedUser*' }).Count -or
        @($settings | Where-Object { $_.name -eq 'Umbraco__CMS__Unattended__InstallUnattended' -and $_.value -eq 'False' }).Count -ne 1) {
        throw 'Azure retained first-install settings. Temporary SQL access was removed; review a targeted Bicep retry before enabling CI.'
    }
    & (Join-Path $PSScriptRoot 'Configure-GitHub.ps1') -DeploymentName $state.deploymentName
    $state.finalized = $true
    Save-State
}

if ($Stage -in @('Finalize', 'Verify')) {
    if (!$state.finalized) { throw 'Run Finalize before declaring onboarding complete.' }
    $config = Get-Deployment
    Wait-ForCatalog "https://$($config.cms.hostName)" $false
    $page = Invoke-WebRequest "https://$($config.web.hostName)/" -TimeoutSec 60
    if ($page.StatusCode -ne 200) { throw 'Website verification failed.' }
    Write-Host "CMS: https://$($config.cms.hostName)/umbraco"
    Write-Host "Website: https://$($config.web.hostName)"
    Write-Host "Hosted email: admin@contoso.example. Retrieve cms-admin-password privately from $($config.keyVaultName); never paste it into chat."
    Write-Host "Run and watch CMS Actions first, then website Actions. No commit, push or workflow dispatch was performed."
    Write-Host "gh workflow run build-deploy.yml --repo $($cms.full_name) --ref main"
    Write-Host "gh workflow run build-deploy.yml --repo $($web.full_name) --ref main"
}
