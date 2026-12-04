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

## Companion repositories

| Repository | Responsibility |
| --- | --- |
| `agentic-contoso-cms` (this repository) | Umbraco editorial application, content models, publication rules, and content API |
| [agentic-contoso-web](../agentic-contoso-web/README.md) | Public-facing outdoor-gear catalog and support experience |
| `agentic-contoso-infra` (planned) | Shared Azure Bicep infrastructure for independently deployed environments |
| [agentic-engineering-workshop](../agentic-engineering-workshop/README.md) | Delivery agenda, exercises, measurement approach, and customer-adaptation guidance |

These are intended as sibling local repositories. The names and sample domain
are independent of any particular customer or delivery.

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

Edit products in Umbraco's **Content** section. Save to keep a draft; publish to
make a product available to the website. Existing products and editorial changes
are preserved on subsequent starts; sample data is not an ongoing synchronization
process.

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
