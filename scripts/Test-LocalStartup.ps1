#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateRange(1, 100000)]
    [int] $ExpectedPublishedCount = 3,
    [switch] $IncludeCatalogSeed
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
    $start.WorkingDirectory = $content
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
    $wrong = @{ username = $email; password = 'Incorrect-test-password-1!' } | ConvertTo-Json
    $denied = Invoke-WebRequest "$baseUrl/umbraco/management/api/v1/security/back-office/login" -Method Post -ContentType 'application/json' -Body $wrong -SkipHttpErrorCheck
    if ($denied.StatusCode -ne 401) { throw "Incorrect password returned $($denied.StatusCode), expected 401." }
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
                    # Umbraco's redacted token must accompany its HTTP-only authentication cookies.
                    $script:managementHeaders = @{ Authorization = "Bearer $($tokens.access_token)" }
                    $script:managementSession = $loginSession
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
}

function Invoke-TestManagement([string] $Path, [string] $Method = 'Get', $Body, [int] $ExpectedStatus = 200) {
    $parameters = @{
        Uri = "$baseUrl/umbraco/management/api/v1/$Path"
        Method = $Method
        WebSession = $managementSession
        Headers = $managementHeaders
        SkipHttpErrorCheck = $true
    }
    if ($null -ne $Body) {
        $parameters.ContentType = 'application/json'
        $parameters.Body = $Body | ConvertTo-Json -Depth 20
    }
    $response = Invoke-WebRequest @parameters
    if ($response.StatusCode -ne $ExpectedStatus) {
        throw "$Method $Path returned $($response.StatusCode), expected ${ExpectedStatus}: $($response.Content)"
    }
    return $response
}

function Set-TestSpecifications([guid[]] $MediaIds, [switch] $Publish) {
    $document = (Invoke-TestManagement "document/11111111-1111-4111-8111-111111111111").Content | ConvertFrom-Json
    $values = @($document.values | Where-Object alias -ne 'specifications')
    $values += @{
        alias = 'specifications'
        culture = $null
        segment = $null
        value = @($MediaIds | ForEach-Object {
            @{ key = [guid]::NewGuid().ToString(); mediaKey = $_.ToString(); crops = @(); focalPoint = $null }
        })
    }
    $null = Invoke-TestManagement 'document/11111111-1111-4111-8111-111111111111' 'Put' @{
        template = $null
        variants = @($document.variants | Select-Object name,culture,segment)
        values = $values
    }
    if ($Publish) {
        $null = Invoke-TestManagement 'document/11111111-1111-4111-8111-111111111111/publish' 'Put' @{
            publishSchedules = @(@{ culture = $null; schedule = $null })
        }
    }
}

function Assert-TestSpecifications([int] $ExpectedCount) {
    $product = Invoke-RestMethod "$baseUrl/umbraco/delivery/api/v2/content/item/11111111-1111-4111-8111-111111111111"
    $specifications = @($product.properties.specifications | Where-Object { $null -ne $_ })
    if ($specifications.Count -ne $ExpectedCount) {
        throw "Expected $ExpectedCount published specifications, received $($specifications.Count)."
    }
    foreach ($specification in $specifications) {
        if ($specification.extension -ine 'pdf' -or [string]::IsNullOrWhiteSpace($specification.name)) {
            throw 'Delivery API returned invalid specification metadata.'
        }
        $mediaUrl = [uri]::new([uri] $baseUrl, $specification.url)
        $localFile = Join-Path (Join-Path $content 'wwwroot') $mediaUrl.AbsolutePath.TrimStart('/').Replace('/', '\')
        if (-not (Test-Path -LiteralPath $localFile -PathType Leaf)) {
            throw 'PDF upload was not stored in the isolated media directory.'
        }
        $file = Invoke-WebRequest $mediaUrl
        if ($file.StatusCode -ne 200 -or $file.Headers['Content-Type'] -notmatch 'application/pdf') {
            throw "Specification file did not return a downloadable PDF: $($specification.url)"
        }
        $fileText = if ($file.Content -is [byte[]]) { [Text.Encoding]::ASCII.GetString($file.Content) } else { [string] $file.Content }
        if (-not $fileText.StartsWith('%PDF-')) { throw 'Specification download did not contain PDF data.' }
    }
}

function Initialize-TestSpecifications {
    Assert-TestSpecifications 0
    $types = (Invoke-TestManagement 'item/media-type/search?query=Product%20specification').Content | ConvertFrom-Json
    $mediaType = @($types.items | Where-Object name -eq 'Product specification (PDF)')
    if ($mediaType.Count -ne 1) { throw 'Specification media type was not initialized exactly once.' }
    $script:specificationMediaIds = @()
    $pdf = [Text.StringBuilder]::new("%PDF-1.4`n")
    $objects = @(
        '<< /Type /Catalog /Pages 2 0 R >>',
        '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
        '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 300 200] >>'
    )
    $offsets = @()
    for ($i = 0; $i -lt $objects.Count; $i++) {
        $offsets += $pdf.Length
        $null = $pdf.Append("$($i + 1) 0 obj`n$($objects[$i])`nendobj`n")
    }
    $xref = $pdf.Length
    $null = $pdf.Append("xref`n0 4`n0000000000 65535 f `n")
    foreach ($offset in $offsets) { $null = $pdf.Append(('{0:D10} 00000 n ' -f $offset) + "`n") }
    $null = $pdf.Append("trailer`n<< /Size 4 /Root 1 0 R >>`nstartxref`n$xref`n%%EOF`n")
    foreach ($fixture in @(
        @{ File = 'trail.pdf'; Name = 'Trail & camp guide'; Status = 201 },
        @{ File = 'assembly.PDF'; Name = 'Assembly guide'; Status = 201 },
        @{ File = 'not-a-pdf.txt'; Name = 'Rejected text file'; Status = 400 }
    )) {
        $file = Join-Path $root $fixture.File
        [IO.File]::WriteAllText($file, $pdf.ToString(), [Text.Encoding]::ASCII)
        $temporaryId = [guid]::NewGuid()
        $upload = Invoke-WebRequest "$baseUrl/umbraco/management/api/v1/temporary-file" -Method Post `
            -WebSession $managementSession -Headers $managementHeaders `
            -Form @{ Id = $temporaryId.ToString(); File = Get-Item $file } -SkipHttpErrorCheck
        if ($upload.StatusCode -ne 201) { throw "Temporary PDF upload failed: $($upload.StatusCode) $($upload.Content)" }
        $mediaId = [guid]::NewGuid()
        $null = Invoke-TestManagement 'media' 'Post' @{
            id = $mediaId
            mediaType = @{ id = $mediaType[0].id }
            variants = @(@{ name = $fixture.Name; culture = $null; segment = $null })
            values = @(@{
                alias = 'umbracoFile'
                culture = $null
                segment = $null
                value = @{ temporaryFileId = $temporaryId }
            })
        } $fixture.Status
        if ($fixture.Status -eq 201) { $script:specificationMediaIds += $mediaId }
    }
    Set-TestSpecifications $specificationMediaIds
    Assert-TestSpecifications 0
    Set-TestSpecifications $specificationMediaIds -Publish
    Assert-TestSpecifications 2
    Write-Host 'PASS: existing products accept multiple PDF uploads; non-PDF files are rejected; saved draft attachments stay out of public product details until publication.'
}

try {
    $null = New-Item -ItemType Directory -Path (Join-Path $content 'wwwroot') -Force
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
    Initialize-TestSpecifications
    & pwsh -NoProfile -File (Join-Path $PSScriptRoot 'Test-Catalog.ps1') -BaseUrl $baseUrl -ExpectedPublishedCount $ExpectedPublishedCount
    if ($LASTEXITCODE -ne 0) { throw 'Catalog smoke checks failed.' }
    $imagingKeyHash = Get-FileHash (Join-Path $content 'umbraco\Data\imaging-hmac.key')
    Stop-Process -Id $server.Id
    $server.WaitForExit()

    # A missing snapshot on restart must not matter when the local database exists.
    Remove-Item -LiteralPath (Join-Path $output 'catalog\Umbraco.sqlite.db')
    Start-TestCms $false
    Assert-SharedLogin
    Assert-TestSpecifications 2
    Set-TestSpecifications @($specificationMediaIds[0]) -Publish
    Assert-TestSpecifications 1
    Set-TestSpecifications @() -Publish
    Assert-TestSpecifications 0
    Write-Host 'PASS: specification attachments and PDF downloads survive restart; removing one or all attachments updates published product details.'
    if ((Get-FileHash (Join-Path $content 'umbraco\Data\imaging-hmac.key')).Hash -ne $imagingKeyHash.Hash) { throw 'Imaging key changed on restart.' }
    if ((Get-FileHash (Join-Path $content 'appsettings.json')).Hash -ne $settingsHash.Hash) { throw 'Startup modified appsettings.json.' }
    if ((Get-FileHash (Join-Path $repo 'data\Umbraco.sqlite.db')).Hash -ne $snapshotHash.Hash) { throw 'Startup modified the committed snapshot.' }
    Write-Host 'PASS: existing snapshot starts without installation; shared login works, wrong password is rejected, and restart needs no credentials or snapshot copy.'
    if ($IncludeCatalogSeed) {
        & (Join-Path $PSScriptRoot 'Test-CatalogSeed.ps1') -BaseUrl $baseUrl `
            -ManagementSession $managementSession -ManagementHeaders $managementHeaders -FixtureRoot $root
    }
}
finally {
    if ($null -ne $server -and -not $server.HasExited) {
        Stop-Process -Id $server.Id
        $server.WaitForExit()
    }
    Write-Host "Isolated test files: $root"
}
