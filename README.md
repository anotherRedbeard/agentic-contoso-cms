# Agentic Contoso CMS

The editorial application and content API for Contoso, a fictional company with an
outdoor-gear catalog and support portal used to practice AI-assisted engineering
across the software development lifecycle.

The lab demonstrates how a team takes a bounded issue through investigation,
planning, implementation, testing, pull request review, and human approval.
It is a teaching environment, not a production reference architecture or a
demonstration of unattended software delivery.

## Status

The baseline is deliberately small: free, open-source Umbraco CMS, a local SQLite
database, and Umbraco's built-in Content Delivery API. The separate public website
calls the CMS for published products and their details. No commercial Umbraco
subscription, database server, Docker, or separate backend service is required.

## Fork and AI-assisted setup

Start with [the developer onboarding runbook](docs/ONBOARDING.md): fork both
applications, run locally first, and optionally bootstrap your own isolated
Azure environment with `infra/Initialize-Fork.ps1`. It discovers fork-specific
OIDC identities and generates deployment parameters and GitHub variables.
Do not copy the upstream deployment's names, IDs, login or parameter file.

`AGENTS.md` provides shared assistant instructions; `CLAUDE.md` imports them
for Claude Code and `.github/copilot-instructions.md` routes Copilot to them.
No global AI setup or upstream credentials are needed.

## Optional expanded sample catalog

To reproduce the curated Contoso Outdoors products, images, and enriched fields
in your or a teammate's local/Azure CMS, follow
[repeatable catalog seeding](docs/CATALOG-SEEDING.md). The PowerShell importer
previews by default, creates drafts unless explicitly told to publish new items,
and preserves existing editorial content. It uses each site's own Umbraco API
User; no database reset, website changes, or Azure deployment is needed.

## Companion repositories

| Repository | Responsibility |
| --- | --- |
| `agentic-contoso-cms` (this repository) | Umbraco editorial application, content models, publication rules, and content API |
| [agentic-contoso-web](../agentic-contoso-web/README.md) | Public-facing outdoor-gear catalog and support experience |
| `infra/` in this repository | Shared Azure Bicep infrastructure for both apps; isolated environments for developer forks |
| `agentic-engineering-workshop` (optional) | Delivery agenda, exercises, measurement approach, and customer-adaptation guidance |

Sibling checkouts are convenient, not required. Local links assume the default
folder names; use your actual fork paths if renamed. The workshop repository is
not a setup prerequisite. The names and sample domain are fictional.

## Learning goals

- Spread useful AI practices beyond individual power users.
- Give agents sufficient repository context and explicit task boundaries.
- Produce reviewable changes and meaningful validation evidence.
- Apply AI to requirements, QA, review, and delivery, not only code generation.
- Identify failures, request clarification, and escalate rather than bypass gates.
- Distinguish demonstrations in this lab from verified value in customer work.

## Application shape

A small fictional outdoor-gear catalog and support portal spans the CMS and public-web
repositories, using original sample content rather than customer data or a copy
of a customer's website.

Sample products include tents, backpacks, and sleeping bags, with setup guides
and care instructions as support content. Attributes such as capacity, weight,
and season provide familiar examples for filtering exercises.

| Area | Intended responsibility |
| --- | --- |
| Umbraco CMS on ASP.NET Core | Editorial UI, product descriptions, categories, support articles, and draft/publish behavior |
| Content API | Published content for the separate public website; prefer Umbraco's existing APIs |
| SQLite | Local, file-based persistence managed by Umbraco; no database server |
| Local .NET application | Run directly with `dotnet run`; no containers required |
| GitHub | Issues, pull requests, ownership, automated checks, and review across repositories |

Use two application repositories: an editorial CMS and a public website consuming
its published-content API. This separation provides a practical boundary for
cross-repository investigation, planning, implementation, and validation.
It does not require a third backend service: the CMS supplies the content backend.
Prefer Umbraco's existing content APIs and models where suitable rather than
duplicating content storage. A separate search index is not part of the baseline.

### Keep the baseline simple

- Use the free Umbraco CMS, not Umbraco Cloud or paid add-ons.
- Store content in local SQLite, not SQL Server or another database server.
- Use Umbraco's editor, publication rules, and Content Delivery API rather than
  writing a custom CMS, product database, or API layer.
- Start with a product list and product details; expand only for a specific need.
- Run locally first. Containers, Azure/Bicep, and hosted previews are optional
  future work, not setup prerequisites.
- Before remote hosting, define authentication, authorization, HTTPS, and secret
  handling. The development setup is not a production deployment recipe.

## Baseline scope

- A product content model with name, SKU, description, price, and category text.
- CMS editing and draft/publish behavior.
- Draft content excluded from public API responses, verified together with the
  public website's pages.
- Built-in published-content endpoints for the website's product list and details.
- A few fictional products and an unpublished draft for checking publication rules.
- A focused API smoke check.
- Clear local startup, shutdown, persistence, and reset instructions.

Search, richer category models, support documents, CI, and workshop templates can
be added as bounded follow-up exercises. They are not required to retrieve products.

### Out of scope initially

- Real commerce, payments, customer accounts, or enterprise integrations.
- A custom CMS, advanced editorial workflows, or CMS platform training.
- Required containers, Kubernetes, enterprise service topology, and automatic
  per-PR provisioning.
- A separate backend repository or search-index service.
- Mandatory commercial scanning integrations.
- Agent approval, autonomous merging, or production deployment.

## Exercise backlog

| Scenario | Engineering practice |
| --- | --- |
| Add a product attribute and category filter | Refine acceptance criteria and coordinate CMS, UI, API, and tests |
| Filter count disagrees with visible results | Investigate a defect and add regression coverage |
| Draft products appear in public results | Enforce publication rules across public access paths |
| A product has no support document | Handle missing data without breaking the page |
| A change fails CI | Diagnose the cause, make a bounded correction, and rerun checks |
| A draft PR needs reviewer changes | Interpret feedback and supply updated validation evidence |

Keep acceptance checks independent of the implementing agent where practical.
An agent's own generated tests may repeat its misunderstanding.

## Quality contract

Before implementation:

- Define scope, exclusions, acceptance criteria, and expected validation.
- Confirm that the task is suitable for bounded agent execution.
- Ask for clarification when requirements or permissions are ambiguous.

Before human review:

- Keep changes focused and explain their purpose.
- Run the relevant tests and checks; distinguish executed checks from suggestions.
- Report failures, limitations, and unresolved risks explicitly.
- Include reproduction or acceptance steps and validation evidence in the PR.

Before merge:

- Required checks and authorized human review remain mandatory.
- Agents must not weaken tests, suppress findings, change policy, or bypass gates
  merely to obtain a passing result.
- Limit correction attempts and escalate unresolved failures.

Security scanning may be added when an approved integration is available.
A proposed remediation is not verified until the relevant checks are rerun.

## Working together

- Keep the default branch runnable once the application exists.
- Use bounded issues and short-lived branches; review changes through PRs.
- Keep workshop instructions synchronized with actual CMS and web commands and behavior.
- Coordinate API-contract changes with the public-web repository and validate the
  combined behavior; identify dependent changes explicitly in issues and PRs.
- Maintain portable examples rather than customer-specific assumptions.
- Verify intended behavior, not just whether generated code compiles.

## Project structure

```text
src\Contoso.Cms\          Umbraco ASP.NET Core application and product initialization
scripts\Test-Catalog.ps1  Product API smoke checks (PowerShell 7)
scripts\Test-LocalStartup.ps1  Isolated snapshot, shared-login, and restart checks
data\Umbraco.sqlite.db    Committed sample catalog snapshot
README.md                Local workflow and API contract
```

The application targets .NET 10 and uses Umbraco CMS 17.8.2 (the free, open-source
17 LTS line). Install the [.NET 10 SDK](https://dotnet.microsoft.com/download/dotnet/10.0)
or a compatible newer SDK. PowerShell 7 is needed only for the smoke-check script.

## Run locally

From the repository root:

```powershell
dotnet run --project .\src\Contoso.Cms
```

On a clean Development checkout, startup automatically copies the committed
`data\Umbraco.sqlite.db` into the ignored local Data directory and connects to it.
**Do not install Umbraco again or manually copy the database.** The existing
catalog, document types, and publication decisions are already in the snapshot.

On the first start only, the terminal asks for the **shared CMS name, email, and
password supplied by the team**. Enter those same values, not a new personal
account. The password is hidden while typing and Umbraco saves its hash only in
the ignored local database. No credentials are committed or written to tracked
configuration. Later starts use the saved login without prompting again.

Open **http://localhost:5000/umbraco** and sign in with that shared email and
password. SQLite itself has no separate username or password. No manual
user-secrets setup, image-key generation, installation wizard, or restart after
installation is needed. The development image-signing key is generated once and
kept in the ignored `umbraco\Data\imaging-hmac.key` file.

For a noninteractive first start, supply `Catalog__SharedLogin__Name`,
`Catalog__SharedLogin__Email`, and `Catalog__SharedLogin__Password` securely through
the process environment. Do not put their values in Git or command examples.

Existing database connections and local databases are preserved, not replaced.
The automatic snapshot and shared-login setup run only in **Development**; hosted
environments require their own explicit database and secret configuration.

The CMS backoffice login timeout is two hours, configured by
`Umbraco:CMS:Global:TimeOut` in `src\Contoso.Cms\appsettings.json`.
This shared setting applies locally and after deployment unless overridden.
Restart the CMS and sign in again after changing it; automatic logout remains
enabled.

Edit products in Umbraco's **Content** section. Save to keep a draft; publish to
make a product available to the website. Existing products and editorial changes
are preserved on subsequent starts; sample data is not an ongoing synchronization
process.

### Product specification PDFs

Products support an optional **Specifications (PDF)** media picker with multiple
attachments. In **Content**, open a product, select or upload PDFs in that field,
then **Save and publish**. For a new product, also fill in the document name at
the very top, Product name, SKU, and Price.

Uploads use the dedicated **Product specification (PDF)** media type, cloned from
Umbraco's File type with a PDF-only upload field. Existing File/image upload
settings are unchanged. To reuse an existing PDF stored as the general File
media type, upload it as a Product specification (PDF) first. Documents are
optional; existing products do not need attachments.

The published Delivery API exposes `properties.specifications` as a media array
(or `null` when empty), with each item's `name`, `url`, and `extension`.
The website is unchanged; displaying specification links there is a separate
feature.

**Public files only:** Umbraco media URLs are accessible independently of
product publication. Saving a draft does not publish its attachment list, but
anyone who knows an uploaded media URL can access that file. Do not upload
confidential specifications. Removing an attachment removes the product link,
not the underlying media file; manage unused files separately in **Media**.

#### Updating existing local and Azure databases

No reset, snapshot export, direct SQL, or reinstall is required. After reviewing
the code, restart the updated local CMS normally. Its existing schema
initializer adds the missing optional product field, its data types, and the PDF
media type through Umbraco's services, preserving product values, publication
decisions, logins, and other data types. Repeated starts do not duplicate them.

For an existing Azure SQL environment, deploy the reviewed CMS change through
the normal approved deployment process and verify **Specifications (PDF)**
appears on an existing product. The same initializer operates on the existing
SQL database; no cloud mutation is part of the local implementation or tests.
The existing website ignores the added API property and requires no deployment.
Keep the configured persistent media storage and backups; never upload the
local SQLite database or local media as part of deployment.

The isolated regression copies the sanitized snapshot, uploads two generated
PDFs, rejects a non-PDF upload, verifies draft/publish boundaries and restart
persistence, and removes attachments. It does not change your normal database.
Run it from the CMS repository:

```powershell
pwsh -File .\scripts\Test-LocalStartup.ps1
```

The live SQLite file is `src\Contoso.Cms\umbraco\Data\Umbraco.sqlite.db`. The live
database, indexes, logs, media, and build outputs are excluded from Git; the shared
snapshot is tracked separately in `data\Umbraco.sqlite.db`. Stopping
the app does not erase content. To back up, stop the app and copy the
`src\Contoso.Cms\umbraco\Data` directory and any local `wwwroot\media` files.
For a deliberate local reset, stop the app, rename the Data directory to a
backup location, and clear the installer-written connection settings:

```powershell
dotnet user-secrets remove "ConnectionStrings:umbracoDbDSN" --project .\src\Contoso.Cms
dotnet user-secrets remove "ConnectionStrings:umbracoDbDSN_ProviderName" --project .\src\Contoso.Cms
```

If the installer wrote a `ConnectionStrings` section into an `appsettings` file
instead, remove that section too. The next Development run restores the committed
snapshot and asks for the shared login again. This replaces the active catalog
and local login, so keep the backup and do not reset a database you need.

### Shared database snapshot

`data\Umbraco.sqlite.db` contains the shared sample content, document types, property
values, content versions, and publication decisions, including unpublished edits.
It is a snapshot, not a shared live database. Coordinate exports: SQLite files
cannot be merged when two people edit independently. Media files are not included.

To publish your current local sample catalog, install Python 3 and run:

```powershell
python .\scripts\Export-Database.py
git add .\data\Umbraco.sqlite.db
git commit -m "Update shared sample catalog"
git push
```

The export uses SQLite's backup API, including committed WAL changes, and leaves
your running database untouched. It removes local login details, password hashes,
sessions, tokens, audit logs, and machine-specific runtime state, then compacts the
file so deleted credentials do not remain in free pages. The placeholder editor
has no usable password; first startup initializes it with the shared credentials
provided privately by the team. Review sample content for private data before every export.
The exporter rejects databases with extra editors, members, or webhooks rather
than assuming they are safe to publish.

Fresh clones use this snapshot automatically through `dotnet run`; no manual
copy or installation is required. Each developer has a separate local database
but uses the same CMS login supplied by the team. Passwords and password hashes
stay out of the committed snapshot.

Pulling a newer snapshot does not overwrite existing local editorial changes.
To deliberately adopt it, stop the CMS, back up the entire local Data directory
(including any WAL files), and follow the local reset instructions above. The
next start copies the new snapshot and accepts the team's shared login again.

In Development, browser calls are allowed from `http://localhost:3000` and
`http://localhost:5173`. Other browser origins need explicit configuration using
`Catalog:AllowedOrigins` (environment variable `Catalog__AllowedOrigins__0` for
the first entry). CORS is not authentication; the published product API is public.
Do not expose the development server to the internet.

Local Development uses HTTP, including backoffice sign-in. Its
`Umbraco:CMS:Global:UseHttps` setting is explicitly `false` only in
`appsettings.Development.json`; otherwise OpenIddict rejects local sign-in with
`ID2083`. This does not disable login or password checks. Keep HTTPS enabled for
remote hosting and do not deploy using the Development environment.

## Build and deploy with GitHub Actions

`.github/workflows/build-deploy.yml` builds on **every push** and pull request.
Only a successful **push or manual workflow run on `main`** can deploy. The `dev-infra` job first
previews and deploys shared Bicep infrastructure, then the `dev` job deploys
the same ZIP produced by the build job. Both use separate GitHub OIDC identities,
not publish-profile passwords. Pull requests never receive Azure deployment
access. The build runs catalog/login/restart checks and infrastructure safeguards.

The website repository has its own workflow and deployment identity. Shared
Bicep in this repository's `infra/` directory provisions both applications, so
there is only one owner for their shared infrastructure. Nothing is provisioned
merely by adding these files. Configure hosting and GitHub before pushing them
to `main`; otherwise the deployment job will fail due to missing configuration.

### One-time Azure setup

**Developer forks:** use [the onboarding runbook](docs/ONBOARDING.md) and its
guarded bootstrap stages instead. The examples below preserve the existing
upstream maintainer deployment. Their historical names and IDs are **not**
portable defaults for another developer.

The default is a **small, single-instance workshop**, not production: two .NET 10
Linux apps on **one shared B2 plan**, Azure SQL S0, Key Vault, and **one shared
Application Insights component** and Log Analytics workspace in East US 2. SQL is in
Central US because Azure restricted new SQL servers in East US 2 and East US during
deployment. This adds cross-region latency and possible transfer charges. Live retail
prices at preparation were about **$40/month base**, plus telemetry, bandwidth,
and other usage. SQL S0 is below Umbraco's recommended production SQL tier.
Quota was available when checked; it does not reserve capacity.

Review the resource names and repository OIDC prefixes in `infra/main.parameters.json` and the module
parameters before provisioning. You need Azure CLI with Bicep and permissions
to create the resources, role assignments, and managed identities. The signed-in
operator will be the SQL Entra administrator and a Key Vault Secrets Officer.
It must also be able to read the CMS managed identity's service principal in
Entra ID so setup can resolve its client ID for the SQL application SID.
No subscription IDs, operator identities, or passwords are committed.

Run these commands **manually, after approval**, from this repository in
PowerShell 7. Set `$operatorIp` to your public IPv4 address without a CIDR suffix.
Do not use the development database connection string.
If SQL reports a different client IP than a browser/IP lookup, use the SQL
connection's actual egress IP for the temporary setup rule.

```powershell
az login
az account set --subscription '<your-subscription-id>'
$operatorId = az ad signed-in-user show --query id -o tsv
$operatorName = az ad signed-in-user show --query displayName -o tsv
$operatorIp = Read-Host 'Your public IPv4 address for temporary SQL setup access'
$resourceGroupName = 'rg-contoso-dev-afee'
$existingTags = '{}'
$groupExists = az group exists --name $resourceGroupName
if ($LASTEXITCODE -ne 0) { throw 'Could not check the resource group.' }
if ($groupExists -eq 'true') {
    $existingTags = az group show --name $resourceGroupName --query tags -o json
    if ($LASTEXITCODE -ne 0) { throw 'Could not read existing resource-group tags.' }
    $existingTags = $existingTags | ConvertFrom-Json | ConvertTo-Json -Compress
}
$parameters = @(
    '@infra/main.parameters.json'
    "resourceGroupName=$resourceGroupName"
    "resourceGroupTags=$existingTags"
    "deployerObjectId=$operatorId"
    "operatorName=$operatorName"
    "deployedBy=$operatorName"
    "operatorIpAddress=$operatorIp"
    'initializeCms=true'
)
az deployment sub what-if --name contoso-dev --location eastus2 --template-file infra/main.bicep --parameters @parameters
# Review the what-if result before running the next command.
az deployment sub create --name contoso-dev --location eastus2 --template-file infra/main.bicep --parameters @parameters
```

If the preview reports `MFAforAzure`, sign in again with `az login`, complete MFA,
select the intended subscription, and rerun the preview. Do not bypass the policy.
Existing resource-group tags are preserved, but these commands do not create
governance exceptions. If inherited policy disables public networking, use
private connectivity or obtain an organization-approved exception before
deploying this public-endpoint workshop configuration.

SQL uses **Entra-only authentication**, not a database password. Its public
firewall permits only the CMS's possible outbound IPs and the specified setup
operator IP; it does not allow all Azure services. These outbound addresses can
be shared with other Azure tenants, so the firewall supplements authentication,
not replaces it. Use private networking for stronger production isolation.

Before deploying application code, install the `SqlServer` PowerShell module
22 or later if missing (`Install-Module SqlServer -Scope CurrentUser`), sign in
to `gh`, and run:

```powershell
pwsh -File ./infra/Initialize-Azure.ps1 -ConfigureGitHub
```

If that module is unavailable, pass `-SqlClientAssemblyPath` pointing to
`Microsoft.Data.SqlClient.dll` in a CMS publish directory for your platform.
This uses the application's existing SQL client instead of installing a module.

This grants the CMS managed identity `db_owner` **only in its own database**
(needed for Umbraco installation/upgrades), generates the initial hosted admin
password and image-signing key in Key Vault only if absent, and configures a
`dev` environment in each repository restricted to the `main` branch.
Key Vault RBAC can take several minutes to propagate; rerun initialization if
it initially returns 403. Existing secrets, tables, and content are not replaced.

The optional `-ConfigureGitHub` switch requires permission to configure both
GitHub repositories. To configure GitHub independently, without connecting to
SQL or generating secrets, run `pwsh -File ./infra/Configure-GitHub.ps1` after
the operator bootstrap. Existing environment approvals are preserved; conflicting
deployment branch policies stop setup rather than being silently replaced.
It sets these **environment variables** in each repository's main-only `dev`
environment; they are identifiers, not credentials:

| Variable | Value |
| --- | --- |
| `AZURE_CLIENT_ID` | That app's deployment managed identity client ID |
| `AZURE_TENANT_ID` | Azure tenant ID |
| `AZURE_SUBSCRIPTION_ID` | Azure subscription ID |
| `AZURE_RESOURCE_GROUP` | Shared hosting resource group |
| `AZURE_WEBAPP_NAME` | That repository's App Service name |

If configuring manually, use the `hosting` output of the `contoso-dev`
subscription deployment. Create the `dev` environment and restrict its deployment
branches to `main` before setting these variables. Each federated identity trusts
only that repository's exact OIDC subject prefix plus `:environment:dev` and has Website Contributor
at its own App Service, not subscription-wide Contributor. Both SCM and FTP
basic authentication remain disabled.

The CMS repository also gets a main-only **`dev-infra`** environment and a separate
`id-contoso-dev-afee-infra-deploy` identity. This identity has **Contributor on this
resource group only**, not subscription Owner or IAM write access. The operator
bootstrap (`infra/main.bicep`) creates the group and IAM assignments. Routine CI
uses `infra/resource-group.bicep` in incremental mode, keeps installation disabled
and setup SQL access closed, and leaves group tags and existing IAM assignments
untouched. Changes requiring new role assignments need another reviewed operator
bootstrap.

`dev-infra` has its own `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`,
`AZURE_SUBSCRIPTION_ID`, `AZURE_RESOURCE_GROUP`, and `AZURE_DEPLOYMENT_NAME`.
The helper populates these additional non-secret variables from the bootstrap's
`ciParameters` output:

| Variables | Bicep configuration |
| --- | --- |
| `AZURE_LOCATION`, `AZURE_SQL_LOCATION` | Existing resource regions |
| `AZURE_SQL_SERVER_NAME`, `AZURE_APPINSIGHTS_NAME` | SQL and shared telemetry component names |
| `AZURE_ENVIRONMENT_NAME`, `AZURE_ONBOARD_SESSION_ID` | Resource tagging |
| `AZURE_CREATED_AT`, `AZURE_DEPLOYED_BY` | Original creation/deployer metadata |
| `AZURE_SQL_ADMIN_OBJECT_ID`, `AZURE_SQL_ADMIN_NAME` | Existing SQL Entra administrator identity, not credentials |
| `AZURE_CMS_REPOSITORY`, `AZURE_WEB_REPOSITORY` | Repositories allowed by the corresponding OIDC trust |
| `AZURE_CMS_OIDC_SUBJECT_PREFIX`, `AZURE_WEB_OIDC_SUBJECT_PREFIX` | Exact GitHub-reported repository subject prefixes, including immutable IDs where enabled |

`infra/ci-variables.json` is the shared mapping used by setup and deployment.
The deployment helper rejects missing inputs or a different active subscription,
runs what-if before applying, and supports `-PreviewOnly`. Reviewers can be added
to `dev-infra` in GitHub; the setup helper does not remove existing reviewers.

New repositories use immutable OIDC subjects such as
`repo:<owner>@<owner-id>/<repository>@<repository-id>:environment:dev`.
Do not assume the older name-only format. Read each prefix with
`gh api repos/<owner>/<repository>/actions/oidc/customization/sub --jq .sub_claim_prefix`
and set `cmsOidcSubjectPrefix` / `webOidcSubjectPrefix` in the bootstrap parameters.
The GitHub setup helper reads these prefixes directly from GitHub and rejects
custom subject templates that need separate review. The infrastructure trust
uses the CMS prefix with `:environment:dev-infra`.

**No GitHub secrets are currently required by Bicep.** OIDC avoids an Azure client
secret; managed identity avoids a SQL password. The generated backoffice password
and imaging key stay in Key Vault and reach the app via Key Vault references.
The telemetry connection string is resolved by Bicep, not supplied by GitHub.
Do not duplicate these values into GitHub merely to create secrets. If a future
deployment genuinely needs a secret input, use an `@secure()` Bicep parameter,
a GitHub environment secret, and avoid logging or outputting it.

For a **new developer environment**, complete the runbook's operator bootstrap
first: Provision -> Initialize (CMS first, then website) -> Finalize.
Do not dispatch routine Actions before installation is complete and hardened:
routine infrastructure intentionally disables unattended installation.
Subsequent reviewed main pushes or manual main runs update infrastructure and
deploy CMS code; website Actions deploy only the website. PRs only build/test.
CI does not run SQL bootstrap. The first operator deployment creates a
**separate hosted sample catalog**; local SQLite and login are never uploaded.
Sign in at the deployed CMS `/umbraco` using `admin@contoso.example` and the
`cms-admin-password` secret from Key Vault. Change this password after setup.

After confirming the first login, rerun the reviewed Bicep deployment with
`initializeCms=false` and `operatorIpAddress=''` to remove installation settings.
Incremental deployments do not delete the old setup firewall rule; remove it
explicitly after initialization:

```powershell
az sql server firewall-rule delete --resource-group rg-contoso-dev-afee --server sql-contoso-dev-afee-2 --name setup-operator
```

### Data preservation and deployment behavior

Hosted content lives in Azure SQL. Media lives in the App Service's persistent
`/home/contoso/media`, **outside** `/home/site/wwwroot`. Deployment artifacts
contain neither the local catalog snapshot, credentials, nor uploaded media.
The CMS is briefly stopped while its code is cleanly extracted, then restarted
even if extraction fails. Umbraco needs a writable directory, so the CMS does
**not** use `WEBSITE_RUN_FROM_PACKAGE`. Caches can rebuild; SQL content, media,
and Key Vault secrets survive app deployments.

This is not zero-downtime deployment or automatic rollback. Failed smoke checks
fail the workflow but do not revert code or database migrations. Back up SQL and
media before upgrades. App Service persistence is not backup; deleting the app
can lose its media. Keep the plan single-instance, retain resource names, and do
not reuse these templates to overwrite an existing hosting environment.
Move media to Blob Storage and review SQL sizing/recovery before production.
Key Vault purge protection deliberately prevents immediate permanent deletion
or reuse of its name during its retention period.

### Debugging with Application Insights

Both App Services share the existing workspace-based Application Insights
resource **`appi-contoso-dev-afee-cms`**; its historical name does not limit it
to the CMS. Distinguish the two apps using `cloud_RoleName` in Application Insights
queries or `AppRoleName` in workspace queries. App Service's .NET agent captures
requests, dependencies, and exceptions; website-to-CMS `HttpClient` calls are
correlated within the same resource. No application SDK or local telemetry
connection string is added. Browser telemetry is disabled.

When migrating from separate components, first deploy the shared connection,
verify both apps' request/dependency telemetry, and only then remove the unused
`appi-contoso-dev-afee-web` component and its dedicated smart-detector alert.
Incremental Bicep deployment alone does not delete these old resources. Keep the
shared workspace, both apps, and the single B2 plan; there is no duplicate plan.

In the Azure portal, open **Application Insights > Failures**, **Transaction
search**, or **Application Map**. After reproducing an issue, allow a few minutes
for ingestion. In the shared workspace's **Logs**, inspect failures:

```kusto
AppRequests
| where TimeGenerated > ago(1h) and Success == false
| project TimeGenerated, AppRoleName, Name, ResultCode, OperationId
| order by TimeGenerated desc
```

Use an `OperationId` from a failed request to follow the request across both apps:

```kusto
union AppRequests, AppDependencies, AppExceptions
| where TimeGenerated > ago(1h) and OperationId == '<operation-id>'
| order by TimeGenerated asc
```

For startup failures before the agent loads, use **App Service > Log stream**
and **Diagnose and solve problems**; the CMS also writes Umbraco logs under its
application directory. Do not enable sensitive-data or SQL-parameter logging.
The workspace has 30-day retention and a 1 GB/day ingestion cap; exceeding it
can leave telemetry gaps. Custom `ILogger`/Serilog traces are not guaranteed by
autoinstrumentation; use the application logs or add explicit telemetry later.

References: [App Service monitoring and automatic instrumentation](https://learn.microsoft.com/azure/app-service/monitor-app-service?tabs=aspnetcore)
and [Umbraco on Azure Web Apps](https://docs.umbraco.com/umbraco-cms/run-in-production/infrastructure-and-ops/server-setup/azure-web-apps).

## Check the product API

To check the clean-checkout workflow in an isolated temporary directory:

```powershell
pwsh -File .\scripts\Test-LocalStartup.ps1
```

This builds a separate test instance with temporary test credentials, verifies
that the committed catalog starts without the installer, checks correct and
incorrect passwords, and restarts without supplying credentials again. It does
not change your running CMS, local login, or committed snapshot. Test files are
left in the temporary directory printed by the script for troubleshooting.

With the CMS running on `http://localhost:5000`, open another terminal
at the repository root:

```powershell
pwsh -File .\scripts\Test-Catalog.ps1
```

The fresh sample catalog contains three published products (`TRAIL-TENT`,
`RIDGE-PACK`, `SUMMIT-BAG`) and an unpublished `DRAFT-TENT`. The check exercises
the anonymous backoffice authorization redirect, list/detail responses, required
product values, and publication boundaries,
including a direct request for the known draft ID. It also checks browser CORS.
It exits nonzero on failure. The default expected published count is three;
after adding products, pass `-ExpectedPublishedCount` with your new count.
Use `-BaseUrl` when running the CMS at a different address.

`-InstallerOnly` is retained for explicitly testing a fresh installation with
`Catalog__UseSharedSnapshot=false`; it is not the normal shared-catalog startup.

## Product API

The public website reads Umbraco's built-in JSON API; it does not connect to
SQLite or use backoffice credentials. Normal requests return only published
content. Do not put an Umbraco preview API key in frontend code.

| Request | Purpose |
| --- | --- |
| `GET /umbraco/delivery/api/v2/content?filter=contentType:product&take=100` | Product list; response contains `total` and `items` |
| `GET /umbraco/delivery/api/v2/content/item/{id}` | Product details using the item's GUID `id` |

Each product has Umbraco's `id`, `name`, and `contentType` metadata plus
`properties.productName`, `properties.sku`, `properties.description`,
`properties.price`, and `properties.category`. Price is a sample catalog number,
not a checkout or inventory system. Use `skip` and `take` to page larger catalogs;
`total` is the overall match count, not the current page length.

For example, from the public-web application:

```javascript
const cmsUrl = 'http://localhost:5000';
const response = await fetch(
  `${cmsUrl}/umbraco/delivery/api/v2/content?filter=contentType:product&take=100`
);
if (!response.ok) throw new Error(`CMS returned ${response.status}`);
const { items, total } = await response.json();
// Render items using item.properties; fetch details using item.id.
```

The CMS must be running when the website fetches content. Configure the CMS base
URL in the web repository for its chosen framework. The repositories remain
independent; no website code is added here.

## Public sharing and licensing

This repository is publicly shared through GitHub. Its shared database must contain
only fictional sample content and no working credentials or authentication state.

- Use fictional data and original or appropriately licensed assets.
- Do not include customer code, confidential architecture, identifiers, engagement
  records, credentials, or internal-only materials.
- Keep secrets outside source control and provide placeholder examples only.
- Confirm applicable employer/customer sharing requirements.
- The repository includes an MIT license. Include required dependency/asset notices
  when adding third-party material.

## Next milestone

Connect `agentic-contoso-web` to the local product list and detail endpoints, then
verify the combined pages and unpublished-content boundary. Keep additional
features in small, separate issues rather than expanding the CMS baseline.
