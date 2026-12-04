#Requires -Version 7.0
<#
.SYNOPSIS
Checks the running catalog's public Umbraco Content Delivery API.
.DESCRIPTION
Requires no modules, API keys, or preview access. The default DraftId identifies
the seeded, never-published DRAFT-TENT fixture; override it for another database.
Checks the backoffice authorization challenge, published products, details,
draft exclusion, and browser CORS headers.
Use InstallerOnly with Catalog__UseSharedSnapshot=false to check an explicitly
requested fresh installation, not the normal shared-catalog startup.
Category is validated as text, not queried: custom property filters are not
built into the Delivery API.
.EXAMPLE
pwsh -File .\scripts\Test-Catalog.ps1
.EXAMPLE
pwsh -File .\scripts\Test-Catalog.ps1 -InstallerOnly
.EXAMPLE
pwsh -File .\scripts\Test-Catalog.ps1 -BaseUrl http://localhost:5000 -ExpectedPublishedCount 3 -DraftId dddddddd-dddd-4ddd-8ddd-dddddddddddd
#>
[CmdletBinding()]
param(
    [ValidateNotNullOrEmpty()]
    [string] $BaseUrl = 'http://localhost:5000',

    [ValidateRange(1, 100000)]
    [int] $ExpectedPublishedCount = 3,

    [guid] $DraftId = 'dddddddd-dddd-4ddd-8ddd-dddddddddddd',

    [ValidateNotNullOrEmpty()]
    [string] $AllowedOrigin = 'http://localhost:3000',

    [ValidateNotNullOrEmpty()]
    [string] $DisallowedOrigin = 'https://not-allowed.example',

    [switch] $InstallerOnly
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function Assert-Catalog {
    param([bool] $Condition, [string] $Message)
    if (-not $Condition) {
        throw $Message
    }
}

function Get-ApiResponse {
    param([string] $Path, [string] $Origin = '')
    $headers = @{ Accept = 'application/json' }
    if ($Origin) {
        $headers.Origin = $Origin
    }
    try {
        Invoke-WebRequest -Uri "$($BaseUrl.TrimEnd('/'))$Path" -Headers $headers `
            -Method Get -TimeoutSec 30 -MaximumRedirection 0 -SkipHttpErrorCheck
    }
    catch {
        throw "GET $Path failed: $($_.Exception.Message). Ensure the CMS is running and BaseUrl is correct."
    }
}

function Read-ApiJson {
    param($Response, [string] $Context)
    Assert-Catalog ([int] $Response.StatusCode -eq 200) "$Context expected HTTP 200; received $($Response.StatusCode)."
    try {
        $data = ConvertFrom-Json -InputObject $Response.Content -AsHashtable
    }
    catch {
        throw "$Context did not return valid JSON: $($_.Exception.Message)"
    }
    Assert-Catalog ($data -is [System.Collections.IDictionary]) "$Context must return a JSON object."
    return ,$data
}

function Assert-Product {
    param($Product, [string] $Context)
    Assert-Catalog ($Product -is [System.Collections.IDictionary]) "$Context must be a JSON object."
    Assert-Catalog ($Product.Contains('contentType') -and $Product.contentType -ceq 'product') "$Context must have contentType 'product'."
    $id = [guid]::Empty
    Assert-Catalog ($Product.Contains('id') -and [guid]::TryParse([string] $Product.id, [ref] $id) -and $id -ne [guid]::Empty) "$Context needs a nonempty GUID id."
    Assert-Catalog ($Product.Contains('properties') -and $Product.properties -is [System.Collections.IDictionary]) "$Context is missing its properties object."
    foreach ($alias in 'productName', 'sku', 'description', 'category') {
        Assert-Catalog ($Product.properties.Contains($alias) -and $Product.properties[$alias] -is [string] -and -not [string]::IsNullOrWhiteSpace($Product.properties[$alias])) "$Context needs nonempty text properties.$alias."
    }
    Assert-Catalog ($Product.properties.Contains('price')) "$Context is missing properties.price."
    $price = $Product.properties.price
    Assert-Catalog ($price -is [long] -or $price -is [int] -or $price -is [double] -or $price -is [decimal]) "$Context properties.price must be a JSON number, not null or text."
}

try {
    $uri = $null
    Assert-Catalog ([uri]::TryCreate($BaseUrl, [UriKind]::Absolute, [ref] $uri) -and $uri.Scheme -in @('http', 'https')) 'BaseUrl must be an absolute HTTP(S) URL.'
    if ($InstallerOnly) {
        $page = Get-ApiResponse -Path '/umbraco'
        Assert-Catalog ([int] $page.StatusCode -eq 200) "First-run backoffice expected HTTP 200; received $($page.StatusCode)."
        $settings = Read-ApiJson -Response (Get-ApiResponse -Path '/umbraco/management/api/v1/install/settings') -Context 'First-run installer settings'
        Assert-Catalog ($settings.Contains('databases')) 'Installer must offer database setup.'
        $databases = @($settings.databases | Sort-Object sortOrder)
        Assert-Catalog ($databases.Count -gt 0 -and $databases[0].providerName -eq 'Microsoft.Data.Sqlite') 'SQLite must be the default quick-install database.'
        Assert-Catalog (-not $databases[0].isConfigured -and -not $databases[0].requiresServer -and -not $databases[0].requiresCredentials) 'Fresh SQLite setup must not require a pre-existing database, server, or credentials.'
        Write-Host 'PASS: fresh backoffice and installer return HTTP 200; SQLite is the default local database.'
        exit 0
    }
    Assert-Catalog ($DraftId -ne [guid]::Empty) 'DraftId must identify the known, never-published draft fixture.'
    Assert-Catalog ($AllowedOrigin -cne $DisallowedOrigin) 'AllowedOrigin and DisallowedOrigin must differ.'

    $callback = [uri]::EscapeDataString("$($BaseUrl.TrimEnd('/'))/umbraco/oauth_complete")
    $challenge = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).TrimEnd('=').Replace('+', '-').Replace('/', '_')
    $authorizationPath = "/umbraco/management/api/v1/security/back-office/authorize?client_id=umbraco-back-office&response_type=code&redirect_uri=$callback&scope=openid&code_challenge=$challenge&code_challenge_method=S256"
    $handler = [Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $client = [Net.Http.HttpClient]::new($handler)
    try {
        $authorization = $client.GetAsync("$($BaseUrl.TrimEnd('/'))$authorizationPath").GetAwaiter().GetResult()
        $authorizationBody = $authorization.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        Assert-Catalog ([int] $authorization.StatusCode -eq 302) "Backoffice authorization must redirect to login; received $([int] $authorization.StatusCode): $authorizationBody"
        Assert-Catalog ($null -ne $authorization.Headers.Location -and $authorization.Headers.Location.AbsolutePath -eq '/umbraco/login') 'Anonymous authorization must redirect to the backoffice login page.'
        $authorization.Dispose()
    }
    finally {
        $client.Dispose()
    }
    Write-Host 'PASS: anonymous backoffice authorization reaches login without a transport-security error.'

    $listPath = "/umbraco/delivery/api/v2/content?filter=contentType:product&take=$ExpectedPublishedCount"
    $response = Get-ApiResponse -Path $listPath -Origin $AllowedOrigin
    $catalog = Read-ApiJson -Response $response -Context 'Product listing'
    Assert-Catalog ($catalog.Contains('total') -and ($catalog.total -is [long] -or $catalog.total -is [int])) 'Product listing needs an integer total.'
    Assert-Catalog ($catalog.total -eq $ExpectedPublishedCount) "Expected $ExpectedPublishedCount published products; total was $($catalog.total). Check seed data and the DeliveryApiContentIndex."
    Assert-Catalog ($catalog.Contains('items') -and $catalog.items -is [System.Collections.IList]) 'Product listing needs an items array.'
    Assert-Catalog ($catalog.items.Count -eq $ExpectedPublishedCount) "Expected $ExpectedPublishedCount items; received $($catalog.items.Count)."

    $skus = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($product in $catalog.items) {
        Assert-Product -Product $product -Context 'Listed product'
        $sku = $product.properties.sku
        Assert-Catalog ($skus.Add($sku)) "Duplicate published SKU '$sku'."
        Assert-Catalog ($sku.Trim() -ine 'DRAFT-TENT') 'Unpublished DRAFT-TENT leaked into the public listing.'
        Assert-Catalog ([guid] $product.id -ne $DraftId) "Draft $DraftId leaked into the public listing."

        $detailResponse = Get-ApiResponse -Path "/umbraco/delivery/api/v2/content/item/$($product.id)"
        $detail = Read-ApiJson -Response $detailResponse -Context "Detail for SKU '$sku'"
        Assert-Product -Product $detail -Context "Detail for SKU '$sku'"
        Assert-Catalog ([guid] $detail.id -eq [guid] $product.id) "Detail id differs from listing for SKU '$sku'."
        Assert-Catalog ($detail.properties.sku -ceq $sku) "Detail SKU does not match listing SKU '$sku'."
    }
    Write-Host "PASS: $ExpectedPublishedCount published products with unique SKUs, required properties, numeric prices, and matching details."

    $draftResponse = Get-ApiResponse -Path "/umbraco/delivery/api/v2/content/item/$DraftId"
    Assert-Catalog ([int] $draftResponse.StatusCode -eq 404) "Unpublished draft $DraftId must return HTTP 404; received $($draftResponse.StatusCode)."
    Write-Host "PASS: DRAFT-TENT and draft id excluded from listing; direct draft request returns 404."

    $allowedHeader = [string] ($response.Headers['Access-Control-Allow-Origin'] -join ',')
    Assert-Catalog ($allowedHeader -ceq $AllowedOrigin) "Allowed origin '$AllowedOrigin' must be echoed by Access-Control-Allow-Origin; received '$allowedHeader'."
    $deniedResponse = Get-ApiResponse -Path $listPath -Origin $DisallowedOrigin
    Assert-Catalog ([int] $deniedResponse.StatusCode -eq 200) "Disallowed-origin GET expected HTTP 200 without CORS permission; received $($deniedResponse.StatusCode)."
    $deniedHeader = [string] ($deniedResponse.Headers['Access-Control-Allow-Origin'] -join ',')
    Assert-Catalog ([string]::IsNullOrEmpty($deniedHeader)) "Disallowed origin '$DisallowedOrigin' must not receive Access-Control-Allow-Origin; received '$deniedHeader'."
    Write-Host 'PASS: allowed origin receives CORS permission; disallowed origin does not.'
    Write-Host 'Catalog smoke checks passed.'
    exit 0
}
catch {
    Write-Error "Catalog smoke check failed: $($_.Exception.Message)" -ErrorAction Continue
    exit 1
}
