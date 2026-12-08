#Requires -Version 7.0
[CmdletBinding()]
param([switch] $PreviewOnly)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$required = @('AZURE_RESOURCE_GROUP', 'AZURE_SUBSCRIPTION_ID', 'AZURE_DEPLOYMENT_NAME')
$mapping = Get-Content (Join-Path $PSScriptRoot 'ci-variables.json') -Raw | ConvertFrom-Json -AsHashtable
foreach ($name in @($required) + @($mapping.Values)) {
    if ($name -eq 'AZURE_SQL_USE_FREE_LIMIT') { continue }
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name))) {
        throw "Configure GitHub environment variable $name before deploying infrastructure."
    }
}
$parameters = @{}
foreach ($entry in $mapping.GetEnumerator()) {
    $value = [Environment]::GetEnvironmentVariable($entry.Value)
    if ($entry.Key -eq 'useFreeSqlDatabase') {
        if ([string]::IsNullOrWhiteSpace($value)) { continue }
        $flag = $false
        if (![bool]::TryParse($value, [ref] $flag)) {
            throw 'Configure AZURE_SQL_USE_FREE_LIMIT as true or false before deploying infrastructure.'
        }
        $value = $flag
    }
    $parameters[$entry.Key] = @{ value = $value }
}
$subscription = & az account show --query id --output tsv
if ($LASTEXITCODE -ne 0 -or $subscription -ne $env:AZURE_SUBSCRIPTION_ID) {
    throw 'Azure login does not match the configured subscription.'
}
$group = & az group show --name $env:AZURE_RESOURCE_GROUP --output json | ConvertFrom-Json
if ($LASTEXITCODE -ne 0 -or $group.location -ne $env:AZURE_LOCATION) {
    throw 'Bootstrap the resource group in the configured region before using CI.'
}
if (!$parameters.ContainsKey('useFreeSqlDatabase')) {
    $databaseId = "/subscriptions/$subscription/resourceGroups/$env:AZURE_RESOURCE_GROUP/providers/Microsoft.Sql/servers/$env:AZURE_SQL_SERVER_NAME/databases/contoso"
    $databaseJson = & az rest --method get --url "https://management.azure.com${databaseId}?api-version=2025-01-01" `
        --query '{useFreeLimit:properties.useFreeLimit,tier:sku.tier}' --output json
    if ($LASTEXITCODE -ne 0) {
        throw 'Could not read the existing SQL database to preserve its billing mode. No deployment was attempted.'
    }
    $database = $databaseJson | ConvertFrom-Json -AsHashtable
    if ($database -isnot [Collections.IDictionary]) {
        throw 'Cannot determine the existing SQL billing mode. Review AZURE_SQL_USE_FREE_LIMIT before deploying.'
    }
    $flag = $database['useFreeLimit']
    if ($null -eq $flag -and $database['tier'] -in @('Basic', 'Standard', 'Premium', 'BusinessCritical', 'Hyperscale')) {
        $flag = $false
    }
    if ($flag -isnot [bool]) {
        throw 'Cannot determine the existing SQL billing mode. Review AZURE_SQL_USE_FREE_LIMIT before deploying.'
    }
    $parameters.useFreeSqlDatabase = @{ value = $flag }
    Write-Host "AZURE_SQL_USE_FREE_LIMIT is unset; preserving the existing SQL free-limit setting: $flag."
}
$file = [IO.Path]::GetTempFileName()
try {
    $document = @{
        '$schema' = 'https://schema.management.azure.com/schemas/2019-04-01/deploymentParameters.json#'
        contentVersion = '1.0.0.0'
        parameters = $parameters
    } | ConvertTo-Json -Depth 5
    [IO.File]::WriteAllText($file, $document)
    $arguments = @(
        '--name', $env:AZURE_DEPLOYMENT_NAME,
        '--resource-group', $env:AZURE_RESOURCE_GROUP,
        '--template-file', (Join-Path $PSScriptRoot 'resource-group.bicep'),
        '--parameters', "@$file", '--mode', 'Incremental'
    )
    & az deployment group what-if @arguments
    if ($LASTEXITCODE -ne 0) { throw 'Infrastructure preview failed; nothing was applied.' }
    if ($PreviewOnly) { return }
    $state = & az deployment group create @arguments --query properties.provisioningState --output tsv
    if ($LASTEXITCODE -ne 0 -or $state -ne 'Succeeded') { throw 'Infrastructure deployment failed.' }
    Write-Host 'Infrastructure deployed. Existing IAM assignments and resource-group tags were preserved.'
}
finally { [IO.File]::Delete($file) }
