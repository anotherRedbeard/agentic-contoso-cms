#Requires -Version 7.0
[CmdletBinding()]
param([switch] $PreviewOnly)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$required = @('AZURE_RESOURCE_GROUP', 'AZURE_SUBSCRIPTION_ID', 'AZURE_DEPLOYMENT_NAME')
$mapping = Get-Content (Join-Path $PSScriptRoot 'ci-variables.json') -Raw | ConvertFrom-Json -AsHashtable
foreach ($name in @($required) + @($mapping.Values)) {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name))) {
        throw "Configure GitHub environment variable $name before deploying infrastructure."
    }
}
$parameters = @{}
foreach ($entry in $mapping.GetEnumerator()) {
    $value = [Environment]::GetEnvironmentVariable($entry.Value)
    if ($entry.Key -eq 'useFreeSqlDatabase') {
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
