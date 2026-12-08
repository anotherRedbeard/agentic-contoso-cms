#Requires -Version 7.0
[CmdletBinding()]
param(
    [string] $DeploymentName = 'contoso-dev',
    [string] $SqlClientAssemblyPath,
    [switch] $UseManagedSqlNetworking,
    [switch] $ConfigureGitHub
)

$ErrorActionPreference = 'Stop'
if ($UseManagedSqlNetworking) {
    [AppContext]::SetSwitch('Switch.Microsoft.Data.SqlClient.UseManagedNetworkingOnWindows', $true)
}
if ($SqlClientAssemblyPath) {
    Add-Type -Path (Resolve-Path -LiteralPath $SqlClientAssemblyPath).Path
}
else {
    Import-Module SqlServer -MinimumVersion 22.0.0 -ErrorAction Stop
}

function Invoke-AzureJson([string[]] $Arguments) {
    $result = & az @Arguments --only-show-errors --output json
    if ($LASTEXITCODE -ne 0) { throw "Azure command failed: $($Arguments[0..1] -join ' ')." }
    if ($result) { $result | ConvertFrom-Json }
}

function Add-SecretIfMissing([string] $Name, [string] $Value) {
    if ($Name -in $script:secretNames) { return }
    $file = [IO.Path]::GetTempFileName()
    try {
        if (-not $IsWindows) {
            [IO.File]::SetUnixFileMode($file, [IO.UnixFileMode]::UserRead -bor [IO.UnixFileMode]::UserWrite)
        }
        [IO.File]::WriteAllText($file, $Value, [Text.UTF8Encoding]::new($false))
        & az keyvault secret set --vault-name $config.keyVaultName --name $Name --file $file --encoding utf-8 --only-show-errors --output none
        if ($LASTEXITCODE -ne 0) { throw "Could not initialize Key Vault secret $Name." }
    }
    finally { [IO.File]::Delete($file) }
}

$deployment = Invoke-AzureJson @('deployment', 'sub', 'show', '--name', $DeploymentName)
if ($deployment.properties.provisioningState -ne 'Succeeded') { throw 'Provision infrastructure successfully before initialization.' }
$config = $deployment.properties.outputs.hosting.value
$resourceGroup = $deployment.properties.outputs.resourceGroup.value
if (!$config.sqlHostName -or !$config.cms.principalId -or !$resourceGroup) { throw 'Deployment outputs are incomplete.' }
$origin = & git -C (Split-Path $PSScriptRoot -Parent) remote get-url origin
$repository = $origin -replace '^(https://github\.com/|git@github\.com:)', '' -replace '\.git/?$', '' -replace '/$', ''
if ($LASTEXITCODE -ne 0 -or $origin -notmatch '^(https://github\.com/|git@github\.com:)' -or $repository -ine $config.cmsRepository) {
    throw 'Deployment belongs to another CMS repository. Refusing to initialize another environment.'
}
$subscription = Invoke-AzureJson @('account', 'show')
if ($subscription.id -ne $config.subscriptionId) { throw 'Select the deployment subscription with az account set first.' }

$appName = $config.cms.appName
if ($appName -notmatch '^[a-zA-Z0-9-]+$') { throw 'Unexpected CMS app name.' }
$identity = Invoke-AzureJson @('ad', 'sp', 'show', '--id', $config.cms.principalId, '--query', '{id:id,appId:appId}')
if ($identity.id -ne $config.cms.principalId -or !$identity.appId) { throw 'Could not verify the CMS managed identity client ID.' }
# SQL external application SIDs use the client ID, not the service principal object ID.
$sid = [Convert]::ToHexString(([guid] $identity.appId).ToByteArray())
$token = Invoke-AzureJson @('account', 'get-access-token', '--resource', 'https://database.windows.net/')
$query = @"
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'$appName' AND sid <> 0x$sid)
    THROW 50000, 'Existing SQL user has a different identity. Review before changing permissions.', 1;
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'$appName')
    CREATE USER [$appName] WITH SID = 0x$sid, TYPE = E;
IF IS_ROLEMEMBER(N'db_owner', N'$appName') <> 1
    ALTER ROLE db_owner ADD MEMBER [$appName];
"@
try {
    if ($SqlClientAssemblyPath) {
        $connection = [Microsoft.Data.SqlClient.SqlConnection]::new(
            "Server=tcp:$($config.sqlHostName),1433;Database=$($config.sqlDatabaseName);Encrypt=True;TrustServerCertificate=False;Connection Timeout=30;"
        )
        $command = $null
        try {
            $connection.AccessToken = $token.accessToken
            $connection.Open()
            $command = $connection.CreateCommand()
            $command.CommandText = $query
            $command.CommandTimeout = 60
            $command.ExecuteNonQuery() | Out-Null
        }
        finally {
            if ($command) { $command.Dispose() }
            $connection.Dispose()
        }
    }
    else {
        Invoke-Sqlcmd -ServerInstance "tcp:$($config.sqlHostName),1433" -Database $config.sqlDatabaseName `
            -AccessToken $token.accessToken -Encrypt Mandatory -Query $query -AbortOnError -ConnectionTimeout 30 -QueryTimeout 60
    }
}
finally { $token = $null }

$secrets = Invoke-AzureJson @('keyvault', 'secret', 'list', '--vault-name', $config.keyVaultName)
$script:secretNames = @($secrets | ForEach-Object { $_.name })
Add-SecretIfMissing 'cms-imaging-key' ([Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(64)))
Add-SecretIfMissing 'cms-admin-password' ('Aa1!' + [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)))
& az rest --method post --url "https://management.azure.com$($config.cms.appId)/config/configreferences/appsettings/refresh?api-version=2025-03-01" --only-show-errors --output none
if ($LASTEXITCODE -ne 0) { throw 'Could not refresh CMS Key Vault references. Allow RBAC propagation, then rerun initialization.' }

if ($ConfigureGitHub) {
    & (Join-Path $PSScriptRoot 'Configure-GitHub.ps1') -DeploymentName $DeploymentName
}

Write-Host 'SQL managed-identity permissions and initial CMS secrets are ready. Existing secrets and content were not replaced.'
Write-Host "Deploy the CMS before the website. Initial CMS email: admin@contoso.example. Retrieve cms-admin-password from Key Vault $($config.keyVaultName)."
