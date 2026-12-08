#Requires -Version 7.0
[CmdletBinding()]
param([string] $DeploymentName = 'contoso-dev')

$ErrorActionPreference = 'Stop'
$deployment = & az deployment sub show --name $DeploymentName --output json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or $deployment.properties.provisioningState -ne 'Succeeded') {
    throw 'Deploy the operator bootstrap successfully before configuring GitHub.'
}
$config = $deployment.properties.outputs.hosting.value
$resourceGroup = $deployment.properties.outputs.resourceGroup.value
$ciParameters = $deployment.properties.outputs.ciParameters.value
if (!$config.infraDeployClientId -or !$ciParameters -or !$resourceGroup) {
    throw 'Deploy the updated Bicep bootstrap before configuring GitHub.'
}
$origin = & git -C (Split-Path $PSScriptRoot -Parent) remote get-url origin
$repository = $origin -replace '^(https://github\.com/|git@github\.com:)', '' -replace '\.git/?$', '' -replace '/$', ''
if ($LASTEXITCODE -ne 0 -or $origin -notmatch '^(https://github\.com/|git@github\.com:)' -or $repository -ine $config.cmsRepository) {
    throw 'Deployment belongs to another CMS repository. Use your fork bootstrap deployment, not upstream outputs.'
}
$account = & az account show --query id --output tsv
if ($LASTEXITCODE -ne 0 -or $account -ne $config.subscriptionId) { throw 'Select the deployment subscription first.' }
$mapping = Get-Content (Join-Path $PSScriptRoot 'ci-variables.json') -Raw | ConvertFrom-Json -AsHashtable
$oidcPrefixes = @{}
foreach ($app in @('cms', 'web')) {
    $repository = $config."$($app)Repository"
    $oidc = & gh api "repos/$repository/actions/oidc/customization/sub" | ConvertFrom-Json
    if ($LASTEXITCODE -ne 0 -or !$oidc.use_default -or !$oidc.sub_claim_prefix) {
        throw "Could not resolve the default OIDC subject prefix for $repository. Review custom subject settings before configuring federation."
    }
    $oidcPrefixes["$($app)OidcSubjectPrefix"] = $oidc.sub_claim_prefix
}
$infraVariables = @{
    AZURE_CLIENT_ID = $config.infraDeployClientId
    AZURE_TENANT_ID = $config.tenantId
    AZURE_SUBSCRIPTION_ID = $config.subscriptionId
    AZURE_RESOURCE_GROUP = $resourceGroup
    AZURE_DEPLOYMENT_NAME = "$DeploymentName-ci"
}
foreach ($entry in $mapping.GetEnumerator()) {
    $value = if ($oidcPrefixes.ContainsKey($entry.Key)) { $oidcPrefixes[$entry.Key] } else { $ciParameters.($entry.Key) }
    if ($entry.Key -eq 'useFreeSqlDatabase' -and [string]::IsNullOrWhiteSpace($value)) { continue }
    if ([string]::IsNullOrWhiteSpace($value)) { throw "Missing bootstrap output $($entry.Key)." }
    $infraVariables[$entry.Value] = $value
}
$entries = @(
    @{ Repository = $config.cmsRepository; Environment = 'dev'; Variables = @{
        AZURE_CLIENT_ID = $config.cms.deployClientId
        AZURE_TENANT_ID = $config.tenantId
        AZURE_SUBSCRIPTION_ID = $config.subscriptionId
        AZURE_RESOURCE_GROUP = $resourceGroup
        AZURE_WEBAPP_NAME = $config.cms.appName
    } },
    @{ Repository = $config.webRepository; Environment = 'dev'; Variables = @{
        AZURE_CLIENT_ID = $config.web.deployClientId
        AZURE_TENANT_ID = $config.tenantId
        AZURE_SUBSCRIPTION_ID = $config.subscriptionId
        AZURE_RESOURCE_GROUP = $resourceGroup
        AZURE_WEBAPP_NAME = $config.web.appName
    } },
    @{ Repository = $config.cmsRepository; Environment = 'dev-infra'; Variables = $infraVariables }
)
foreach ($entry in $entries) {
    $repository = $entry.Repository
    $environment = $entry.Environment
    $environments = & gh api --paginate "repos/$repository/environments" --jq '.environments[].name'
    if ($LASTEXITCODE -ne 0) { throw "Could not read environments in $repository." }
    if ($environment -notin @($environments)) {
        @{
            deployment_branch_policy = @{ protected_branches = $false; custom_branch_policies = $true }
        } | ConvertTo-Json | & gh api --method PUT "repos/$repository/environments/$environment" --input - > $null
        if ($LASTEXITCODE -ne 0) { throw "Could not create $environment in $repository." }
    }
    $customPolicies = & gh api "repos/$repository/environments/$environment" --jq '.deployment_branch_policy.custom_branch_policies'
    if ($LASTEXITCODE -ne 0 -or $customPolicies -ne 'true') {
        throw "Set $repository's $environment environment to selected deployment branches. Existing protections were not changed."
    }
    $pages = & gh api --paginate --slurp "repos/$repository/environments/$environment/deployment-branch-policies"
    if ($LASTEXITCODE -ne 0) { throw 'Could not read deployment branch policies.' }
    $policies = @($pages | ConvertFrom-Json | ForEach-Object { $_.branch_policies })
    if (@($policies | Where-Object { $_.name -ne 'main' -or $_.type -ne 'branch' }).Count -gt 0) {
        throw "Review existing non-main policies in $repository's $environment environment. They were not changed."
    }
    if ($policies.Count -eq 0) {
        @{ name = 'main'; type = 'branch' } | ConvertTo-Json |
            & gh api --method POST "repos/$repository/environments/$environment/deployment-branch-policies" --input - > $null
        if ($LASTEXITCODE -ne 0) { throw 'Could not restrict deployments to main.' }
    }
    foreach ($variable in $entry.Variables.GetEnumerator()) {
        & gh variable set $variable.Key --repo $repository --env $environment --body $variable.Value
        if ($LASTEXITCODE -ne 0) { throw "Could not set $($variable.Key) in $repository/$environment." }
    }
}
Write-Host 'Main-only GitHub deployment environments and non-secret variables configured. OIDC and Key Vault require no GitHub secrets.'
