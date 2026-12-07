#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
$infra = Join-Path (Split-Path $PSScriptRoot -Parent) 'infra'
$mapping = Get-Content (Join-Path $infra 'ci-variables.json') -Raw | ConvertFrom-Json -AsHashtable
$names = @('AZURE_RESOURCE_GROUP', 'AZURE_SUBSCRIPTION_ID', 'AZURE_DEPLOYMENT_NAME') + @($mapping.Values)
$saved = @{}
$testState = @{
    Calls = [Collections.Generic.List[string]]::new()
    ParameterFiles = [Collections.Generic.List[string]]::new()
    Account = 'expected-subscription'
    FailPreview = $false
}

function az {
    $testState.Calls.Add(($args[0..([Math]::Min(2, $args.Count - 1))] -join ' '))
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'account') { return $testState.Account }
    if ($args[0] -eq 'group') { return '{"location":"eastus2"}' }
    $index = [Array]::IndexOf($args, '--parameters')
    $file = $args[$index + 1].Substring(1)
    if (!(Test-Path -LiteralPath $file)) { throw 'Parameter file is missing during deployment.' }
    $testState.ParameterFiles.Add($file)
    if ($args[2] -eq 'what-if' -and $testState.FailPreview) { $global:LASTEXITCODE = 1 }
    if ($args[2] -eq 'create') { return 'Succeeded' }
}

function Assert-Failure([string] $Expected) {
    try { & (Join-Path $infra 'Deploy-Infrastructure.ps1') }
    catch {
        if ($_.Exception.Message -like "*$Expected*") { return }
        throw
    }
    throw "Expected deployment to fail: $Expected"
}

try {
    foreach ($name in $names) {
        $saved[$name] = [Environment]::GetEnvironmentVariable($name)
        [Environment]::SetEnvironmentVariable($name, 'fixture')
    }
    $env:AZURE_LOCATION = 'eastus2'
    $env:AZURE_SUBSCRIPTION_ID = 'expected-subscription'
    $env:AZURE_SQL_SERVER_NAME = ''
    Assert-Failure 'AZURE_SQL_SERVER_NAME'
    if ($testState.Calls.Count) { throw 'Missing variables must fail before invoking Azure.' }
    $env:AZURE_SQL_SERVER_NAME = 'fixture'

    $env:AZURE_CMS_OIDC_SUBJECT_PREFIX = ''
    Assert-Failure 'AZURE_CMS_OIDC_SUBJECT_PREFIX'
    if ($testState.Calls.Count) { throw 'Missing OIDC configuration must fail before invoking Azure.' }
    $env:AZURE_CMS_OIDC_SUBJECT_PREFIX = 'fixture'

    $testState.Account = 'another-subscription'
    Assert-Failure 'configured subscription'
    if ($testState.Calls.Count -ne 1) { throw 'Wrong subscription must fail before reading or changing resources.' }

    $testState.Calls.Clear()
    $testState.Account = 'expected-subscription'
    $testState.FailPreview = $true
    Assert-Failure 'preview failed'
    if ('deployment group create' -in $testState.Calls) { throw 'A failed preview must never apply changes.' }

    $testState.Calls.Clear()
    $testState.FailPreview = $false
    & (Join-Path $infra 'Deploy-Infrastructure.ps1') -PreviewOnly
    if ('deployment group create' -in $testState.Calls) { throw 'PreviewOnly must not apply changes.' }

    $testState.Calls.Clear()
    & (Join-Path $infra 'Deploy-Infrastructure.ps1')
    if (($testState.Calls -join ',') -ne 'account show --query,group show --name,deployment group what-if,deployment group create') {
        throw 'Successful deployment must validate the subscription/group, then preview before applying.'
    }
    foreach ($file in $testState.ParameterFiles) {
        if (Test-Path -LiteralPath $file) { throw 'Temporary parameter file was not cleaned up.' }
    }
    Write-Host 'PASS: missing inputs/wrong subscription fail closed; failed preview and preview-only never deploy; successful preview precedes apply; parameter files cleaned.'
}
finally {
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
}
