#Requires -Version 7.0
<#
.SYNOPSIS
Isolated catalog import regression checks; run via Test-LocalStartup.ps1 -IncludeCatalogSeed.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string] $BaseUrl,
    [Parameter(Mandatory)][Microsoft.PowerShell.Commands.WebRequestSession] $ManagementSession,
    [Parameter(Mandatory)][hashtable] $ManagementHeaders,
    [Parameter(Mandatory)][string] $FixtureRoot
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not ([uri] $BaseUrl).IsLoopback -or -not $FixtureRoot.Contains('Contoso.Cms.Startup.')) {
    throw 'Seed regressions may only run inside the isolated startup fixture.'
}
function Invoke-SeedTestApi([string] $Path, [string] $Method = 'Get', $Body = $null) {
    $args = @{
        Uri = "$BaseUrl/umbraco/management/api/v1/$Path"; Method = $Method
        WebSession = $ManagementSession; Headers = $ManagementHeaders; SkipHttpErrorCheck = $true
    }
    if ($null -ne $Body) { $args.ContentType = 'application/json'; $args.Body = $Body | ConvertTo-Json -Depth 50 }
    $response = Invoke-WebRequest @args
    if ($response.StatusCode -lt 200 -or $response.StatusCode -ge 300) { throw "Seed test $Method $Path returned $($response.StatusCode): $($response.Content)" }
    if ($response.Content) { return ($response.Content | ConvertFrom-Json -AsHashtable) }
}
function Assert-SeedTest([bool] $Condition, [string] $Message) {
    if (-not $Condition) { throw $Message }
}
function Assert-SeedFailure([scriptblock] $Action, [string] $Pattern) {
    $message = $null
    try { & $Action }
    catch { $message = $_.Exception.Message }
    Assert-SeedTest ($null -ne $message -and $message -match $Pattern) "Expected failure '$Pattern', received '$message'."
}
function Get-TestValue($Document, [string] $Alias) {
    return ,@($Document.values | Where-Object alias -CEQ $Alias)[0].value
}

$repo = Split-Path $PSScriptRoot -Parent
$testRepo = Join-Path $FixtureRoot 'seed-import'
$null = New-Item -ItemType Directory -Path (Join-Path $testRepo 'scripts'), (Join-Path $testRepo 'data\catalog-seed')
$importer = Join-Path $testRepo 'scripts\Import-CatalogSeed.ps1'
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Import-CatalogSeed.ps1') -Destination $importer
Copy-Item -LiteralPath (Join-Path $repo 'data\catalog-seed\products.json') -Destination (Join-Path $testRepo 'data\catalog-seed\products.json')
$seed = Get-Content -LiteralPath (Join-Path $testRepo 'data\catalog-seed\products.json') -Raw | ConvertFrom-Json -AsHashtable
$originals = @{}
foreach ($id in @('11111111-1111-4111-8111-111111111111', '22222222-2222-4222-8222-222222222222',
    '33333333-3333-4333-8333-333333333333', 'dddddddd-dddd-4ddd-8ddd-dddddddddddd')) {
    $originals[$id] = Invoke-SeedTestApi "document/$id" | ConvertTo-Json -Depth 50 -Compress
}
$types = Invoke-SeedTestApi 'item/document-type/search?query=Product&take=100'
$productType = @($types.items | ForEach-Object { Invoke-SeedTestApi "document-type/$($_.id)" } | Where-Object alias -CEQ 'product')[0]
$beforeSchema = $productType | ConvertTo-Json -Depth 50 -Compress
$groups = Invoke-SeedTestApi 'filter/user-group?skip=0&take=100'
$admin = @($groups.items | Where-Object alias -CEQ 'admin')[0]
$userId = [guid]::NewGuid().ToString()
$clientId = 'umbraco-back-office-seed-test-' + [guid]::NewGuid().ToString('N')
$secret = [Convert]::ToBase64String([Security.Cryptography.RandomNumberGenerator]::GetBytes(32))
$credential = [pscredential]::new($clientId, (ConvertTo-SecureString $secret -AsPlainText -Force))
$null = Invoke-SeedTestApi 'user' 'Post' @{
    id = $userId; name = 'Seed regression'; email = 'seed-api@example.test'; userName = 'seed-api@example.test'
    kind = 'Api'; userGroupIds = @(@{ id = $admin.id })
}
$null = Invoke-SeedTestApi "user/$userId/client-credentials" 'Post' @{ clientId = $clientId; clientSecret = $secret }
$parameters = @{ BaseUrl = $BaseUrl; Credential = $credential }

& $importer @parameters
& $importer @parameters -Apply -Publish -WhatIf
Assert-SeedTest (-not (Test-Path -LiteralPath (Join-Path $testRepo '.contoso'))) 'Preview/WhatIf wrote an image cache.'
$afterSchema = Invoke-SeedTestApi "document-type/$($productType.id)" | ConvertTo-Json -Depth 50 -Compress
Assert-SeedTest ($afterSchema -ceq $beforeSchema) 'Preview/WhatIf changed schema.'
foreach ($p in $seed.products) {
    $response = Invoke-WebRequest "$BaseUrl/umbraco/management/api/v1/document/$($p.id)" -WebSession $ManagementSession -Headers $ManagementHeaders -SkipHttpErrorCheck
    Assert-SeedTest ($response.StatusCode -eq 404) 'Preview/WhatIf created a product.'
}
Assert-SeedFailure { & $importer -BaseUrl 'http://remote.example' -Credential $credential } 'HTTPS origin'
$badCredential = [pscredential]::new($clientId, (ConvertTo-SecureString 'invalid-secret' -AsPlainText -Force))
Assert-SeedFailure { & $importer -BaseUrl $BaseUrl -Credential $badCredential } 'authentication failed'
Write-Host 'PASS: preview/WhatIf leave schema, products, and cache unchanged; remote HTTP and invalid credentials fail closed.'

& $importer @parameters -Apply -Confirm:$false
$rows = 0
$features = 0
foreach ($p in $seed.products) {
    $saved = Invoke-SeedTestApi "document/$($p.id)"
    Assert-SeedTest ($saved.variants[0].state -ceq 'Draft') 'Import published a product without Publish.'
    foreach ($alias in $p.fields.Keys) {
        Assert-SeedTest ((Get-TestValue $saved $alias) -ceq $p.fields[$alias]) "Imported field differs: $($p.fields.sku).$alias."
    }
    $details = Get-TestValue $saved 'technicalDetails'
    $rows += $details.contentData.Count
    $features += @($p.fields.keyFeatures -split "`n").Count
    Assert-SeedTest ($details.contentData.Count -eq $p.technicalDetails.Count) 'Missing technical details.'
    for ($i = 0; $i -lt $details.contentData.Count; $i++) {
        Assert-SeedTest ($details.contentData[$i].values[0].value -ceq $p.technicalDetails[$i].label) 'Technical label mismatch.'
        Assert-SeedTest ($details.contentData[$i].values[1].value -ceq $p.technicalDetails[$i].value) 'Technical value mismatch.'
    }
    $gallery = Get-TestValue $saved 'imageGallery'
    Assert-SeedTest ($gallery.Count -eq 3) 'Expected three gallery images.'
    $files = @((Get-TestValue $saved 'productImage').src)
    foreach ($image in $gallery) {
        $media = Invoke-SeedTestApi "media/$($image.mediaKey)"
        $files += (Get-TestValue $media 'umbracoFile').src
    }
    for ($i = 0; $i -lt $files.Count; $i++) {
        $bytes = (Invoke-WebRequest "$BaseUrl$($files[$i])").Content
        $hash = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([byte[]] $bytes))
        $source = if ($i -eq 0) { $p.images[0] } else { $p.images[$i - 1] }
        Assert-SeedTest ($hash -ieq $source.sha256 -and $bytes.Length -eq $source.bytes) 'Stored image differs from the pinned source.'
    }
    $response = Invoke-WebRequest "$BaseUrl/umbraco/delivery/api/v2/content/item/$($p.id)" -SkipHttpErrorCheck
    Assert-SeedTest ($response.StatusCode -eq 404) 'Draft exposed through public Delivery API.'
}
Assert-SeedTest ($rows -eq 373 -and $features -eq 252) 'Curated feature/detail totals do not match the approved import.'
foreach ($id in $originals.Keys) {
    $actual = Invoke-SeedTestApi "document/$id" | ConvertTo-Json -Depth 50 -Compress
    Assert-SeedTest ($actual -ceq $originals[$id]) 'Import changed a baseline product or its publication state.'
}
Write-Host 'PASS: 20 drafts, 252 features, 373 technical rows, and all 80 image files match; original records and public draft boundaries preserved.'

$first = $seed.products[0]
$edited = Invoke-SeedTestApi "document/$($first.id)"
@($edited.values | Where-Object alias -CEQ 'description')[0].value = 'An editorial change that must survive reruns.'
$null = Invoke-SeedTestApi "document/$($first.id)" 'Put' @{
    values = $edited.values; variants = @($edited.variants | Select-Object name,culture,segment); template = $null
}
$editedBefore = Invoke-SeedTestApi "document/$($first.id)" | ConvertTo-Json -Depth 50 -Compress
& $importer @parameters -Apply -Publish -Confirm:$false
$editedAfter = Invoke-SeedTestApi "document/$($first.id)" | ConvertTo-Json -Depth 50 -Compress
Assert-SeedTest ($editedAfter -ceq $editedBefore) 'Rerun overwrote or published an existing draft.'

$last = $seed.products[-1]
$lastGallery = (Get-TestValue (Invoke-SeedTestApi "document/$($last.id)") 'imageGallery').mediaKey -join ','
$null = Invoke-SeedTestApi "document/$($last.id)/move-to-recycle-bin" 'Put'
Assert-SeedFailure { & $importer @parameters -Apply -Confirm:$false } 'identity conflict'
$null = Invoke-SeedTestApi "recycle-bin/document/$($last.id)" 'Delete'
$cacheFile = Join-Path $testRepo ".contoso\catalog-seed\images\$($last.images[0].sha256).webp"
$backup = [IO.File]::ReadAllBytes($cacheFile)
try {
    [IO.File]::WriteAllText($cacheFile, 'corrupt cache fixture')
    Assert-SeedFailure { & $importer @parameters -Apply -Confirm:$false } 'integrity check failed'
}
finally { [IO.File]::WriteAllBytes($cacheFile, $backup) }
& $importer @parameters -Apply -Publish -Confirm:$false
$published = Invoke-RestMethod "$BaseUrl/umbraco/delivery/api/v2/content/item/$($last.id)"
Assert-SeedTest ($published.properties.sku -ceq $last.fields.sku) 'Explicit Publish did not expose the newly created product.'
Assert-SeedTest ($published.properties.technicalDetails.items.Count -eq $last.technicalDetails.Count) 'Public block conversion lost technical details.'
Assert-SeedTest (($published.properties.imageGallery.id -join ',') -ceq $lastGallery) 'Resuming duplicated the gallery media instead of reusing it.'
$response = Invoke-WebRequest "$BaseUrl/umbraco/delivery/api/v2/content/item/$($first.id)" -SkipHttpErrorCheck
Assert-SeedTest ($response.StatusCode -eq 404) 'Publish on rerun published a preserved draft.'
$response = Invoke-WebRequest "$BaseUrl/umbraco/delivery/api/v2/content/item/aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa" -SkipHttpErrorCheck
Assert-SeedTest ($response.StatusCode -eq 404) 'Missing item did not return 404.'
Write-Host 'PASS: reruns preserve edits and drafts; trash conflicts and corrupt image caches stop; partial media is reusable; explicit Publish exposes only newly created products.'

$dropdownId = [guid]::NewGuid().ToString()
$categoryOptions = @('Tents', 'Sleeping Bags', 'Backpacks', 'Existing editorial category')
$null = Invoke-SeedTestApi 'data-type' 'Post' @{
    id = $dropdownId; name = 'Seed test categories'; editorAlias = 'Umbraco.DropDown.Flexible'
    editorUiAlias = 'Umb.PropertyEditorUi.Dropdown'; parent = $null
    values = @(@{ alias = 'multiple'; value = $false }, @{ alias = 'items'; value = $categoryOptions })
}
$updatedType = Invoke-SeedTestApi "document-type/$($productType.id)"
@($updatedType.properties | Where-Object alias -CEQ 'category')[0].dataType.id = $dropdownId
$updatedType.Remove('id')
$null = Invoke-SeedTestApi "document-type/$($productType.id)" 'Put' $updatedType
& $importer @parameters -Apply -Confirm:$false
$dropdown = Invoke-SeedTestApi "data-type/$dropdownId"
$actualOptions = @($dropdown.values | Where-Object alias -CEQ 'items')[0].value
foreach ($option in @($categoryOptions) + @($seed.products.fields.category | Sort-Object -Unique)) {
    Assert-SeedTest ($option -cin $actualOptions) "Category option '$option' was lost."
}
$null = Invoke-SeedTestApi "document/$($last.id)" 'Delete'
& $importer @parameters -Apply -Publish -Confirm:$false
$published = Invoke-RestMethod "$BaseUrl/umbraco/delivery/api/v2/content/item/$($last.id)"
Assert-SeedTest ($published.properties.category -ceq $last.fields.category) 'Dropdown category did not round-trip through the public API.'
$duplicateId = [guid]::NewGuid().ToString()
$duplicateValues = @('productName', 'sku', 'description', 'price' | ForEach-Object {
    @{ alias = $_; culture = $null; segment = $null; value = $first.fields[$_] }
})
$duplicateValues += @{ alias = 'category'; culture = $null; segment = $null; value = @($first.fields.category) }
$null = Invoke-SeedTestApi 'document' 'Post' @{
    id = $duplicateId; parent = $null; documentType = @{ id = $productType.id }; template = $null
    variants = @(@{ name = 'Duplicate SKU fixture'; culture = $null; segment = $null }); values = $duplicateValues
}
Assert-SeedFailure { & $importer @parameters -Apply -Confirm:$false } 'Duplicate seed SKU'
$null = Invoke-SeedTestApi "document/$duplicateId" 'Delete'
$galleryProperty = @($updatedType.properties | Where-Object alias -CEQ 'imageGallery')[0]
$galleryTypeId = $galleryProperty.dataType.id
$galleryProperty.dataType.id = @($updatedType.properties | Where-Object alias -CEQ 'productName')[0].dataType.id
$null = Invoke-SeedTestApi "document-type/$($productType.id)" 'Put' $updatedType
Assert-SeedFailure { & $importer @parameters -Apply -Confirm:$false } 'Incompatible editor'
$galleryProperty.dataType.id = $galleryTypeId
$null = Invoke-SeedTestApi "document-type/$($productType.id)" 'Put' $updatedType
Write-Host 'PASS: dropdown categories round-trip and retain editorial choices; duplicate SKUs and incompatible existing property editors fail closed.'
