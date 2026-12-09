# Repeatable Contoso catalog seeding

Use `scripts\Import-CatalogSeed.ps1` to reproduce the curated Contoso Outdoors
sample catalog in **your own Contoso CMS fork**, locally or in Azure. The same
script uses Umbraco 17's supported Management API against either database.
It does not copy SQLite, connect to SQL, require Azure CLI, deploy anything,
change the website, or run automatically at application startup.

## What is included

The versioned `data\catalog-seed\products.json` package contains the 20 products
curated on December 8, 2026:

- Seven categories, eleven brands, prices, descriptions, and 252 features.
- 373 editable technical-detail rows, care guidance, and warranty summaries.
- Three gallery images and an independently owned primary image per product:
  **60 media-library images plus 20 primary-image files**.
- Permanent source links, full license attribution, fictional-data disclosures,
  and notes retaining the source ambiguities and editorial corrections.

The importer adds the nine enrichment properties and the technical-detail
element/Block List configuration where missing. It also adds `productImage`
as an Image Cropper if the fork lacks it. Category can remain the baseline text
field; an existing single-select dropdown is extended without removing options.
It does not change existing property editors, prices, or publication decisions.
It does not recreate the source storefront, import full manuals as PDFs, or
seed users, credentials, or other backoffice settings.

The original four baseline products remain owned by the existing startup
seeder. In particular, this script never publishes or unpublishes `DRAFT-TENT`.

## 1. Prepare each target separately

1. Follow [onboarding](ONBOARDING.md) and start the Contoso CMS normally.
   Do not reset a database, rerun the installer, or replace its snapshot.
2. Use PowerShell 7 or newer. No additional modules are needed.
3. Sign into **that site's** backoffice privately. Under **Users**, choose
   **Create -> API User**, then add client credentials to that API User.
   The client ID starts with `umbraco-back-office-`.
4. Give the API User access to Settings, Content, and Media, the content/media
   roots, and the schema/create/save actions required by this import. Publishing
   also requires publish permission. Use a target-local, dedicated API User
   with the minimum permissions allowed by your team's policy. Schema setup
   requires elevated CMS permissions; do not broaden Azure roles to achieve it.
   The regression fixture uses an administrator API User, not an Azure identity.
5. Keep the client secret private. Never put it in this repository, command-line
   arguments, chat, GitHub variables/secrets, or a transcript. Revoke the
   temporary client credentials after seeding.

This is Umbraco's
[API User authentication](https://docs.umbraco.com/umbraco-cms/17.latest/manage-and-publish-content/users-and-members/users/api-users),
not your normal editor login, the Delivery API key, or Azure OIDC. Each developer
creates their own target's credentials; no upstream account is required.

**Media files are public even when attached to a draft.** Only fictional,
licensed sample assets belong in this package. Back up valuable editorial data
using your team's normal process before applying changes.

## 2. Preview

From the CMS repository, with the local CMS running:

```powershell
.\scripts\Import-CatalogSeed.ps1 -BaseUrl http://localhost:5000
```

Enter the API User's **client ID** as the credential username and its **client
secret** as the password in the private credential prompt.

Preview reports the exact target origin, version, schema-operation count, new
product count, and preserved products. It performs authenticated reads only:
no schema/content/media writes or image downloads. Authentication itself issues
an access token on the server. `-Apply -WhatIf` also previews without changes.

The target must have the normal invariant, root-level Contoso `product` type.
Unsupported Umbraco major versions, variants/compositions, incompatible editors,
additional required fields, duplicate SKUs, and identity conflicts stop the
import instead of overwriting them. Arbitrary unrelated Umbraco installations
are intentionally out of scope.

## 3. Apply as drafts (default)

```powershell
.\scripts\Import-CatalogSeed.ps1 -BaseUrl http://localhost:5000 -Apply
```

Review the target in the confirmation prompt. The importer downloads and
SHA-256 verifies all needed images **before making schema/content changes**.
Downloads use the pinned public Microsoft source; they do not depend on
any developer's hosted CMS. The ignored `.contoso\catalog-seed\images` cache
allows reuse without repeating downloads.

New products are saved as **drafts**. Inspect their fields, Block List rows,
gallery, and source notes in the backoffice before publishing.

To publish **new products during their initial import**, explicitly request it:

```powershell
.\scripts\Import-CatalogSeed.ps1 -BaseUrl http://localhost:5000 -Apply -Publish
```

`-Publish` affects **only products created in that invocation**. Running it
later does not publish existing drafts or editorial changes; publish those
through the backoffice. Each new record and its stored image bytes are checked
before publication. Normal Umbraco publication updates the Delivery API.

## 4. Seed an already-onboarded Azure CMS

Use exactly the same commands with **your own** CMS origin and its own API
User credentials, first previewing and then separately approving Apply:

```powershell
.\scripts\Import-CatalogSeed.ps1 -BaseUrl https://your-cms.example
.\scripts\Import-CatalogSeed.ps1 -BaseUrl https://your-cms.example -Apply
```

HTTPS is required except for HTTP loopback development. Redirects and
certificate-validation bypasses are not supported. No Azure resource or
application configuration changes are required.

For several invocations in the same private terminal, credentials can be kept
in memory rather than entered repeatedly:

```powershell
$apiCredential = Get-Credential -Message 'Target Umbraco API User client ID and secret'
.\scripts\Import-CatalogSeed.ps1 -BaseUrl http://localhost:5000 -Credential $apiCredential
.\scripts\Import-CatalogSeed.ps1 -BaseUrl http://localhost:5000 -Credential $apiCredential -Apply
Remove-Variable apiCredential
```

Do not serialize that credential. Access tokens are reused and renewed in
memory before expiry; neither tokens nor client secrets are written to files.
Avoid verbose HTTP tracing and PowerShell transcripts while using credentials.

## Reruns, conflicts, and interrupted imports

- Stable product keys match the original curated import. Existing matching
  products are skipped **entirely**, even if edited, unpublished, incomplete,
  or already published. A different key with the same SKU stops the import.
- Schema changes are additive. Existing fields and category options remain.
  Detected concurrent schema edits stop the run; avoid editing Settings during
  an import. Do not run two importers against one site concurrently.
- Media keys are deterministic. An interrupted import can reuse its folders
  and verified image files instead of duplicating them. Modified or trashed
  media cause an explicit conflict, not an overwrite.
- There is no cross-API transaction or automatic rollback. A failure can leave
  schema, media, or drafts already created, and with `-Publish` some new
  products may already be public. Stop, inspect the reported operation and
  server logs, and preview again before resuming.
- Existing records are never automatically repaired or republished. For example,
  if a run stops after saving a draft but before publishing it, finish that
  product's review/publication in the backoffice.
- A seed key in the Recycle Bin stops the import. Restore or resolve that item
  manually rather than recreating it under another ID.
- A failed cached-image hash check reports its exact cache file. Remove only
  that file and retry; do not delete onboarding state or reset the database.
- This tool does not delete sample data. Review any cleanup separately.

After draft import, verify all 20 new products are present in the backoffice
and their direct Delivery API routes return 404. After publishing, verify
their public routes return the expected products; missing routes must still
return 404. Do not assume the original prototype is unpublished on every site.
The existing catalog smoke script's default count/draft fixture describe the
baseline, not a catalog whose publication decisions have been edited.

## Validation

Run the opt-in integration checks:

```powershell
pwsh -NoProfile -File .\scripts\Test-LocalStartup.ps1 -IncludeCatalogSeed
```

These reuse the existing isolated startup fixture and ephemeral API User.
They do not touch your working CMS, hosted CMS, database snapshot, or normal
media directory. They need internet access to download the 60 pinned images.
Checks cover preview/WhatIf, invalid authentication, all 20 drafts, every
curated field and technical row, exact bytes of all 80 stored images,
baseline preservation, safe reruns, conflicts, corrupt cache rejection,
media reuse, and explicit publication/public 404 boundaries.

## Provenance

Catalog text is the reviewed editorial adaptation of Microsoft's fictional,
AI-generated Contoso Outdoors sample. Source contradictions and missing
measurements remain flagged rather than invented. See
[the redistribution notice](../data/catalog-seed/NOTICE.txt) and each product's
`sourceAttribution`/`sourceNotes` fields.

- Curated source: `microsoft-foundry/microsoft-ai-samples`,
  revision `1f9468b29b82054c1aeafd25eb6e3ad71da5dbc7`,
  `data/contoso-retail`.
- Original demo: `Azure-Samples/contoso-web`,
  revision `e13b0d346bdc0f2139552df6b9268cbe71b5b644`.

The versioned package includes source paths, SHA-256 hashes, and byte lengths
for images, not environment-specific media URLs, database exports, accounts,
or credentials. Product keys are portable sample identities, not a connection
to the site where the original import was performed.
