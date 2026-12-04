#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateRange(1, 100000)]
    [int] $ExpectedPublishedCount = 3
)

$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$runId = [guid]::NewGuid().ToString('N')
$root = Join-Path ([IO.Path]::GetTempPath()) "Contoso.Cms.Startup.$runId"
$output = Join-Path $root 'app'
$content = Join-Path $root 'site'
$server = $null
$password = 'Aa1!' + [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(24))
$email = 'shared-editor@example.test'
$name = 'Shared test editor'

function Start-TestCms([bool] $InitializeLogin) {
    $start = [Diagnostics.ProcessStartInfo]::new('dotnet')
    $start.UseShellExecute = $false
    $start.ArgumentList.Add((Join-Path $output 'Contoso.Cms.dll'))
    $start.ArgumentList.Add('--contentRoot')
    $start.ArgumentList.Add($content)
    $start.ArgumentList.Add('--urls')
    $start.ArgumentList.Add($script:baseUrl)
    foreach ($key in @($start.Environment.Keys)) {
        if ($key -match '^(ConnectionStrings__umbracoDbDSN|Catalog__SharedLogin__)') {
            $null = $start.Environment.Remove($key)
        }
    }
    $start.Environment['DOTNET_ENVIRONMENT'] = 'Development'
    $start.Environment['Catalog__UseSharedSnapshot'] = 'true'
    if ($InitializeLogin) {
        $start.Environment['Catalog__SharedLogin__Name'] = $name
        $start.Environment['Catalog__SharedLogin__Email'] = $email
        $start.Environment['Catalog__SharedLogin__Password'] = $password
    }
    $start.RedirectStandardInput = $true
    $script:server = [Diagnostics.Process]::Start($start)
    $server.StandardInput.Close()
    $deadline = [DateTime]::UtcNow.AddSeconds(90)
    while ([DateTime]::UtcNow -lt $deadline) {
        if ($server.HasExited) { throw "CMS exited with code $($server.ExitCode)." }
        try {
            $response = Invoke-WebRequest "$baseUrl/umbraco/delivery/api/v2/content?filter=contentType:product&take=1" -SkipHttpErrorCheck -TimeoutSec 2
            if ($response.StatusCode -eq 200) { return }
        }
        catch [Net.Http.HttpRequestException] { }
        catch [Threading.Tasks.TaskCanceledException] { }
        Start-Sleep -Milliseconds 250
    }
    throw 'CMS did not become ready.'
}

function Assert-SharedLogin {
    $body = @{ username = $email; password = $password } | ConvertTo-Json
    $response = Invoke-WebRequest "$baseUrl/umbraco/management/api/v1/security/back-office/login" -Method Post -ContentType 'application/json' -Body $body -SessionVariable loginSession -SkipHttpErrorCheck
    if ($response.StatusCode -ne 200) { throw "Shared login returned $($response.StatusCode), expected 200." }
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $handler.CookieContainer = $loginSession.Cookies
    $client = [Net.Http.HttpClient]::new($handler)
    try {
        $callback = [uri]::EscapeDataString("$baseUrl/umbraco/oauth_complete")
        $verifier = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).TrimEnd('=').Replace('+', '-').Replace('/', '_')
        $challenge = [Convert]::ToBase64String([Security.Cryptography.SHA256]::HashData([Text.Encoding]::ASCII.GetBytes($verifier))).TrimEnd('=').Replace('+', '-').Replace('/', '_')
        $authorization = $client.GetAsync("$baseUrl/umbraco/management/api/v1/security/back-office/authorize?client_id=umbraco-back-office&response_type=code&redirect_uri=$callback&scope=openid&code_challenge=$challenge&code_challenge_method=S256").GetAwaiter().GetResult()
        try {
            if ([int] $authorization.StatusCode -ne 302 -or $authorization.Headers.Location.AbsolutePath -ne '/umbraco/oauth_complete' -or $authorization.Headers.Location.Query -notmatch '(^|[?&])code=') {
                throw 'Shared login did not complete backoffice authorization.'
            }
            $code = [uri]::UnescapeDataString([regex]::Match($authorization.Headers.Location.Query, '(?:^|[?&])code=([^&]+)').Groups[1].Value)
            if ([string]::IsNullOrWhiteSpace($code)) { throw 'Backoffice authorization returned an empty authorization code.' }
            $tokenFields = [Collections.Generic.Dictionary[string,string]]::new()
            $tokenFields.Add('client_id', 'umbraco-back-office')
            $tokenFields.Add('grant_type', 'authorization_code')
            $tokenFields.Add('redirect_uri', "$baseUrl/umbraco/oauth_complete")
            $tokenFields.Add('code', $code)
            $tokenFields.Add('code_verifier', $verifier)
            $tokenBody = [Net.Http.FormUrlEncodedContent]::new($tokenFields)
            try {
                $tokenResponse = $client.PostAsync("$baseUrl/umbraco/management/api/v1/security/back-office/token", $tokenBody).GetAwaiter().GetResult()
                try {
                    if ([int] $tokenResponse.StatusCode -ne 200) { throw "Token exchange returned $([int] $tokenResponse.StatusCode), expected 200." }
                    $tokens = $tokenResponse.Content.ReadAsStringAsync().GetAwaiter().GetResult() | ConvertFrom-Json
                }
                finally { $tokenResponse.Dispose() }
            }
            finally { $tokenBody.Dispose() }
            $request = [Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Get, "$baseUrl/umbraco/management/api/v1/user/current")
            $request.Headers.Authorization = [Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $tokens.access_token)
            try {
                $currentUser = $client.SendAsync($request).GetAwaiter().GetResult()
                try {
                    if ([int] $currentUser.StatusCode -ne 200) { throw "Authenticated backoffice access returned $([int] $currentUser.StatusCode), expected 200." }
                }
                finally { $currentUser.Dispose() }
            }
            finally { $request.Dispose() }
        }
        finally { $authorization.Dispose() }
    }
    finally { $client.Dispose() }
    $wrong = @{ username = $email; password = 'Incorrect-test-password-1!' } | ConvertTo-Json
    $denied = Invoke-WebRequest "$baseUrl/umbraco/management/api/v1/security/back-office/login" -Method Post -ContentType 'application/json' -Body $wrong -SkipHttpErrorCheck
    if ($denied.StatusCode -ne 401) { throw "Incorrect password returned $($denied.StatusCode), expected 401." }
}

try {
    $null = New-Item -ItemType Directory -Path $content -Force
    & dotnet build (Join-Path $repo 'src\Contoso.Cms') --output $output "-p:UserSecretsId=Contoso.Cms.Startup.$runId" -p:UseAppHost=false --nologo --verbosity quiet
    if ($LASTEXITCODE -ne 0) { throw 'Isolated build failed.' }
    foreach ($file in @('appsettings.json', 'appsettings.Development.json')) {
        Copy-Item (Join-Path $repo "src\Contoso.Cms\$file") (Join-Path $content $file)
    }
    $settingsHash = Get-FileHash (Join-Path $content 'appsettings.json')
    $snapshotHash = Get-FileHash (Join-Path $repo 'data\Umbraco.sqlite.db')
    $port = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
    $port.Start()
    $baseUrl = 'http://localhost:' + $port.LocalEndpoint.Port
    $port.Stop()

    Start-TestCms $true
    $live = Join-Path $content 'umbraco\Data\Umbraco.sqlite.db'
    if (-not (Test-Path $live)) { throw 'Snapshot was not copied into the local data directory.' }
    $installer = Invoke-WebRequest "$baseUrl/umbraco/management/api/v1/install/settings" -SkipHttpErrorCheck
    if ($installer.StatusCode -eq 200) { throw 'Installer is still enabled for the existing catalog.' }
    Assert-SharedLogin
    & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'Test-Catalog.ps1') -BaseUrl $baseUrl -ExpectedPublishedCount $ExpectedPublishedCount
    if ($LASTEXITCODE -ne 0) { throw 'Catalog smoke checks failed.' }
    $imagingKeyHash = Get-FileHash (Join-Path $content 'umbraco\Data\imaging-hmac.key')
    Stop-Process -Id $server.Id
    $server.WaitForExit()

    # A missing snapshot on restart must not matter when the local database exists.
    Remove-Item -LiteralPath (Join-Path $output 'catalog\Umbraco.sqlite.db')
    Start-TestCms $false
    Assert-SharedLogin
    if ((Get-FileHash (Join-Path $content 'umbraco\Data\imaging-hmac.key')).Hash -ne $imagingKeyHash.Hash) { throw 'Imaging key changed on restart.' }
    if ((Get-FileHash (Join-Path $content 'appsettings.json')).Hash -ne $settingsHash.Hash) { throw 'Startup modified appsettings.json.' }
    if ((Get-FileHash (Join-Path $repo 'data\Umbraco.sqlite.db')).Hash -ne $snapshotHash.Hash) { throw 'Startup modified the committed snapshot.' }
    Write-Host 'PASS: existing snapshot starts without installation; shared login works, wrong password is rejected, and restart needs no credentials or snapshot copy.'
}
finally {
    if ($null -ne $server -and -not $server.HasExited) {
        Stop-Process -Id $server.Id
        $server.WaitForExit()
    }
    Write-Host "Isolated test files: $root"
}
