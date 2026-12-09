#Requires -Version 7.0
<#
.SYNOPSIS
Previews or imports the curated Contoso Outdoors catalog into a Contoso CMS fork.
.DESCRIPTION
Uses an Umbraco 17 API User, not an editor password, Azure credentials, or SQL.
Preview is the default. Apply adds missing schema, media, and draft products.
Existing products are never updated or published. Publish affects newly created
products only. See docs/CATALOG-SEEDING.md for setup, permissions, and recovery.
.EXAMPLE
.\scripts\Import-CatalogSeed.ps1 -BaseUrl http://localhost:5000
.EXAMPLE
.\scripts\Import-CatalogSeed.ps1 -BaseUrl https://your-cms.example -Apply -Publish
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)]
    [string] $BaseUrl,
    [pscredential] $Credential,
    [switch] $Apply,
    [switch] $Publish
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repo = Split-Path $PSScriptRoot -Parent
$seed = Get-Content -LiteralPath (Join-Path $repo 'data\catalog-seed\products.json') -Raw | ConvertFrom-Json -AsHashtable
$origin = $null
if (-not [uri]::TryCreate($BaseUrl, [UriKind]::Absolute, [ref] $origin) -or
    $origin.Scheme -notin @('http', 'https') -or $origin.UserInfo -or
    $origin.AbsolutePath -ne '/' -or $origin.Query -or $origin.Fragment -or
    ($origin.Scheme -ne 'https' -and -not $origin.IsLoopback)) {
    throw 'BaseUrl must be an HTTPS origin, or an HTTP loopback origin for local development, without credentials, paths, or queries.'
}
if ($Publish -and -not $Apply) { throw 'Publish requires Apply. Preview first, then explicitly apply and publish.' }
$BaseUrl = $origin.GetLeftPart([UriPartial]::Authority)
if ($seed.formatVersion -ne 1 -or $seed.products.Count -ne 20) { throw 'Unsupported or incomplete catalog seed package.' }
if ($seed.sourceBaseUrl -cne 'https://raw.githubusercontent.com/microsoft-foundry/microsoft-ai-samples/1f9468b29b82054c1aeafd25eb6e3ad71da5dbc7/data/contoso-retail') {
    throw 'The seed source must be the reviewed, pinned Microsoft sample revision.'
}
$ids = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$skus = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($p in $seed.products) {
    if (-not $ids.Add($p.id) -or -not $skus.Add($p.fields.sku) -or
        $p.images.Count -ne 3 -or $p.technicalDetails.Count -eq 0) { throw 'Invalid or duplicate seed product.' }
    foreach ($image in $p.images) {
        if ($image.path -cnotmatch '^images/[a-z0-9-]+/0[1-3]\.webp$' -or
            $image.sha256 -cnotmatch '^[a-f0-9]{64}$' -or $image.bytes -le 0) { throw 'Invalid seed image metadata.' }
    }
}
if ($null -eq $Credential) { $Credential = Get-Credential -Message "Umbraco API User client ID and client secret for $BaseUrl (not your editor login)" }
if ($null -eq $Credential -or $Credential.UserName -notlike 'umbraco-back-office-*') { throw 'An Umbraco API User client credential is required.' }
$token = $null
$tokenExpiry = [DateTime]::MinValue

function Get-SeedHeaders {
    if ([DateTime]::UtcNow -ge $script:tokenExpiry) {
        $response = Invoke-WebRequest "$BaseUrl/umbraco/management/api/v1/security/back-office/token" `
            -Method Post -ContentType 'application/x-www-form-urlencoded' -Body @{
                grant_type = 'client_credentials'
                client_id = $Credential.UserName
                client_secret = $Credential.GetNetworkCredential().Password
            } -SkipHttpErrorCheck -MaximumRedirection 0 -TimeoutSec 30
        if ($response.StatusCode -ne 200) { throw "API User authentication failed (HTTP $($response.StatusCode)). Check the target site's API User and client credentials." }
        $result = $response.Content | ConvertFrom-Json -AsHashtable
        if (-not $result.access_token -or $result.expires_in -le 30) { throw 'Invalid API User token response.' }
        $script:token = $result.access_token
        $script:tokenExpiry = [DateTime]::UtcNow.AddSeconds($result.expires_in - 30)
    }
    return @{ Authorization = "Bearer $script:token" }
}

function Invoke-SeedApi([string] $Path, [string] $Method = 'Get', $Body = $null, [switch] $AllowMissing, $Form = $null) {
    $parameters = @{
        Uri = "$BaseUrl/umbraco/management/api/v1/$Path"
        Method = $Method
        Headers = Get-SeedHeaders
        SkipHttpErrorCheck = $true
        MaximumRedirection = 0
        TimeoutSec = 60
    }
    if ($null -ne $Body) {
        $parameters.ContentType = 'application/json'
        $parameters.Body = $Body | ConvertTo-Json -Depth 50 -Compress
    }
    if ($null -ne $Form) { $parameters.Form = $Form }
    $response = Invoke-WebRequest @parameters
    if ($AllowMissing -and $response.StatusCode -eq 404) { return $null }
    if ($response.StatusCode -lt 200 -or $response.StatusCode -ge 300) {
        throw "$Method $Path failed (HTTP $($response.StatusCode)). Check API User permissions and the site's logs. No automatic write retry was attempted; preview again before resuming."
    }
    if ($response.Content) { return ($response.Content | ConvertFrom-Json -AsHashtable) }
}

function Get-SeedItems([string] $Path) {
    $skip = 0
    do {
        $separator = if ($Path.Contains('?')) { '&' } else { '?' }
        $page = Invoke-SeedApi "$Path${separator}skip=$skip&take=100"
        foreach ($item in $page.items) { $item }
        $skip += $page.items.Count
        if ($page.items.Count -eq 0 -and $skip -lt $page.total) { throw "Incomplete pagination for $Path." }
    } while ($skip -lt $page.total)
}

function Get-SeedTree([string] $Path, [string] $ParentId = '') {
    $route = if ($ParentId) { "$Path/children?parentId=$ParentId" } else { "$Path/root" }
    foreach ($item in @(Get-SeedItems $route)) {
        $item
        if ($item.hasChildren) { Get-SeedTree $Path $item.id }
    }
}

function New-SeedId([string] $Name) {
    $hash = [Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes("contoso-outdoors-seed-v1:$Name"))
    # UUIDv8 reserves custom hash-based identities; accidental UUIDv7s are rejected by Umbraco's media path scheme.
    $hash[7] = [byte] (($hash[7] -band 0x0f) -bor 0x80)
    $hash[8] = [byte] (($hash[8] -band 0x3f) -bor 0x80)
    return ([guid]::new([byte[]] $hash[0..15])).ToString()
}

function Get-SeedValue($Document, [string] $Alias) {
    $values = @($Document.values | Where-Object alias -CEQ $Alias)
    if ($values.Count -gt 1) { throw "Variant values are not supported for $Alias." }
    if ($values.Count -eq 1) { return ,$values[0].value }
    return $null
}

$changes = [Collections.Generic.List[object]]::new()
$dataTypes = @{}
$typeItems = @(Get-SeedTree 'tree/document-type' | Where-Object { -not $_.isFolder })
$types = @($typeItems | ForEach-Object { Invoke-SeedApi "document-type/$($_.id)" })
$productTypes = @($types | Where-Object alias -CEQ 'product')
if ($productTypes.Count -ne 1) { throw 'Expected one existing Contoso product document type. Start this fork normally before seeding.' }
$productType = $productTypes[0]
$productTypeBefore = $productType | ConvertTo-Json -Depth 50 -Compress
if ($productType.isElement -or $productType.variesByCulture -or $productType.variesBySegment -or
    -not $productType.allowedAsRoot -or $productType.compositions.Count -ne 0) {
    throw 'This importer requires the invariant, root-level Contoso product type without compositions.'
}
$server = Invoke-SeedApi 'server/information'
if ($server.version -notmatch '^17\.') { throw "Umbraco 17 is required; found $($server.version)." }

function Get-SeedDataType([string] $Id) {
    if (-not $dataTypes.ContainsKey($Id)) { $dataTypes[$Id] = Invoke-SeedApi "data-type/$Id" }
    return $dataTypes[$Id]
}

function Add-SeedDataType([string] $Name, [string] $Editor, [string] $Ui, [array] $Values = @()) {
    $id = New-SeedId "data-type:$Name"
    if ($dataTypes.ContainsKey($id)) { return $id }
    $existing = Invoke-SeedApi "data-type/$id" -AllowMissing
    if ($null -ne $existing) {
        if ($existing.name -cne $Name -or $existing.editorAlias -cne $Editor -or $existing.editorUiAlias -cne $Ui) {
            throw "Seed data type '$Name' has been customized or its identity is in use. Resolve it manually; it will not be overwritten."
        }
        $dataTypes[$id] = $existing
    }
    else {
        $definition = @{ id = $id; name = $Name; editorAlias = $Editor; editorUiAlias = $Ui; values = $Values; parent = $null }
        $dataTypes[$id] = $definition
        $changes.Add(@{ Path = 'data-type'; Method = 'Post'; Body = $definition })
    }
    return $id
}

function New-SeedProperty([string] $Alias, [string] $Name, [string] $DataTypeId, [string] $ContainerId, [int] $Order, [bool] $Mandatory = $false) {
    return @{
        id = New-SeedId "property:$ContainerId`:$Alias"
        container = @{ id = $ContainerId }; sortOrder = $Order
        alias = $Alias; name = $Name; description = 'Fictional demo content. Media and source notes are public, including media attached to drafts.'
        dataType = @{ id = $DataTypeId }; variesByCulture = $false; variesBySegment = $false
        validation = @{ mandatory = $Mandatory; mandatoryMessage = $null; regEx = $null; regExMessage = $null }
        appearance = @{ labelOnTop = $false }
    }
}

function Assert-SeedProperty($Type, [string] $Alias, [string[]] $Editors) {
    $properties = @($Type.properties | Where-Object alias -CEQ $Alias)
    if ($properties.Count -ne 1) { throw "Missing or ambiguous $($Type.alias).$Alias." }
    $property = $properties[0]
    if ($property.variesByCulture -or $property.variesBySegment) { throw "Variant property $Alias is not supported." }
    $dataType = Get-SeedDataType $property.dataType.id
    if ($dataType.editorAlias -cnotin $Editors) { throw "Incompatible editor for $($Type.alias).$Alias`: $($dataType.editorAlias)." }
    return $dataType
}

foreach ($alias in @('productName', 'sku', 'description')) {
    $null = Assert-SeedProperty $productType $alias @('Umbraco.TextBox', 'Umbraco.TextArea')
}
$null = Assert-SeedProperty $productType 'price' @('Umbraco.Decimal')
$categoryType = Assert-SeedProperty $productType 'category' @('Umbraco.TextBox', 'Umbraco.TextArea', 'Umbraco.DropDown.Flexible')
if ($categoryType.editorAlias -ceq 'Umbraco.DropDown.Flexible') {
    $categoryBefore = $categoryType | ConvertTo-Json -Depth 50 -Compress
    $multiple = @($categoryType.values | Where-Object alias -CEQ 'multiple')
    if ($multiple.Count -ne 1 -or $multiple[0].value -ne $false) { throw 'Category dropdown must be single-select.' }
    $options = @($categoryType.values | Where-Object alias -CEQ 'items')
    if ($options.Count -ne 1 -or $options[0].value -isnot [array]) { throw 'Unexpected category dropdown configuration.' }
    $missing = @($seed.products.fields.category | Sort-Object -Unique | Where-Object { $_ -cnotin $options[0].value })
    if ($missing.Count -gt 0) {
        $options[0].value += $missing
        $changes.Add(@{ Path = "data-type/$($categoryType.id)"; Method = 'Put'; Before = $categoryBefore; Body = @{
            name = $categoryType.name; editorAlias = $categoryType.editorAlias
            editorUiAlias = $categoryType.editorUiAlias; values = $categoryType.values
        } })
    }
}

$elements = @($types | Where-Object alias -CEQ 'productTechnicalDetail')
if ($elements.Count -gt 1) { throw 'Ambiguous technical-detail element type.' }
if ($elements.Count -eq 1) {
    $element = $elements[0]
    if (-not $element.isElement -or $element.variesByCulture -or $element.variesBySegment -or $element.compositions.Count) { throw 'Incompatible technical-detail element type.' }
    foreach ($alias in @('specLabel', 'specValue')) { $null = Assert-SeedProperty $element $alias @('Umbraco.TextBox', 'Umbraco.TextArea') }
    if (@($element.properties | Where-Object { $_.alias -notin @('specLabel', 'specValue') -and $_.validation.mandatory }).Count) {
        throw 'Technical-detail element has additional required properties.'
    }
}
else {
    $textId = Add-SeedDataType 'Contoso seed - Text' 'Umbraco.TextBox' 'Umb.PropertyEditorUi.TextBox'
    $areaId = Add-SeedDataType 'Contoso seed - Text area' 'Umbraco.TextArea' 'Umb.PropertyEditorUi.TextArea'
    $elementId = New-SeedId 'document-type:productTechnicalDetail'
    $groupId = New-SeedId 'container:technical-detail'
    $element = @{
        id = $elementId; alias = 'productTechnicalDetail'; name = 'Product technical detail'; description = 'A label/value specification row.'
        icon = 'icon-list'; allowedAsRoot = $false; variesByCulture = $false; variesBySegment = $false
        isElement = $true; collection = $null; parent = $null; allowedTemplates = @(); defaultTemplate = $null
        allowedDocumentTypes = @(); compositions = @()
        cleanup = @{ preventCleanup = $false; keepAllVersionsNewerThanDays = $null; keepLatestVersionPerDayForDays = $null }
        containers = @(@{ id = $groupId; parent = $null; name = 'Detail'; type = 'Group'; sortOrder = 0 })
        properties = @(
            (New-SeedProperty 'specLabel' 'Label' $textId $groupId 0 $true)
            (New-SeedProperty 'specValue' 'Value' $areaId $groupId 1 $true)
        )
    }
    $changes.Add(@{ Path = 'document-type'; Method = 'Post'; Body = $element })
}
$mediaItems = @(Get-SeedTree 'tree/media-type' | Where-Object { -not $_.isFolder })
$mediaTypes = @($mediaItems | ForEach-Object { Invoke-SeedApi "media-type/$($_.id)" })
$imageTypes = @($mediaTypes | Where-Object alias -CEQ 'Image')
$folderTypes = @($mediaTypes | Where-Object alias -CEQ 'Folder')
if ($imageTypes.Count -ne 1 -or $folderTypes.Count -ne 1) { throw 'The built-in Image and Folder media types are required.' }
$imageType = $imageTypes[0]
$folderType = $folderTypes[0]
$null = Assert-SeedProperty $imageType 'umbracoFile' @('Umbraco.ImageCropper')
$propertyDefinitions = @(
    @('productImage', 'Primary image', 'Umbraco.ImageCropper', 'Umb.PropertyEditorUi.ImageCropper', @()),
    @('brand', 'Brand', 'Umbraco.TextBox', 'Umb.PropertyEditorUi.TextBox', @()),
    @('keyFeatures', 'Key features', 'Umbraco.TextArea', 'Umb.PropertyEditorUi.TextArea', @()),
    @('technicalDetails', 'Technical details', 'Umbraco.BlockList', 'Umb.PropertyEditorUi.BlockList', @(
        @{ alias = 'blocks'; value = @(@{ contentElementTypeKey = $element.id; settingsElementTypeKey = $null; label = '{=specLabel}: {=specValue}' }) }
    )),
    @('careInstructions', 'Care and setup guidance', 'Umbraco.TextArea', 'Umb.PropertyEditorUi.TextArea', @()),
    @('warrantySummary', 'Warranty summary', 'Umbraco.TextArea', 'Umb.PropertyEditorUi.TextArea', @()),
    @('imageGallery', 'Image gallery', 'Umbraco.MediaPicker3', 'Umb.PropertyEditorUi.MediaPicker', @(
        @{ alias = 'multiple'; value = $true }
        @{ alias = 'filter'; value = $imageType.id }
    )),
    @('sourceUrl', 'Source URL', 'Umbraco.TextBox', 'Umb.PropertyEditorUi.TextBox', @()),
    @('sourceAttribution', 'Source attribution and license', 'Umbraco.TextArea', 'Umb.PropertyEditorUi.TextArea', @()),
    @('sourceNotes', 'Source notes (public)', 'Umbraco.TextArea', 'Umb.PropertyEditorUi.TextArea', @())
)
$addedProperties = @()
$containerId = New-SeedId 'container:product-enrichment'
foreach ($definition in $propertyDefinitions) {
    $alias, $name, $editor, $ui, $values = $definition
    if (@($productType.properties | Where-Object alias -CEQ $alias).Count) {
        $existing = Assert-SeedProperty $productType $alias @($editor)
        if ($alias -ceq 'technicalDetails') {
            $blocks = @($existing.values | Where-Object alias -CEQ 'blocks')
            if ($blocks.Count -ne 1 -or @($blocks[0].value | Where-Object { $_.contentElementTypeKey -eq $element.id -and -not $_.settingsElementTypeKey }).Count -ne 1) {
                throw 'Technical details must allow the productTechnicalDetail element without settings.'
            }
        }
        if ($alias -ceq 'imageGallery') {
            $multiple = @($existing.values | Where-Object alias -CEQ 'multiple')
            if ($multiple.Count -ne 1 -or $multiple[0].value -ne $true) { throw 'Image gallery must allow multiple images.' }
            $filter = @($existing.values | Where-Object alias -CEQ 'filter')
            if ($filter.Count -eq 1 -and $filter[0].value -and $imageType.id -notin ([string] $filter[0].value).Split(',')) {
                throw 'Image gallery must allow the built-in Image media type.'
            }
        }
    }
    else {
        $dataId = if ($editor -eq 'Umbraco.TextBox') { Add-SeedDataType 'Contoso seed - Text' $editor $ui }
            elseif ($editor -eq 'Umbraco.TextArea') { Add-SeedDataType 'Contoso seed - Text area' $editor $ui }
            else { Add-SeedDataType "Contoso seed - $name" $editor $ui $values }
        $addedProperties += New-SeedProperty $alias $name $dataId $containerId $addedProperties.Count
    }
}
$knownAliases = @('productName', 'sku', 'description', 'price', 'category') + @($propertyDefinitions | ForEach-Object { $_[0] })
foreach ($property in $productType.properties) {
    if ($property.validation.mandatory -and $property.alias -cnotin $knownAliases) {
        throw "Additional required product property '$($property.alias)' needs an explicit seed mapping."
    }
}
if ($addedProperties.Count) {
    $productType.containers += @{ id = $containerId; parent = $null; name = 'Contoso Outdoors'; type = 'Group'; sortOrder = $productType.containers.Count }
    $productType.properties += $addedProperties
    $update = @{} + $productType
    $update.Remove('id')
    $changes.Add(@{ Path = "document-type/$($productType.id)"; Method = 'Put'; Before = $productTypeBefore; Body = $update })
}

$documents = @{}
foreach ($tree in @('tree/document', 'recycle-bin/document')) {
    foreach ($item in @(Get-SeedTree $tree | Where-Object { $_.documentType.id -eq $productType.id })) {
        $document = Invoke-SeedApi "document/$($item.id)"
        $sku = Get-SeedValue $document 'sku'
        if ($sku -and $skus.Contains([string] $sku)) {
            if ($documents.ContainsKey($sku)) { throw "Duplicate seed SKU '$sku' exists on the target." }
            $documents[$sku] = $document
        }
    }
}
$newProducts = @()
foreach ($p in $seed.products) {
    $existing = Invoke-SeedApi "document/$($p.id)" -AllowMissing
    if ($null -ne $existing) {
        if ($existing.isTrashed -or $existing.documentType.id -ne $productType.id -or
            (Get-SeedValue $existing 'sku') -cne $p.fields.sku) { throw "Seed identity conflict for $($p.fields.sku); restore/resolve manually." }
        Write-Host "PRESERVE $($p.fields.sku) $($p.fields.productName) (content and publication unchanged)"
    }
    elseif ($documents.ContainsKey($p.fields.sku)) {
        throw "SKU $($p.fields.sku) exists under another ID. Resolve manually; no duplicate will be created."
    }
    else { $newProducts += $p }
}
Write-Host "Target: $BaseUrl (Umbraco $($server.version))"
Write-Host "Plan: $($changes.Count) schema operations; $($newProducts.Count) new products; $($seed.products.Count - $newProducts.Count) preserved."
Write-Host "New products: $(if ($Publish) { 'PUBLISHED' } else { 'DRAFT' }). Media files are always public."
foreach ($change in $changes) { Write-Host "SCHEMA $($change.Method) $($change.Body.name) ($($change.Path))" }
foreach ($p in $newProducts) { Write-Host "CREATE $($p.fields.sku) $($p.fields.productName)" }
if (-not $Apply) {
    Write-Host 'Preview only. No schema, content, media, or image-cache writes. API authentication issues an access token.'
    return
}
if ($changes.Count -eq 0 -and $newProducts.Count -eq 0) {
    Write-Host 'Nothing to apply.'
    return
}
if (-not $PSCmdlet.ShouldProcess($BaseUrl, "Apply $($changes.Count) schema operations and create $($newProducts.Count) $(if ($Publish) { 'published' } else { 'draft' }) products")) { return }

$cache = Join-Path $repo '.contoso\catalog-seed\images'
[IO.Directory]::CreateDirectory($cache) > $null
foreach ($p in $newProducts) {
    foreach ($image in $p.images) {
        $file = Join-Path $cache "$($image.sha256).webp"
        if (-not (Test-Path -LiteralPath $file)) {
            Invoke-WebRequest "$($seed.sourceBaseUrl)/$($image.path)" -OutFile $file -TimeoutSec 60 -MaximumRedirection 0
        }
        if ((Get-Item -LiteralPath $file).Length -ne $image.bytes -or (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash -ine $image.sha256) {
            throw "Image integrity check failed for $($image.path). Remove only the named cached file '$file' and rerun. No schema/content writes have started."
        }
    }
}
foreach ($change in $changes) {
    if ($change.ContainsKey('Before')) {
        $current = Invoke-SeedApi $change.Path | ConvertTo-Json -Depth 50 -Compress
        if ($current -cne $change.Before) { throw "Schema changed during the import at $($change.Path). Preview again; no concurrent edits will be overwritten." }
    }
    $null = Invoke-SeedApi $change.Path $change.Method $change.Body
}

function Ensure-SeedMedia([string] $Id, [string] $Name, [string] $TypeId, $Parent, $Values = @()) {
    $existing = Invoke-SeedApi "media/$Id" -AllowMissing
    if ($null -ne $existing) {
        if ($existing.isTrashed -or $existing.mediaType.id -ne $TypeId -or
            $existing.variants.Count -ne 1 -or $existing.variants[0].name -cne $Name) { throw "Seed media identity conflict at $Id." }
        return $existing
    }
    $null = Invoke-SeedApi 'media' 'Post' @{
        id = $Id; parent = $Parent; mediaType = @{ id = $TypeId }
        variants = @(@{ name = $Name; culture = $null; segment = $null }); values = $Values
    }
    return (Invoke-SeedApi "media/$Id")
}

function New-SeedUpload($Image) {
    $id = [guid]::NewGuid().ToString()
    $null = Invoke-SeedApi 'temporary-file' 'Post' -Form @{ Id = $id; File = Get-Item -LiteralPath (Join-Path $cache "$($Image.sha256).webp") }
    return @{ temporaryFileId = $id; src = $null; crops = @(); focalPoint = @{ left = 0.5; top = 0.5 } }
}

function Assert-SeedImage($FileValue, $Image) {
    if (-not $FileValue -or -not $FileValue.src -or -not $FileValue.src.StartsWith('/media/')) {
        throw 'Seed image does not have a local media path.'
    }
    $response = Invoke-WebRequest "$BaseUrl$($FileValue.src)" -TimeoutSec 30 -MaximumRedirection 0
    if ($response.Content -isnot [byte[]] -or $response.Content.Length -ne $Image.bytes -or
        [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($response.Content)) -ine $Image.sha256) {
        throw "Stored seed image differs from the pinned source: $($Image.path). Resolve it manually; media will not be overwritten."
    }
}

if ($newProducts.Count) {
    $rootId = New-SeedId 'media:root'
    $null = Ensure-SeedMedia $rootId 'Contoso Outdoors (seed)' $folderType.id $null
}
foreach ($p in $newProducts) {
    $folderId = New-SeedId "media:folder:$($p.id)"
    $null = Ensure-SeedMedia $folderId $p.fields.productName $folderType.id @{ id = $rootId }
    $gallery = @()
    for ($i = 0; $i -lt 3; $i++) {
        $image = $p.images[$i]
        $mediaId = New-SeedId "media:$($p.id):$i"
        $media = Invoke-SeedApi "media/$mediaId" -AllowMissing
        if ($null -eq $media) {
            $fileValue = New-SeedUpload $image
            $media = Ensure-SeedMedia $mediaId "$($p.fields.productName) - image $($i + 1)" $imageType.id @{ id = $folderId } @(
                @{ alias = 'umbracoFile'; culture = $null; segment = $null; value = $fileValue }
            )
        }
        else { $media = Ensure-SeedMedia $mediaId "$($p.fields.productName) - image $($i + 1)" $imageType.id @{ id = $folderId } }
        Assert-SeedImage (Get-SeedValue $media 'umbracoFile') $image
        $gallery += @{ key = New-SeedId "picker:$($p.id):$i"; mediaKey = $mediaId; crops = @(); focalPoint = $null }
    }
    $blockValue = @{ layout = @{ 'Umbraco.BlockList' = @() }; contentData = @(); settingsData = @(); expose = @() }
    for ($i = 0; $i -lt $p.technicalDetails.Count; $i++) {
        $row = $p.technicalDetails[$i]
        $key = New-SeedId "row:$($p.id):$i"
        $blockValue.layout['Umbraco.BlockList'] += @{ contentKey = $key; settingsKey = $null }
        $blockValue.contentData += @{
            contentTypeKey = $element.id; key = $key; values = @(
                @{ alias = 'specLabel'; culture = $null; segment = $null; value = $row.label }
                @{ alias = 'specValue'; culture = $null; segment = $null; value = $row.value }
            )
        }
        $blockValue.expose += @{ contentKey = $key; culture = $null; segment = $null }
    }
    $fields = @{} + $p.fields
    if ($categoryType.editorAlias -ceq 'Umbraco.DropDown.Flexible') { $fields.category = @($fields.category) }
    $fields.productImage = New-SeedUpload $p.images[0]
    $fields.imageGallery = $gallery
    $fields.technicalDetails = $blockValue
    $values = @($fields.GetEnumerator() | ForEach-Object { @{ alias = $_.Key; culture = $null; segment = $null; value = $_.Value } })
    $null = Invoke-SeedApi 'document' 'Post' @{
        id = $p.id; parent = $null; documentType = @{ id = $productType.id }; template = $null
        variants = @(@{ name = $p.fields.productName; culture = $null; segment = $null }); values = $values
    }
    $saved = Invoke-SeedApi "document/$($p.id)"
    if ($saved.variants.Count -ne 1 -or $saved.variants[0].state -cne 'Draft' -or
        (Get-SeedValue $saved 'sku') -cne $p.fields.sku -or
        (Get-SeedValue $saved 'technicalDetails').contentData.Count -ne $p.technicalDetails.Count -or
        (Get-SeedValue $saved 'imageGallery').Count -ne 3) { throw "Draft verification failed for $($p.fields.sku). Nothing else will be published." }
    foreach ($alias in $p.fields.Keys) {
        $actual = Get-SeedValue $saved $alias
        if ($alias -ceq 'category' -and $categoryType.editorAlias -ceq 'Umbraco.DropDown.Flexible') {
            if (@($actual).Count -ne 1) { throw "Unexpected saved category for $($p.fields.sku)." }
            $actual = @($actual)[0]
        }
        if ($actual -cne $p.fields[$alias]) { throw "Saved field differs for $($p.fields.sku).$alias; review the draft manually." }
    }
    Assert-SeedImage (Get-SeedValue $saved 'productImage') $p.images[0]
    if ($Publish) {
        $null = Invoke-SeedApi "document/$($p.id)/publish" 'Put' @{ publishSchedules = @(@{ culture = $null; schedule = $null }) }
        $saved = Invoke-SeedApi "document/$($p.id)"
        if ($saved.variants[0].state -cne 'Published') { throw "Publication verification failed for $($p.fields.sku)." }
    }
    Write-Host "CREATED $($p.fields.sku) $($p.fields.productName) ($($saved.variants[0].state))"
}
Write-Host 'Import completed. Existing editorial content and publication decisions were preserved.'
