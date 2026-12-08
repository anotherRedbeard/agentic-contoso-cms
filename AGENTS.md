# Repository instructions

## Start here

- This repository owns the Umbraco CMS **and all shared Azure infrastructure**.
  The companion website is a separate fork/checkout, not a subdirectory.
- For any clone, fork, setup, credentials, Azure, OIDC or GitHub-variable task,
  read `docs/ONBOARDING.md` first and follow its checkpoints.
- Local development is the default. Azure is optional and billable. No Azure
  access, GitHub variables or upstream credentials are needed to run locally.
- Read the actual `origin` in each checkout. Never assume the current GitHub user,
  upstream owner, repository names or adjacent folder names identify the forks.

## Local commands

- Prerequisites: .NET 10 SDK; PowerShell 7 for scripts. No Node/npm, Docker,
  SQL Server, paid Umbraco service or API key is required locally.
- Start: `dotnet run --project ./src/Contoso.Cms` (port 5000).
- A fresh Development checkout automatically copies the sanitized sample SQLite
  snapshot. Do **not** reinstall Umbraco, reset SQL/SQLite or replace local data.
- First start asks for a local team login privately in the terminal. An isolated
  fork can choose its own local login; never request the upstream team's password
  or put a password into chat, tracked files or command examples.
- Build: `dotnet build ./src/Contoso.Cms --configuration Release`.
- Isolated regression: `pwsh -File ./scripts/Test-LocalStartup.ps1`.
- Running-local-CMS API check: `pwsh -File ./scripts/Test-Catalog.ps1`.
- Infrastructure changes: compile both Bicep entries and run
  `scripts/Test-Infrastructure.ps1` and `scripts/Test-ForkBootstrap.ps1`.
  The latter mocks cloud commands; it must never provision real resources.

## Fork hosting

- Use `infra/Initialize-Fork.ps1`, beginning with its default `Plan` stage.
  Never deploy `infra/main.parameters.json` in a developer fork: it is the
  upstream maintainer's existing-environment example.
- Ask for the two fork identities, intended subscription/tenant, regions, exact
  temporary SQL setup IPv4, and explicit approval for each mutating stage.
  Do not infer consent to deploy from permission to write files or preview.
- The bootstrap generates ignored `.contoso/` state/parameters. Keep them private
  and preserve them for resumption. It refuses upstream checkouts, foreign groups,
  changed targets, unsupported OIDC templates and the wrong active subscription.
- An explicitly approved `Plan -Replan` may change regions/free-SQL choice only
  before provisioning, with both the fork group and bootstrap deployment absent.
  Never edit/delete saved state to bypass target checks or retarget resources.
- Free SQL is opt-in with `-UseFreeSqlDatabase`; keep its allowance and no-paid-
  overage setting consistent through CI. Exhaustion pauses SQL until next month;
  hosting/background CMS activity can consume the allowance. S0 stays default.
- CI may omit `AZURE_SQL_USE_FREE_LIMIT` only by preserving the existing database
  mode through a read-only ARM lookup. Stop on unreadable/ambiguous state; never
  assume a missing setting means paid SQL or copy another fork's configuration.
- Sequence: Plan -> Provision -> Initialize -> Finalize -> Verify.
  **Do not run normal Actions before Finalize.** Routine infrastructure keeps
  unattended installation off, so it cannot install a brand-new CMS database.
- First deployment uses local Linux publish artifacts; hosted SQL/content/login
  are independent of local SQLite. Never upload local database, media or keys.
- Finalize disables installation, removes setup-only SQL access and configures
  GitHub. Verify actual live settings rather than trusting ARM success alone.
- GitHub uses environment **variables** for identifiers/settings, OIDC for
  deployment authentication, and Key Vault for runtime secrets. Do not invent
  GitHub secrets or copy backoffice passwords, SQL tokens or keys into GitHub.
- GitHub OIDC subjects may include immutable owner/repository IDs. Read each
  fork's `sub_claim_prefix`; never construct name-only trust from memory.
- Keep one B2 plan, one Insights component and one workspace per fork environment.
  CMS owns shared infrastructure; the website workflow only deploys its app.
- Preserve the build gate, main-only environments, least-privilege identities,
  HTTPS, purge protection, publication boundaries and disabled SCM/FTP passwords.

## Boundaries and verification

- Do not change global Azure/GitHub credentials, weaken policy/MFA/SSO, grant
  broader roles, open SQL ranges, or bypass approvals to make setup work.
- Stop on quota, policy, permissions, unexpected existing resources or repeated
  failures. Explain the exact evidence and request a bounded recovery decision.
- Do not commit, push, dispatch Actions, provision or delete resources without
  explicit permission. PRs and non-main manual runs must never deploy.
- No local database reset, snapshot export or password rotation unless requested.
- Validate the actual website/catalog, draft and missing-item 404s, hosted login,
  and relevant workflow runs. Report exactly what ran; a mocked test or preview
  is not proof of a real Azure deployment.
- AI instructions guide assistants; GitHub environment policies, Azure RBAC and
  the script's checks provide enforcement. Never describe instructions as a
  replacement for those controls.
