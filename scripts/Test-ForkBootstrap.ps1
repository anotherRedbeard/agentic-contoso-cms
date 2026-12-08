#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
$fixtureRoot = Join-Path ([IO.Path]::GetTempPath()) "Contoso.Fork.$([guid]::NewGuid().ToString('N'))"
$infra = Join-Path $fixtureRoot 'infra'
[IO.Directory]::CreateDirectory($infra) > $null
Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'infra/Initialize-Fork.ps1') -Destination $infra
Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'infra/Configure-GitHub.ps1') -Destination (Join-Path $infra 'Configure-GitHub.Real.ps1')
Copy-Item -LiteralPath (Join-Path (Split-Path $PSScriptRoot -Parent) 'infra/ci-variables.json') -Destination $infra
$bootstrap = Join-Path $infra 'Initialize-Fork.ps1'
$stateFile = Join-Path $fixtureRoot '.contoso/onboarding.json'
$parametersFile = Join-Path $fixtureRoot '.contoso/bootstrap.parameters.json'
$webPath = Join-Path $fixtureRoot 'website'
[IO.Directory]::CreateDirectory((Join-Path $webPath 'scripts')) > $null
[IO.File]::WriteAllText((Join-Path $infra 'Initialize-Azure.ps1'), @'
param($DeploymentName, $SqlClientAssemblyPath, [switch] $UseManagedSqlNetworking)
if ($UseManagedSqlNetworking) { $fixture.Calls.Add('managed-sql-networking') }
$fixture.Calls.Add('initialize-sql-secrets')
'@)
[IO.File]::WriteAllText((Join-Path $infra 'Configure-GitHub.ps1'), @'
param($DeploymentName)
$fixture.Calls.Add('configure-github')
'@)
[IO.File]::WriteAllText((Join-Path $webPath 'scripts/Test-Website.ps1'), @'
param($WebBaseUrl, $CmsBaseUrl)
$fixture.Calls.Add('website-smoke')
if ($WebBaseUrl -ne 'https://web.fork.example' -or $CmsBaseUrl -ne 'https://cms.fork.example') {
    throw 'Smoke check targeted the wrong apps.'
}
'@)
$fixture = @{
    Calls = [Collections.Generic.List[string]]::new()
    Commands = [Collections.Generic.List[string]]::new()
    Variables = [Collections.Generic.List[object]]::new()
    Origin = 'https://github.com/developer/cms-fork.git'
    Subscription = 'fork-subscription'
    ExistingGroup = $false
    OwnedGroup = $false
    GroupLocation = 'eastus2'
    DeploymentExists = $false
    DefaultOidc = $true
    FailPreview = $false
    FailCmsDeploy = $false
    LeakLocalDatabase = $false
    RetainInstallSettings = $false
    OmitFreeSqlOutput = $false
}

function git {
    $global:LASTEXITCODE = 0
    if ($args[1] -eq $webPath) { 'https://github.com/developer/web-fork.git' } else { $fixture.Origin }
}

function dotnet {
    $global:LASTEXITCODE = 0
    if ($args[0] -eq '--version') { return '10.0.100' }
    if ($args[0] -ne 'publish') { throw 'Unexpected dotnet operation.' }
    $publish = $args[[array]::IndexOf($args, '--output') + 1]
    [IO.Directory]::CreateDirectory($publish) > $null
    [IO.File]::WriteAllText((Join-Path $publish 'application.dll'), 'test artifact')
    [IO.File]::WriteAllText((Join-Path $publish 'appsettings.Development.json'), '{}')
    if ($fixture.LeakLocalDatabase) { [IO.File]::WriteAllText((Join-Path $publish 'local.db'), 'local state') }
}

function Invoke-RestMethod {
    param($Uri, $TimeoutSec)
    if ($Uri -notlike 'https://cms.fork.example/umbraco/delivery/*') { throw 'Unexpected catalog URL.' }
    $fixture.Calls.Add('catalog-ready')
    @{ total = 3; items = @(@{ id = 'product' }) }
}

function Invoke-WebRequest {
    param($Uri, $TimeoutSec)
    if ($Uri -ne 'https://web.fork.example/') { throw 'Unexpected website URL.' }
    @{ StatusCode = 200 }
}

function gh {
    $global:LASTEXITCODE = 0
    $fixture.Calls.Add("gh $($args -join ' ')")
    if ($args[0] -eq 'variable') {
        $fixture.Variables.Add(@{ name = $args[2]; repository = $args[4]; environment = $args[6]; value = $args[8] })
        return
    }
    $endpoint = @($args | Where-Object { $_ -like 'repos/*' })[0]
    if ($endpoint -like '*/deployment-branch-policies') { return '[{"branch_policies":[{"name":"main","type":"branch"}]}]' }
    if ($endpoint -like '*/environments') { return @('dev', 'dev-infra') }
    if ($endpoint -like '*/environments/*') { return 'true' }
    $repository = if ($args[1] -like 'repos/developer/cms-fork*') { 'cms-fork' } else { 'web-fork' }
    if ($args[1] -like '*/actions/oidc/customization/sub') {
        return (@{ use_default = $fixture.DefaultOidc; sub_claim_prefix = "repo:developer@1/$repository@42" } | ConvertTo-Json)
    }
    $upstream = if ($repository -eq 'cms-fork') { 'agentic-contoso-cms' } else { 'agentic-contoso-web' }
    @{ fork = $true; id = 42; name = $repository; full_name = "developer/$repository"
        source = @{ full_name = "anotherRedbeard/$upstream" }; permissions = @{ admin = $true }
    } | ConvertTo-Json
}

function az {
    $global:LASTEXITCODE = 0
    $command = $args[0..([Math]::Min(2, $args.Count - 1))] -join ' '
    $fixture.Calls.Add($command)
    $fixture.Commands.Add($args -join ' ')
    switch ($command) {
        'account show -o' { return (@{ id = $fixture.Subscription; name = 'Developer subscription' } | ConvertTo-Json) }
        'account show --query' { return $fixture.Subscription }
        'ad signed-in-user show' { return '{"id":"operator-id","displayName":"Workshop Operator"}' }
        'group exists --name' { return $fixture.ExistingGroup.ToString().ToLowerInvariant() }
        'group show --name' {
            $tags = if ($fixture.OwnedGroup) {
                @{ 'contoso-cms-repository' = 'developer/cms-fork'; 'contoso-web-repository' = 'developer/web-fork'; 'operator-policy-tag' = 'retained' }
            } else { @{} }
            return (@{ location = $fixture.GroupLocation; tags = $tags } | ConvertTo-Json)
        }
        'bicep build --file' { return '{}' }
        'deployment sub what-if' {
            if ($fixture.FailPreview) { $global:LASTEXITCODE = 1 }
            return
        }
        'deployment sub create' { return 'Succeeded' }
        'deployment sub list' {
            if ($fixture.DeploymentExists) { return 'contoso-42-bootstrap' }
            return
        }
        'deployment sub show' {
            $inputs = (Get-Content $parametersFile -Raw | ConvertFrom-Json -AsHashtable).parameters
            $ciParameters = @{}
            foreach ($key in $inputs.Keys) { $ciParameters[$key] = $inputs[$key].value }
            if ($fixture.OmitFreeSqlOutput) { $ciParameters.Remove('useFreeSqlDatabase') }
            return (@{ properties = @{ provisioningState = 'Succeeded'; outputs = @{
                resourceGroup = @{ value = 'rg-contoso-42' }
                ciParameters = @{ value = $ciParameters }
                hosting = @{ value = @{
                    cmsRepository = 'developer/cms-fork'; webRepository = 'developer/web-fork'
                    subscriptionId = 'fork-subscription'; tenantId = 'fork-tenant'; infraDeployClientId = 'infra-client'
                    cms = @{ appName = 'app-contoso-42-cms'; hostName = 'cms.fork.example'; deployClientId = 'cms-client' }
                    web = @{ appName = 'app-contoso-42-web'; hostName = 'web.fork.example'; deployClientId = 'web-client' }
                    sqlServerName = 'sql-contoso-42'; keyVaultName = 'kv-contoso-42'
                } }
            } } } | ConvertTo-Json -Depth 10)
        }
        'webapp stop -g' { return }
        'webapp start -g' { return }
        'webapp deploy --resource-group' {
            $archive = $args[[array]::IndexOf($args, '--src-path') + 1]
            $zip = [IO.Compression.ZipFile]::OpenRead($archive)
            try {
                if ('appsettings.Development.json' -in $zip.Entries.FullName) { throw 'Deployed Development configuration.' }
            }
            finally { $zip.Dispose() }
            if ($fixture.FailCmsDeploy -and $args[[array]::IndexOf($args, '--name') + 1] -eq 'app-contoso-42-cms') {
                $global:LASTEXITCODE = 1
            }
            return
        }
        'webapp config appsettings' {
            $settings = @(@{ name = 'Umbraco__CMS__Unattended__InstallUnattended'; value = 'False' })
            if ($fixture.RetainInstallSettings) { $settings += @{ name = 'Umbraco__CMS__Unattended__UnattendedUserPassword'; value = 'reference' } }
            return (ConvertTo-Json -InputObject $settings)
        }
        'sql server firewall-rule' {
            if ($args[3] -eq 'list') {
                return '[{"name":"setup-operator"},{"name":"runtime-app-rule"}]'
            }
            if ($args[3] -ne 'delete' -or $args[[array]::IndexOf($args, '--name') + 1] -ne 'setup-operator') {
                throw 'Only the exact setup-operator rule may be deleted.'
            }
            return
        }
        default { throw "Unexpected Azure command in bootstrap test: $command" }
    }
}

function Assert-Blocked([scriptblock] $Action, [string] $Message, [switch] $AfterApply) {
    $fixture.Calls.Clear()
    try { & $Action }
    catch {
        if ($_.Exception.Message -like "*$Message*") {
            if (!$AfterApply -and 'deployment sub create' -in $fixture.Calls) { throw 'A rejected bootstrap must not deploy.' }
            return
        }
        throw
    }
    throw "Expected rejection: $Message"
}

$plan = @{
    Stage = 'Plan'; SubscriptionId = 'fork-subscription'
    WebRepository = 'developer/web-fork'; OperatorIpAddress = '203.0.113.7'
    Confirm = $false
}
try {
    $fixture.Origin = 'https://github.com/anotherRedbeard/agentic-contoso-cms.git'
    Assert-Blocked { & $bootstrap @plan } 'upstream'
    if ($fixture.Calls.Count -or (Test-Path $stateFile)) { throw 'Upstream rejection must precede cloud/API calls and local state creation.' }
    $fixture.Origin = 'git@github.com:developer/cms-fork.git'

    $fixture.Subscription = 'another-subscription'
    Assert-Blocked { & $bootstrap @plan } 'Active Azure subscription differs'
    $fixture.Subscription = 'fork-subscription'

    $fixture.DefaultOidc = $false
    Assert-Blocked { & $bootstrap @plan } 'custom OIDC'
    $fixture.DefaultOidc = $true

    $fixture.ExistingGroup = $true
    Assert-Blocked { & $bootstrap @plan } 'not owned by this fork'
    $fixture.ExistingGroup = $false

    foreach ($ip in @('10.1.2.3', '172.20.1.1', '192.168.1.1', '169.254.1.1', '100.64.1.1', '224.1.2.3', '0.0.0.0', '203.0.113.7/32')) {
        $invalid = $plan.Clone()
        $invalid.OperatorIpAddress = $ip
        Assert-Blocked { & $bootstrap @invalid } 'exact public IPv4'
    }

    $fixture.Calls.Clear()
    & $bootstrap @plan
    if ('deployment sub create' -in $fixture.Calls) { throw 'Plan must never provision.' }
    $parameters = (Get-Content $parametersFile -Raw | ConvertFrom-Json -AsHashtable).parameters
    if ($parameters.resourceGroupName.value -ne 'rg-contoso-42' -or
        $parameters.sqlServerName.value -ne 'sql-contoso-42' -or
        $parameters.insightsName.value -ne 'appi-contoso-42-cms' -or
        $parameters.cmsRepository.value -ne 'developer/cms-fork' -or
        $parameters.cmsOidcSubjectPrefix.value -ne 'repo:developer@1/cms-fork@42' -or
        !$parameters.initializeCms.value) { throw 'Plan did not isolate fork names, trust and first-install configuration.' }

    $savedPlan = Get-Content -LiteralPath $stateFile -Raw
    Assert-Blocked { & $bootstrap -Stage Plan -Location westus3 -Confirm:$false } 'silently retarget'
    Assert-Blocked { & $bootstrap -Stage Plan -UseFreeSqlDatabase -Confirm:$false } 'silently retarget'
    Assert-Blocked { & $bootstrap -Stage Provision -Replan -Confirm:$false } 'only supported by Stage Plan'
    Assert-Blocked { & $bootstrap -Stage Plan -Replan -SubscriptionId another-subscription -Confirm:$false } 'silently retarget'
    $fixture.ExistingGroup = $true
    $fixture.OwnedGroup = $true
    Assert-Blocked { & $bootstrap -Stage Plan -Replan -Location westus3 -Confirm:$false } 'resource group to be absent'
    $fixture.ExistingGroup = $false
    $fixture.DeploymentExists = $true
    Assert-Blocked { & $bootstrap -Stage Plan -Replan -Location westus3 -Confirm:$false } 'deployment already exists'
    $fixture.DeploymentExists = $false
    if ((Get-Content -LiteralPath $stateFile -Raw) -ne $savedPlan) { throw 'Rejected replans must preserve saved targets.' }
    $fixture.Calls.Clear()
    & $bootstrap -Stage Plan -Replan -Location westus3 -SqlLocation westus3 -UseFreeSqlDatabase -Confirm:$false
    $parameters = (Get-Content $parametersFile -Raw | ConvertFrom-Json -AsHashtable).parameters
    if ($parameters.location.value -ne 'westus3' -or $parameters.sqlLocation.value -ne 'westus3' -or
        $parameters.useFreeSqlDatabase.value -isnot [bool] -or !$parameters.useFreeSqlDatabase.value -or
        'deployment sub create' -in $fixture.Calls) {
        throw 'An explicit never-provisioned replan must persist regions/free SQL without deploying.'
    }
    $fixture.GroupLocation = 'westus3'
    Assert-Blocked { & $bootstrap -Stage Provision -UseFreeSqlDatabase:$false -Confirm:$false } 'silently retarget'

    Assert-Blocked { & $bootstrap -Stage Provision -SubscriptionId another-subscription -Confirm:$false } 'silently retarget'
    Assert-Blocked { & $bootstrap -Stage Provision -OperatorIpAddress 203.0.113.8 -Confirm:$false } 'only through Stage Plan'
    & $bootstrap -Stage Plan -OperatorIpAddress 203.0.113.8 -Confirm:$false
    if ((Get-Content $stateFile -Raw | ConvertFrom-Json).operatorIpAddress -ne '203.0.113.8') {
        throw 'An approved pre-initialization Plan must support exact setup-IP correction.'
    }
    Assert-Blocked { & $bootstrap -Stage Initialize -Confirm:$false } 'Run Provision successfully'
    $fixture.FailPreview = $true
    Assert-Blocked { & $bootstrap -Stage Provision -Confirm:$false } 'failed'
    $fixture.FailPreview = $false

    $fixture.Calls.Clear()
    & $bootstrap -Stage Provision -WhatIf
    if ('deployment sub create' -in $fixture.Calls) { throw 'PowerShell WhatIf must never provision.' }

    $fixture.Calls.Clear()
    & $bootstrap -Stage Provision -Confirm:$false
    if ($fixture.Calls.IndexOf('deployment sub what-if') -ge $fixture.Calls.IndexOf('deployment sub create') -or
        'deployment sub create' -notin $fixture.Calls) { throw 'Provision must preview successfully before applying.' }
    Assert-Blocked { & $bootstrap -Stage Plan -Replan -Location eastus2 -Confirm:$false } 'never-provisioned'

    Assert-Blocked { & $bootstrap -Stage Finalize -Confirm:$false } 'Complete Stage Initialize'

    $initialize = @{ Stage = 'Initialize'; WebPath = $webPath; SqlClientAssemblyPath = 'mock-sql-client.dll'; UseManagedSqlNetworking = $true; Confirm = $false }
    $fixture.LeakLocalDatabase = $true
    Assert-Blocked { & $bootstrap @initialize } 'Refusing to deploy local database'
    if ('webapp stop -g' -in $fixture.Calls) { throw 'Local-state rejection must precede app downtime.' }
    $fixture.LeakLocalDatabase = $false

    $fixture.FailCmsDeploy = $true
    Assert-Blocked { & $bootstrap @initialize } 'az webapp failed'
    if ('webapp start -g' -notin $fixture.Calls -or (Get-Content $stateFile -Raw | ConvertFrom-Json).initialized) {
        throw 'A failed CMS upload must restart the app and leave initialization incomplete.'
    }
    $fixture.FailCmsDeploy = $false

    $fixture.Calls.Clear()
    & $bootstrap @initialize
    if ('managed-sql-networking' -notin $fixture.Calls -or
        $fixture.Calls.IndexOf('initialize-sql-secrets') -ge $fixture.Calls.IndexOf('webapp stop -g') -or
        $fixture.Calls.IndexOf('catalog-ready') -le $fixture.Calls.IndexOf('webapp start -g') -or
        $fixture.Calls.IndexOf('website-smoke') -le $fixture.Calls.IndexOf('catalog-ready') -or
        !(Get-Content $stateFile -Raw | ConvertFrom-Json).initialized) {
        throw 'First initialization must bootstrap SQL, deploy/start CMS, verify catalog, then deploy/test website before saving completion.'
    }
    Assert-Blocked { & $bootstrap -Stage Provision -Confirm:$false } 'already initialized'
    Assert-Blocked { & $bootstrap -Stage Plan -OperatorIpAddress 203.0.113.9 -Confirm:$false } 'only through Stage Plan'

    $fixture.Calls.Clear()
    & $bootstrap -Stage Initialize -Confirm:$false
    if (@($fixture.Calls | Where-Object { $_ -like 'deployment sub create*' -or $_ -like 'sql *' -or $_ -like 'webapp *' }).Count) {
        throw 'Repeated initialization must not reset hosted state or redeploy.'
    }
    $fixture.ExistingGroup = $true
    $fixture.OwnedGroup = $true
    & $bootstrap -Stage Plan -Confirm:$false
    $parameters = (Get-Content $parametersFile -Raw | ConvertFrom-Json -AsHashtable).parameters
    if ($parameters.initializeCms.value -or $parameters.operatorIpAddress.value -or
        $parameters.resourceGroupTags.value.'operator-policy-tag' -ne 'retained') {
        throw 'Resume must keep installation/setup access disabled and preserve operator-owned tags.'
    }

    $fixture.RetainInstallSettings = $true
    Assert-Blocked { & $bootstrap -Stage Finalize -Confirm:$false } 'retained first-install settings' -AfterApply
    if ('configure-github' -in $fixture.Calls -or (Get-Content $stateFile -Raw | ConvertFrom-Json).finalized -or
        !@($fixture.Commands | Where-Object { $_ -like 'sql server firewall-rule delete*--name setup-operator*' }).Count) {
        throw 'Retained credentials must block GitHub/completion while still removing temporary SQL access.'
    }
    $fixture.RetainInstallSettings = $false
    $fixture.Calls.Clear()
    & $bootstrap -Stage Finalize -Confirm:$false
    if ($fixture.Calls.IndexOf('configure-github') -le $fixture.Calls.IndexOf('sql server firewall-rule') -or
        !(Get-Content $stateFile -Raw | ConvertFrom-Json).finalized) {
        throw 'Finalize must harden and remove setup SQL access before configuring GitHub and saving completion.'
    }
    $fixture.Calls.Clear()
    & $bootstrap -Stage Verify -Confirm:$false
    if (@($fixture.Calls | Where-Object { $_ -like '* create' -or $_ -eq 'configure-github' }).Count) { throw 'Verify must not mutate cloud resources.' }

    $configure = Join-Path $infra 'Configure-GitHub.Real.ps1'
    $fixture.Origin = 'https://github.com/another-owner/another-cms.git'
    Assert-Blocked { & $configure -DeploymentName contoso-42-bootstrap } 'another CMS repository'
    if ($fixture.Variables.Count) { throw 'A foreign checkout must not modify GitHub variables.' }
    $fixture.Origin = 'https://github.com/developer/cms-fork.git'
    & $configure -DeploymentName contoso-42-bootstrap
    $infraVariables = @($fixture.Variables | Where-Object { $_.repository -eq 'developer/cms-fork' -and $_.environment -eq 'dev-infra' })
    $cmsVariables = @($fixture.Variables | Where-Object { $_.repository -eq 'developer/cms-fork' -and $_.environment -eq 'dev' })
    $webVariables = @($fixture.Variables | Where-Object { $_.repository -eq 'developer/web-fork' -and $_.environment -eq 'dev' })
    $mapping = Get-Content (Join-Path $infra 'ci-variables.json') -Raw | ConvertFrom-Json -AsHashtable
    if ($infraVariables.Count -ne ($mapping.Count + 5) -or $cmsVariables.Count -ne 5 -or $webVariables.Count -ne 5 -or
        ($infraVariables | Where-Object name -eq 'AZURE_DEPLOYMENT_NAME').value -ne 'contoso-42-bootstrap-ci' -or
        ($infraVariables | Where-Object name -eq 'AZURE_CMS_OIDC_SUBJECT_PREFIX').value -ne 'repo:developer@1/cms-fork@42' -or
        ([string]($infraVariables | Where-Object name -eq 'AZURE_SQL_USE_FREE_LIMIT').value) -ine 'true' -or
        ($cmsVariables | Where-Object name -eq 'AZURE_CLIENT_ID').value -ne 'cms-client' -or
        ($webVariables | Where-Object name -eq 'AZURE_CLIENT_ID').value -ne 'web-client') {
        throw 'GitHub variables must match the complete fork-specific infrastructure/app contract.'
    }
    $fixture.OmitFreeSqlOutput = $true
    $fixture.Variables.Clear()
    & $configure -DeploymentName contoso-42-bootstrap
    $legacyInfraVariables = @($fixture.Variables | Where-Object { $_.repository -eq 'developer/cms-fork' -and $_.environment -eq 'dev-infra' })
    if ($legacyInfraVariables.Count -ne ($mapping.Count + 4) -or
        @($legacyInfraVariables | Where-Object name -eq 'AZURE_SQL_USE_FREE_LIMIT').Count) {
        throw 'Older bootstrap outputs must configure GitHub without inventing a SQL billing choice.'
    }
    Write-Host 'PASS: fork/target/OIDC guards; safe pre-provision replan; paid/free and legacy GitHub handoff; exact-IP recovery; preview/WhatIf; artifact isolation; initialization/hardening; safe resume.'
}
finally { Remove-Item -LiteralPath $fixtureRoot -Recurse -Force }
