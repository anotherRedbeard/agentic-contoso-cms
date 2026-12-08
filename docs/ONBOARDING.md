# Developer fork onboarding

This is the canonical setup runbook for humans, Copilot and Claude Code.
`AGENTS.md` is the portable instruction entry point; `CLAUDE.md` imports it and
`.github/copilot-instructions.md` points Copilot to it. Start the assistant inside
the relevant checkout, not just its parent folder. No global prompt, skill,
MCP server or personal configuration is required.

**Default: local development.** Azure is a separate, optional, billable opt-in.
Every developer owns two forks and a separate Azure environment. Never reuse
the upstream owner's resource names, Azure identities, subscription, passwords
or GitHub environments. Forks do not inherit usable deployment configuration.

## 1. Fork and clone both repositories

Fork `anotherRedbeard/agentic-contoso-cms` and
`anotherRedbeard/agentic-contoso-web` into your account or organization.
Clone **your forks**, preferably as siblings. Repository/folder renames are
supported; record both actual paths and `owner/repository` values.

```powershell
gh auth login
gh repo fork anotherRedbeard/agentic-contoso-cms --clone
gh repo fork anotherRedbeard/agentic-contoso-web --clone
# In each resulting checkout:
git remote -v
```

Confirm `origin` is your fork and `upstream`, if present, is the source repository.
Do not silently rewrite remotes. If already cloned, skip creation/cloning.
Enable GitHub Actions in both fork repositories when you want to use CI.
An unconfigured fork can build; Azure deployment jobs will fail closed until
the fork's environments are configured.

## 2. Get the local baseline working

Install .NET 10 SDK. Install PowerShell 7 if running the smoke checks/bootstrap.
Python 3 is only needed for a deliberately requested snapshot export.
No npm/Node, Docker, SQL Server, Azure account or paid Umbraco service is needed.
Node 24 runs the GitHub actions themselves; these applications run on .NET 10.

From the CMS fork:

```powershell
dotnet run --project ./src/Contoso.Cms
```

Startup copies the committed sanitized SQLite snapshot into ignored local
storage and asks once for a name, email and password. Choose the local login
your fork/team intends to use; enter it privately in the terminal. You do not
need any upstream credentials. Do not paste passwords into an AI conversation.
The placeholder account in the committed snapshot has no usable password.
Do **not** use the Umbraco installer or overwrite an existing local database.

Open `http://localhost:5000/umbraco`. In another terminal, from the website fork:

```powershell
dotnet run --project ./src/Contoso.Web
```

Open `http://localhost:5100`. The website calls the CMS server-to-server.
Its `Cms__BaseUrl` environment variable can override the default
`http://localhost:5000` without editing tracked files.

From the CMS fork:

```powershell
dotnet build ./src/Contoso.Cms --configuration Release
pwsh -File ./scripts/Test-LocalStartup.ps1
# With your normal local CMS running:
pwsh -File ./scripts/Test-Catalog.ps1
```

From the website fork, with both local apps running:

```powershell
dotnet build ./src/Contoso.Web --configuration Release
pwsh -File ./scripts/Test-Website.ps1
```

The isolated startup check uses temporary state; it does not reset your local
editorial database. The README documents backups and deliberate resets.
**Stop here if local development is all you need.**

## 3. Optional Azure: intake and preflight

Before any writes, the assistant must ask the developer to confirm:

| Input | Requirement |
| --- | --- |
| CMS fork | Detect from this checkout's `origin`; must be an administered fork |
| Website fork/path | Explicit `owner/repository` and its actual local checkout |
| Azure subscription/tenant | Developer-selected target; never copy upstream IDs |
| App/SQL regions | Availability, quota and organizational policy checked first |
| Temporary SQL setup IPv4 | One exact public IPv4; actual SQL egress can differ |
| Cost and mutation approval | Billable resources; review preview before each write |

Install Azure CLI/Bicep and GitHub CLI. Authenticate interactively yourself and
select your intended Azure subscription; the bootstrap does not switch accounts:

```powershell
az login
az account set --subscription '<your-subscription-id>'
az account show
gh auth status
```

The operator needs resource deployment and IAM-assignment rights in that
subscription (for example Owner), permission to resolve the app's managed
identity service principal in Entra, and administration of both GitHub forks.
This elevated operator is for bootstrap only, not a GitHub deployment identity.
Complete MFA/SSO normally; never use another identity to evade a policy.

SQL initialization needs the `SqlServer` PowerShell module 22+:

```powershell
# Install only if missing and after approving the install:
Install-Module SqlServer -MinimumVersion 22.0.0 -Scope CurrentUser
```

Alternatively, pass `-SqlClientAssemblyPath` at Initialize to an existing
`Microsoft.Data.SqlClient.dll` from a CMS publish for your local platform,
as described in the README. A Linux runtime artifact is not a substitute for
checking compatibility with your operator's PowerShell/runtime.

On Windows ARM64, the module's native SqlClient networking library can fail to
load with a `TdsParser`/`SNILoadHandle` exception. For this non-production workshop,
add `-UseManagedSqlNetworking` to the Initialize command below. It selects
SqlClient's managed Windows networking before loading the driver, only in that
PowerShell process; Entra authentication and mandatory TLS are unchanged.
Microsoft documents this mode for testing/debugging, not production use.
For production initialization, use a supported native client/runtime instead.

Hosting creates two Linux .NET 10 apps on one B2 plan, SQL S0, Key Vault, one
shared Insights component/workspace and three scoped deployment identities.
SQL S0 is the default. For a new workshop database, `-UseFreeSqlDatabase` selects
General Purpose serverless with the Azure SQL free allowance (subject to
subscription/region eligibility): 100,000 vCore seconds, 32 GB of data and 32 GB
of backup storage per month. Paid overages are disabled: SQL pauses until next
month if the allowance runs out. CMS background connections can prevent idle
auto-pause and consume the allowance even without visitors; this can interrupt
a workshop. Hosting, telemetry and other resources are still billable.
The choice is retained through bootstrap and routine infrastructure deployments;
do not remove the free-limit setting or enable paid overages as a fallback.
This is a small single-instance workshop, not production HA. B2/SQL and usage
incur ongoing charges; review current Azure pricing and your spending controls.
SQL can use a different approved region, with latency/transfer consequences.
This public-endpoint design needs organizational approval; if policy forbids
it, stop for a supported design/approved exception. The script never creates
policy exemptions or weakens networking/authentication controls.

## 4. Bootstrap your fork, one explicit stage at a time

Run from the CMS fork. **Do not use the committed `main.parameters.json`** for
a new developer: it preserves the upstream deployment's historical names/IDs.
The fork bootstrap ignores that file and generates its own parameters.

```powershell
pwsh -File ./infra/Initialize-Fork.ps1 -Stage Plan `
  -SubscriptionId '<your-subscription-id>' `
  -WebRepository '<your-owner>/<your-web-fork>' `
  -Location '<approved-app-region>' -SqlLocation '<approved-sql-region>' `
  -OperatorIpAddress '<your-exact-public-ipv4>'
```

Add `-UseFreeSqlDatabase` on the first Plan to opt in to free-limit SQL.
For example, `-Location westus3 -SqlLocation westus3 -UseFreeSqlDatabase`
places all resources in West US 3 when regional preflight checks pass.

Plan makes only read-only cloud/API calls and writes ignored `.contoso/` state.
Default names derive from the CMS fork's immutable repository ID:
`contoso-<id>`, `rg-contoso-<id>`, `sql-contoso-<id>`,
`app-contoso-<id>-cms`, `app-contoso-<id>-web`, and `kv-contoso-<id>`.
One shared Insights resource retains the `-cms` suffix for naming compatibility.
For a different name, set `-EnvironmentName` on the **first** Plan (lowercase,
maximum 18 characters, no consecutive/trailing hyphens). Each fork is intended
to have one such environment; global Azure names must still be available.

The bootstrap reads both repositories' actual OIDC subject prefixes from
GitHub, including immutable owner/repository IDs where enabled. It rejects
custom subject templates for review rather than guessing trust conditions.
It refuses the upstream checkout, another subscription, a foreign resource
group, a changed saved target, or a different deployment operator.

If an explicitly reviewed Plan has never been provisioned, `-Stage Plan -Replan`
can change only its app/SQL regions and free-SQL choice. For example:

```powershell
pwsh -File ./infra/Initialize-Fork.ps1 -Stage Plan -Replan `
  -Location westus3 -SqlLocation westus3 -UseFreeSqlDatabase
```

Replan requires both the fork resource group and the named bootstrap deployment
to be absent, and refuses saved provisioning/initialization progress. It never
changes subscription, fork pair, environment name or operator. Do not edit,
delete or move saved state to work around these checks; preserve partial
resources and request a bounded recovery decision instead. Review the new
preview and obtain fresh Provision approval after a replan.

Review the subscription, regions, resource names, cost, and complete what-if
result with the developer. Provision/Initialize/Finalize each request confirmation.
An assistant must obtain explicit approval before invoking each stage, not
automatically answer prompts or add `-Confirm:$false`.

```powershell
pwsh -File ./infra/Initialize-Fork.ps1 -Stage Provision
```

Provision reruns the preview, creates the fork-owned group and resources, and
temporarily enables unattended CMS installation and the exact SQL setup IP.
It preserves operator-managed group tags. If it fails, do not delete/recreate
resources to recover; inspect the error and ask for a bounded recovery plan.

```powershell
pwsh -File ./infra/Initialize-Fork.ps1 -Stage Initialize `
  -WebPath '<absolute-path-to-your-web-fork>'
```

Initialize checks the website origin, initializes SQL managed-identity
permissions and missing-only Key Vault secrets, publishes fresh Linux artifacts,
deploys the CMS first, waits for its sample catalog, then deploys/tests the website.
It never uploads local SQLite/content/login/media. Hosted sample content and
the hosted account are independent of local development.

**Why not Actions for the first install?** Routine infrastructure deliberately
sets `initializeCms=false`. Running it before the new hosted database is
initialized would remove the installation settings too early. This one-time
operator bootstrap installs first; normal CI takes over only after hardening.

Immediately run:

```powershell
pwsh -File ./infra/Initialize-Fork.ps1 -Stage Finalize
pwsh -File ./infra/Initialize-Fork.ps1 -Stage Verify
```

Finalize redeploys installation disabled with no setup IP, reads actual CMS
settings, removes only `setup-operator`, and configures GitHub using the fork's
deployment outputs. Incremental Bicep alone does not delete the temporary rule.
If ARM reports success but credentials remain, it still removes setup SQL access
and stops before GitHub configuration for a targeted correction instead of
claiming completion. Verify checks the hosted catalog and website.
Use the printed CMS URL and **`admin@contoso.example`**; obtain its password
privately from `cms-admin-password` in the printed Key Vault, not from local
credentials. Verify login yourself and change the initial password after setup.

Keep `.contoso/onboarding.json` and generated parameters ignored. They contain
non-secret target/resume metadata, never passwords. Do not copy another
developer's state. Repeated Initialize skips completed installation; repeated
Finalize/Verify preserve existing secrets/content and environment protections.
Normal app updates use Actions, not Provision/Initialize.

## 5. GitHub environments, variables and secrets

Finalize calls `Configure-GitHub.ps1 -DeploymentName <your-bootstrap-name>`.
It verifies the checkout matches the deployment and creates/configures:

| Repository/environment | Non-secret variables |
| --- | --- |
| CMS `dev`, website `dev` | `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `AZURE_RESOURCE_GROUP`, `AZURE_WEBAPP_NAME` |
| CMS `dev-infra` | Its separate `AZURE_CLIENT_ID`, tenant/subscription/group IDs, `AZURE_DEPLOYMENT_NAME`, plus every mapping in `infra/ci-variables.json` |

The mapping covers app/SQL regions, SQL/Insights names, environment and original
creation metadata, SQL Entra administrator ID/name, both fork names, and both
OIDC prefixes. It is the authoritative input list, not a copied set of upstream
values, including the typed SQL free-limit choice `AZURE_SQL_USE_FREE_LIMIT`
(`true` or `false`). Current bootstraps configure 20 `dev-infra` variables; each
app environment has five. Older bootstrap outputs may omit the SQL free-limit
choice; GitHub configuration leaves that optional variable unset rather than
inventing a value or requiring the environment to be bootstrapped again.

If `AZURE_SQL_USE_FREE_LIMIT` is absent/blank, routine infrastructure reads the
existing `contoso` database's free-limit flag through ARM and preserves it.
Legacy paid tiers that do not expose that flag remain paid; a serverless tier
without an explicit flag is ambiguous and stops. Thus an existing paid SQL
environment does not need a new variable just because free SQL support was
merged, and a free-limit environment does not silently switch to paid SQL if
its variable is missing. Other inputs remain required. Invalid explicit values,
unreadable/missing databases, or ambiguous billing mode stop before deployment.
This lookup uses the existing infrastructure identity's database read permission;
it does not connect to SQL or change permissions. New databases still require
the operator bootstrap, with free SQL an explicit opt-in.

All deployment environments restrict branches to `main`. Existing reviewers
are preserved; conflicting branch policies stop configuration. Add approvals
if desired; do not remove protections simply to make a run proceed.
Forks must not inherit upstream client IDs or deployment trust.

**No GitHub secrets are currently needed.** The app identities have Website
Contributor only on their own apps. The infrastructure identity has Contributor
only on the fork resource group, with no IAM-write permission. Bootstrap owns IAM.
OIDC uses the exact fork prefix plus `:environment:dev` or `:environment:dev-infra`.
SQL is passwordless; the CMS password and imaging key remain in Key Vault.
Never put runtime secrets into repository variables, chat, logs or instructions.

After explicit approval, trigger the already-configured workflows on `main`:

```powershell
gh workflow run build-deploy.yml --repo '<owner>/<cms-fork>' --ref main
gh run list --repo '<owner>/<cms-fork>' --workflow build-deploy.yml --limit 5
gh run watch '<cms-run-id>' --repo '<owner>/<cms-fork>' --exit-status
# Only after the CMS run succeeds:
gh workflow run build-deploy.yml --repo '<owner>/<web-fork>' --ref main
gh run list --repo '<owner>/<web-fork>' --workflow build-deploy.yml --limit 5
gh run watch '<web-run-id>' --repo '<owner>/<web-fork>' --exit-status
```

If GitHub schedules asynchronously, wait for the run matching your branch/SHA;
do not confuse an older success with this dispatch. Subsequent main pushes also
deploy. PRs/other branches build only. Build gates infrastructure, and both gate
CMS app deployment. Actions use SHA-pinned Node 24 releases; apps remain .NET 10.
Bootstrap never commits, pushes or dispatches workflows for you.

## 6. Recovery, acceptance and handoff

- Wrong login: local credentials and hosted `admin@contoso.example` are separate.
  Never reset a database just to resolve an email/password mismatch.
- OIDC `AADSTS700213`: compare the actual token subject with the fork's
  `sub_claim_prefix`, environment, issuer and audience. No legacy-name guessing,
  client secrets, wildcard trust or permission broadening.
- SQL setup failure: exact observed SQL egress can differ from an IP lookup.
  Stop; request approval for one exact replacement setup IP, never a range or
  "allow all Azure services". Before initialization completes, run
  `pwsh -File ./infra/Initialize-Fork.ps1 -Stage Plan -OperatorIpAddress '<exact-replacement-ipv4>'`,
  review its preview, then explicitly approve Provision again before retrying
  Initialize. A changed IP cannot skip this preview/apply sequence. After
  initialization, setup access stays off; do not reopen it for normal updates.
- Region/quota/policy/RBAC restrictions: stop and request a reviewed alternative.
  Do not silently change the saved subscription/regions, remove policy tags or
  impersonate another operator. Preserve partial resources and local state.
- GitHub API SSO/admin failures: developer reauthorizes normally; do not change
  repository visibility, branch gates or credentials to bypass the restriction.
- ARM success without intended settings: inspect actual app settings. Correct
  narrowly through reviewed Bicep; never enable CI on an unhardened first install.
- A stopped/failed app deployment is not a reason to reset SQL or rotate secrets.
  Read the deployment state/logs before retrying Initialize. A CMS upload failure
  attempts to restart the app in `finally`. Until Initialize and Finalize finish,
  initial settings and the exact setup IP can remain active: resolve promptly,
  do not dispatch Actions or leave a partial setup unreviewed. After successful
  initialization, recover hardening with Finalize, never Provision.

Acceptance: local builds/startup/API/website checks; actual successful CMS and
website Actions runs; hosted product listing/detail rendering, draft/missing
404s and backoffice login; B2 and shared Insights retained; install disabled,
credential setting keys absent, no setup SQL access, SCM/FTP passwords disabled.
Inspect shared telemetry by each app's `cloud_RoleName`; publishing a ZIP or
seeing HTTP 200 without valid content does not prove the integration works.

The assistant should report fork/branch/commit, subscription/group/regions,
printed URLs, checks actually executed, pending approvals and any blocked stage.
Mocked tests/what-if are not live-deployment evidence. Never claim Azure was
provisioned when only instructions or files were generated.

Teardown is a separately approved destructive operation: back up SQL/media,
verify the exact fork-owned group, and delete only that environment if requested.
Persistent App Service media is not backup; Key Vault purge protection prevents
immediate permanent deletion/name reuse. Never delete upstream/shared resources.
