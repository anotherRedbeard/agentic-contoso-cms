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
    UseFreeSqlDatabase = $false
}

function az {
    $testState.Calls.Add(($args[0..([Math]::Min(2, $args.Count - 1))] -join ' '))
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'account') { return $testState.Account }
    if ($args[0] -eq 'group') { return '{"location":"eastus2"}' }
    $index = [Array]::IndexOf($args, '--parameters')
    $file = $args[$index + 1].Substring(1)
    if (!(Test-Path -LiteralPath $file)) { throw 'Parameter file is missing during deployment.' }
    $parameters = (Get-Content -LiteralPath $file -Raw | ConvertFrom-Json).parameters
    if ($parameters.useFreeSqlDatabase.value -isnot [bool] -or
        $parameters.useFreeSqlDatabase.value -ne $testState.UseFreeSqlDatabase) {
        throw 'The free SQL choice must reach ARM as the selected boolean, not a string or default.'
    }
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
    $env:AZURE_SQL_USE_FREE_LIMIT = 'false'
    $env:AZURE_SUBSCRIPTION_ID = 'expected-subscription'
    $env:AZURE_SQL_SERVER_NAME = ''
    Assert-Failure 'AZURE_SQL_SERVER_NAME'
    if ($testState.Calls.Count) { throw 'Missing variables must fail before invoking Azure.' }
    $env:AZURE_SQL_SERVER_NAME = 'fixture'

    $env:AZURE_CMS_OIDC_SUBJECT_PREFIX = ''
    Assert-Failure 'AZURE_CMS_OIDC_SUBJECT_PREFIX'
    if ($testState.Calls.Count) { throw 'Missing OIDC configuration must fail before invoking Azure.' }
    $env:AZURE_CMS_OIDC_SUBJECT_PREFIX = 'fixture'

    $env:AZURE_SQL_USE_FREE_LIMIT = 'not-a-boolean'
    Assert-Failure 'true or false'
    if ($testState.Calls.Count) { throw 'An invalid SQL billing choice must fail before invoking Azure.' }
    $env:AZURE_SQL_USE_FREE_LIMIT = 'false'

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
    $env:AZURE_SQL_USE_FREE_LIMIT = 'true'
    $testState.UseFreeSqlDatabase = $true
    & (Join-Path $infra 'Deploy-Infrastructure.ps1')
    if (($testState.Calls -join ',') -ne 'account show --query,group show --name,deployment group what-if,deployment group create') {
        throw 'Successful deployment must validate the subscription/group, then preview before applying.'
    }
    foreach ($file in $testState.ParameterFiles) {
        if (Test-Path -LiteralPath $file) { throw 'Temporary parameter file was not cleaned up.' }
    }
    Write-Host 'PASS: missing/invalid inputs and wrong subscription fail closed; paid/free SQL choices remain typed; preview gates apply; parameter files cleaned.'
}
finally {
    foreach ($name in $names) { [Environment]::SetEnvironmentVariable($name, $saved[$name]) }
}

if ($IsWindows -and
    [Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture -eq [Runtime.InteropServices.Architecture]::Arm64 -and
    (Get-Module -ListAvailable SqlServer | Where-Object Version -ge ([version]'22.0.0'))) {
    & {
        function az { throw 'Offline SQL client initialization boundary.' }
        $stoppedBeforeAzure = $false
        try { & (Join-Path $infra 'Initialize-Azure.ps1') -UseManagedSqlNetworking }
        catch {
            if ($_.Exception.Message -ne 'Offline SQL client initialization boundary.') { throw }
            $stoppedBeforeAzure = $true
        }
        if (!$stoppedBeforeAzure) { throw 'SQL client regression must stop before accessing Azure.' }
        $parser = [Microsoft.Data.SqlClient.SqlConnection].Assembly.GetType('Microsoft.Data.SqlClient.TdsParser', $true)
        [Runtime.CompilerServices.RuntimeHelpers]::RunClassConstructor($parser.TypeHandle)
    }
    Write-Host 'PASS: explicit managed SQL networking initializes the real ARM64 driver without accessing Azure.'
}
