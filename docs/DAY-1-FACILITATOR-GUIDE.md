# Day 1: Everyday Development with GitHub Copilot

**Duration:** 120 minutes. **Audience:** About 10 developers with Git experience;
some already use Copilot.  
**Session leads:** Jay and Andrew.  
**Format:** Live issue workflows in VS Code, Copilot CLI, and the GitHub
Copilot desktop app, with all prompts included below. The 120-minute
limit is fixed; continue into the later implementations as the actual pace allows,
without promising three completed features.
Use these notes/prompts to repeat the workflow in your own repository after the
session. There are no scheduled live code-along exercises.

## 1. What we are promising

Use the sample application, not customer code. No Azure or other cloud
infrastructure setup is needed. Copilot and GitHub still require connectivity,
sign-in, appropriate access, and applicable organization policies.

The session demonstrates how to do the following; participants then practice
these techniques independently in their own repositories:

1. Ask useful repository questions and check answers against actual files.
2. Turn a vague issue into a bounded plan and observable acceptance criteria.
3. Give an agent enough context without granting unnecessary authority.
4. Inspect tool calls, approve appropriate actions, and redirect unsafe work.
5. Make a small change, review the diff, validate locally, and open a linked PR.
6. Explain what changes when moving from VS Code to CLI or the desktop app.

**Success is not three completed features.** Success is one understandable,
reviewable change with evidence, plus an informed choice of tool for the next task.
An unresolved failure reported honestly is better than an unsupported success claim.

### How to use this guide

Follow the session from top to bottom: fundamentals, app understanding, planning
before editing, implementation, local validation, and PR review. The later CLI and
desktop sections include the same complete workflow in their native interfaces.

The CLI and desktop sections have a clear break before their extended implementation
scripts. If time is short, skip ahead using the link at that break; the complete
scripts remain here for independent practice. Do not skip validation to finish a
feature. Start later sections early when the pace allows.

### After the session

Use this same guide, including its numbered prompts and diagrams, for self-paced
follow-up. Optional background references:
[AI controls field guide](AI-CONTROLS-FIELD-GUIDE.md) and
[models/harnesses companion](AI-TOOLS-DISCUSSION-COMPANION.md).

Repeat the demonstrated workflow in your own sample forks or another approved
repository. Adapt paths, issue references, acceptance criteria, and commands rather
than blindly executing sample prompts. The CLI/desktop demonstrations do not
require everyone to install those products.
Bring questions, observations, blockers, and ideas back to shape Day 2.

Four-week framing:

- **Week 1:** Everyday issue-to-PR workflow.
- **Week 2:** Working theme: customization, repository instructions, AGENTS.md,
  and skills; refine the agenda using the team's follow-up experience.
- **Week 3:** Agentic development on a multi-step task.
- **Week 4:** What worked for the team and which practices to keep.

## 2. Run of show

Times are elapsed minutes, not clock times. Jay leads every segment; Andrew's
suggested support role is listed separately.

| Time | Minutes | Jay: action and teaching point | What participants observe / take away | Andrew: support |
| --- | ---: | --- | --- | --- |
| 0-10 | 10 | Welcome, outcomes, four-week plan, quick show of hands on Copilot use. Show the unchanged website. | Name one small real task they want help with. | Capture questions and check access problems. |
| 10-25 | 15 | Explain prompt, context, model, tools, and permissions. Improve one vague prompt. Inspect a read-only tool call. | A reusable task-brief pattern and the difference between capability and consent. | Capture questions; park deep customization topics for Week 2. |
| 25-40 | 15 | Ask Copilot to trace a product from CMS to browser. Open the cited files and distinguish facts from guesses. | How to connect a repository explanation to actual evidence. | Flag unsupported claims and collect repository-understanding questions. |
| 40-55 | 15 | Open issue 1, clarify scope, agree acceptance criteria, request a plan with no source edits. | A bounded plan, explicit assumptions, and observable acceptance checks. | Watch for invented API fields and uncontrolled scope. |
| 55-80 | 25 | Approve the plan, implement the image change, inspect tool calls, read the diff, build and verify actual behavior. | A focused change and the distinction between compilation, regression checks, and feature evidence. | Capture surprises and flag the hard stop at minute 80. |
| 80-95 | 15 | Review scope and evidence; explicitly approve a commit and branch push; open a draft PR linked to the correct issue. | A reviewable draft PR with the correct target, issue, and honest validation results. | Check that PR evidence distinguishes build, smoke checks, and feature checks. |
| 95-103 | 8 | Nominal CLI slot for issue 2. Start earlier if ahead; use C01-C06 below as time permits. | Native CLI planning, implementation, validation, and PR steps reached in the available time; similarities/differences made explicit. | Track actual progress; do not skip checks or troubleshoot installs live. |
| 103-111 | 8 | Nominal desktop slot for issue 3. Start earlier if ahead; use D01-D06 below as time permits. | Deliberate workspace/base selection and the native desktop workflow reached in the available time. | Confirm the intended base and stop new work before the closing block. |
| 111-120 | 9 | Review checklist, questions, resources, and the self-paced replay assignment. | Notes/prompts to use independently and what feedback to bring to Day 2. | Capture follow-ups and explain how replay feedback will inform Day 2. |

No participant implementation pauses are scheduled. The times are pacing
waypoints, not reasons to stall a faster walkthrough. Reclaim time by keeping
explanations focused, not by skipping verification or silently narrowing requirements.
The eight-minute later slots are not estimates for completing whole features.

**Checkpoints:** Aim to reach an approved first plan by 55 and show the first PR
workflow by 95; advance earlier when ready. At 80, stop expanding unfinished image
work and choose an honest recovery/handoff. At 111, stop starting new actions and
close with actual results and the replay assignment.

### The class Git workflow

Start from the confirmed `main` baseline in the intended repository. Implement
each issue on its own feature branch and open its PR back to `main`.
Do not edit directly on main. Publishing a PR does not authorize merging or deploying.

The three issue workflows can start independently from main; do not assume an
earlier demo's unmerged changes exist in another branch. Preserve the features
actually present in the chosen baseline. If an issue turns out to depend on
another change, identify that dependency and agree a plan rather than silently
switching bases or merging a PR.

---

## 10-25 min: Explain Prompt

> **Big idea:** A prompt is a task brief, not a magic phrase.

### 10-13 min | From "do something" to "here is what good looks like"

Imagine asking a teammate to "add images." Which questions would they ask back?

| A wish | A usable task brief |
| --- | --- |
| "Add images to the products." | "Inspect the CMS response. Plan one image per catalog card and detail page. Handle a missing image. Preserve pagination. Show the plan before editing." |
| Leaves decisions hidden. | Makes important decisions visible. |
| Invites a plausible result. | Defines a result we can check. |

**The reusable pattern**

```text
GOAL          What outcome do I need?
CONTEXT       What information should inform the work?
BOUNDARIES    What must stay unchanged?
CHECKS        How will we know it works?
STOP POINT    What needs my approval before continuing?
```

Short, clear prompts can be excellent. Add the information the task needs, not
extra words or an elaborate persona.

**Paste into Copilot Chat Agent - 01: Compare the briefs**

```text
We are learning how to give an AI coding agent a useful task brief.
Compare these two requests:

A: "Add images to the products."
B: "Inspect the CMS response. Plan one image per catalog card and detail page.
Handle a missing image. Preserve pagination. Show the plan before editing."

In no more than 120 words:
- Identify decisions A leaves to the agent.
- Explain what B makes clearer.
- Name one requirement we still need to clarify.

Discuss only. Do not use tools, edit files, or implement either request.
```

**Look for:** Does it notice that "missing image" still needs an agreed behavior?
We are checking its answer, not treating it as the answer key.

### 13-17 min | Context: what is on the workbench?

> **A better model cannot inspect a file it has not received or retrieved.**

![A prompt starts the work; context, model, permissions, and tools form a loop, with human verification at the end.](images/day-1-agent-loop.svg)

[Open the visual](images/day-1-agent-loop.svg) |
[Editable Excalidraw source](images/day-1-agent-loop.excalidraw)

Point to **task brief** and **relevant context** first. We will follow the rest of
the loop in the next few minutes.

| Context source | What it contributes | What not to assume |
| --- | --- | --- |
| Our prompt and conversation | Goal, decisions, corrections. | A different session remembers them. |
| Attached files, selections, and issues | Specific evidence we want considered. | An issue URL was successfully fetched just because we pasted it. |
| Repository instructions | Local conventions and boundaries. | Every client discovers the same instructions in the same way. |
| Search, reads, and API responses | Evidence gathered during the task. | An indexed/open repository means every file is in every request. |

**Paste into Copilot Chat Agent - 02: Ground the conversation**

```text
Read-only context check for this workshop.
Locate the agentic-contoso-web checkout in the available workspace.
If you cannot access it, stop and say what context is missing.

Read its repository instructions and the product model in CatalogClient.cs.
Then report:
1. The website checkout path you actually inspected.
2. The repository instruction file paths you read.
3. Which product fields the current model represents.
4. Whether that model alone proves what the running CMS returns, and why.

Keep the response to four short numbered items with supporting file paths.
Do not edit files, run the applications, or contact external services.
```

**Look for:** Real file reads and paths, not a generic explanation of a typical
.NET app. A local DTO is evidence about the client, not proof of the live API.
If a file is excluded or inaccessible, accept that boundary; do not bypass it.

### 17-21 min | Tools: how an answer becomes an action

Return to the visual: **model -> permission boundary -> tool -> result -> model**.

The **model** reasons and proposes. The **agent application** coordinates context,
tools, and results. A **tool** can read, search, edit, run commands, or act on GitHub.
Changing models does not grant filesystem access or turn a failing test green.

**Open one tool call from prompt 02. Find these three things:**

| Before | During | After |
| --- | --- | --- |
| What did the agent intend to inspect? | Which tool and exact path did it use? | What did the output actually establish? |

Tool output is evidence, not automatically trusted instructions. Text inside an
issue, file, or fetched page does not authorize exposing secrets or bypassing checks.

**Ask the room:** "If it says it read a file, where would we look for evidence?"

### 21-25 min | Permissions: capability is not consent

```text
READ a file        != EDIT a file
EDIT locally       != RUN any command
COMMIT locally     != PUSH to GitHub
OPEN a draft PR    != MERGE or DEPLOY
```

**Paste into Copilot Chat Agent - 03: Make the boundary visible**

```text
Discuss only; do not run tools or take any of these actions.
Classify these workshop actions in a compact table:
- Read CatalogClient.cs.
- Edit the product detail page.
- Run the existing website smoke check.
- Push a feature branch.
- Merge a PR into main.

For each, state its side effect, what target/scope a developer should inspect,
and why permission for the previous action is not permission for this one.
Do not claim a particular approval dialog must appear: settings and policy vary.
```

On screen, inspect the session's actual model, execution location, available tools,
and permission mode. Look at an approval's **target, action, and duration/scope**.
Prefer a narrow approval to blanket access. Do not change global settings for a demo.

Some actions may already run without a dialog. **No prompt does not mean no risk.**
An approval is not a sandbox, and neither is proof the change is correct.
Repository instructions guide the agent; access controls enforce boundaries.

**Presenter example:** Connect the improved product-image request back to the
five-line pattern. Show where the goal, context, boundaries, checks, and stop point
appear. Keep restricted code, credentials, and customer data out of the conversation.

**Takeaway:** Give the agent a clear task and useful evidence, not unlimited authority.

---

## 25-40 min: Understand the App

> **Big idea:** Ask AI to build a map, then check the map against the territory.

### Follow one product, not every file

```mermaid
flowchart LR
    CMS["Product in CMS"] --> GATE{"Published?"}
    GATE -- "Yes" --> API["Public Delivery API"]
    GATE -- "No" --> BLOCK["Not returned as public content"]
    API --> CLIENT["Website: CatalogClient"]
    CLIENT --> PAGE["Razor catalog / detail page"]
    PAGE --> BROWSER["What the customer sees"]
```

This is the publication boundary we must verify, not proof it has been tested.
The website consumes content; it does not own the CMS database. Public website
requests must not need editorial credentials.

**Paste into Copilot Chat Agent - 04: Trace a real path**

```text
Help us understand the sample app without changing it.
Use the website checkout and, if accessible, the companion CMS checkout.

Trace how a published product reaches the catalog and detail pages.
Use a five-row table: stage, actual file or endpoint, responsibility, and evidence.
Identify where missing products and an unavailable CMS are handled.
Identify the existing local validation script and what it checks.

Cite inspected file paths. Separate code facts from assumptions about live data.
If a checkout is unavailable, state the gap rather than inventing its contents.
Do not edit, start/stop services, or make remote changes.
Keep the answer suitable for a three-minute walkthrough.
```

**Check the map together**

- Open the client and one rendering file it cites.
- Find one claim supported by code.
- Find one claim that would require a running app or API response.

**Presenter walkthrough:** Ask one focused repository question, then open the file
that supports the answer. Useful follow-up questions include:

- "Where does this page get its data?"
- "What happens when the backend returns 404?"
- "Which existing check would catch a draft product appearing publicly?"

**Look for:** Specific evidence and honest gaps. "This probably uses..." is a lead
to investigate, not an architecture fact.

**Takeaway:** Explanation is useful when it shortens the route to evidence.

---

## 40-55 min: Plan the Change

> **Big idea:** A good issue starts the conversation; acceptance criteria finish the brief.

Our first task:
[jpeterson0207/agentic-contoso-web#1 - product images](https://github.com/jpeterson0207/agentic-contoso-web/issues/1).
Participants use their own agreed fork and issue target for changes.

### Turn the request into a checkable outcome

```mermaid
flowchart LR
    WISH["Customers want images"] --> QUESTIONS["Where? Which image? Missing image?"]
    QUESTIONS --> AGREEMENT["Agree on acceptance checks"]
    AGREEMENT --> PLAN["Review a minimal plan"]
    PLAN --> STOP["Human approval before edits"]
```

**Proposed scope - agree before copying it into the implementation prompt**

| Decision | Our small Day 1 version |
| --- | --- |
| Where? | One image on catalog cards and product details. |
| Source? | Actual published CMS image data; inspect its shape first. |
| Missing image? | Agree a usable, accessible fallback; no arbitrary stock image. |
| Preserve? | Product fields, pagination, encoding, draft/missing 404s, unavailable-CMS handling. |
| Exclude? | Gallery, upload flow, CMS schema/content changes, new packages unless justified, infrastructure. |

**Paste into Copilot Chat Agent - 05: Plan, don't implement**

```text
Plan this issue in the website checkout:
https://github.com/jpeterson0207/agentic-contoso-web/issues/1

Read the issue and repository instructions. Our proposed scope is one CMS-provided
image per catalog card and product detail page, with appropriate alternative text
and usable behavior when no image exists.

Inspect the current client and rendering code. Inspect a published Delivery API
response from the already-running local sample CMS if reachable.
If it is not reachable, or does not expose suitable image data, report the gap;
do not start services, invent fields, or change CMS content to work around it.

Preserve existing product fields, pagination, HTML encoding, 404s, and CMS-failure
handling. No gallery, new infrastructure, or CMS schema/content changes.

Return:
1. Up to three questions we must answer before implementation.
2. The minimal proposed file changes.
3. Acceptance checks for normal, missing-image, and regression cases.

Do not edit files, commit, push, or create a PR. Stop for our answers and approval.
```

**Look for:** The real image field/URL shape, unresolved decisions, and a plan
small enough to explain. A seeding document is not proof the live CMS has images.
If a required field is absent, that is a prerequisite gap, not permission to fake it.

**Presenter walkthrough:** Challenge one assumption in the returned plan before
approving it. Explain what evidence or decision resolves that assumption.

**Checkpoint at minute 55:** We can say what we will change, what we will not change,
and what evidence would count as done.

**Takeaway:** Clarifying before coding is engineering, not a delay in engineering.

---

## 55-80 min: Implement and Verify

> **Big idea:** "The agent finished" and "the feature works" are different statements.

### 55-67 min | Make the smallest agreed change

Use a dedicated feature branch in the intended website fork. Do not let another
agent edit the same checkout concurrently.

**Paste into Copilot Chat Agent - 06: Confirm the starting point**

```text
Before implementation, perform a read-only Git preflight in the website checkout.
Show its actual origin, current branch, and working-tree status.
Identify unrelated changes we must preserve.
Confirm main as the proposed baseline and eventual PR base in the intended fork.
Propose a new feature-branch name for the product-images task.
Do not create/switch branches, edit files, commit, or contact a remote yet.
Stop so we can confirm the target.
```

Once the group has answered prompt 05's questions and confirmed the target:

**Paste into Copilot Chat Agent - 07: Implement the approved plan**

```text
We approve the plan above with the decisions we have explicitly agreed.
If an implementation question is still unanswered, ask before proceeding.

Create the proposed feature branch from the confirmed main baseline, provided
that doing so preserves existing work; stop if the branch already exists or conflicts.
Implement the agreed product-image change in the website only.
Keep the diff focused and preserve unrelated changes.

Use actual CMS data, not hardcoded product content or guessed field names.
Keep existing publication boundaries and error behavior.
Run the relevant existing build/checks and add focused checks for new behavior
where appropriate. Do not install tooling or start/stop services without approval.

Report changed files, checks actually run, failures, and anything unverified.
Do not commit, push, open a PR, merge, or deploy.
```

### 67-72 min | Read the diff, not just the summary

**The review lens**

| Look for | Ask |
| --- | --- |
| Scope | Why did this file change? |
| Data contract | Does the field match the actual API response? |
| Edge cases | What happens when the image is absent or its URL is relative? |
| Safety | Did encoding, 404s, or failure handling change? |
| Dependencies | Did a small feature unexpectedly add a package or service? |

**Paste into Copilot Chat Agent - 08: Explain the diff**

```text
Review the current website diff against our approved plan.
Do not edit anything.
For each changed file, give one sentence explaining why the change is necessary.
Flag any out-of-scope change, guessed API shape, hardcoded CMS host, missing-image
problem, or regression risk. Cite the relevant code.
Separate findings from checks that would require execution or a browser.
Keep the response short enough for a two-minute review.
```

This is a helpful second pass, **not an independent reviewer**. Open the diff
and check one of its claims ourselves.

### 72-80 min | Build an evidence ladder

```mermaid
flowchart LR
    COMPILE["Build passes"] --> BASELINE["Existing smoke checks pass"]
    BASELINE --> FEATURE["Image cases observed"]
    FEATURE --> REVIEW["Human reviews diff + evidence"]
```

These are different checks, not interchangeable badges:

| Evidence | What it proves | What it does not prove |
| --- | --- | --- |
| Build | The code compiles. | The right image appears. |
| Existing smoke script | Baseline catalog/details and draft/missing checks work against the running CMS. | New image behavior works. |
| Browser + focused feature checks | The exercised image cases behave as agreed. | Every possible input is correct. |

The current commands, from the website checkout with both applications running:

```powershell
dotnet build .\src\Contoso.Web --configuration Release
pwsh -File .\scripts\Test-Website.ps1
git --no-pager diff --check
```

Verify images on catalog and detail pages, actual media loading, alternative text,
missing-image behavior, and preserved pagination/product information. Exercise
CMS-failure behavior only in a controlled environment; do not stop a shared CMS
to demonstrate 503s. State when a case was reviewed but not executed.

**If something fails - paste only after adding the actual, sanitized evidence**

```text
Diagnose the failure we just observed using the error/output attached to this request.
Separate observation from hypothesis. Inspect the relevant code and API contract.
Explain the likely cause and propose one focused correction before editing.
Do not suppress the check, substitute hardcoded content, or weaken error handling.
If evidence is insufficient, tell us exactly what is missing.
```

**Presenter example:** Show one image acceptance check the build cannot replace,
then connect it to the observed browser or test result.

**Checkpoint at minute 80:** Stop feature work. If incomplete, report the blocker
and use clearly labeled prepared material to demonstrate the next steps. If already
complete, advance to the next workflow rather than waiting for its nominal slot.

**Takeaway:** Confidence comes from evidence, not the tone of the answer.

---

## 80-95 min: Create a Reviewable Pull Request

> **Big idea:** The PR is a handoff to another developer, not a receipt for AI output.

```text
LOCAL WORK                         REMOTE COLLABORATION
diff -> reviewed commit     |     feature-branch push -> draft PR -> review
                           ^
                    explicit approval

Feature branches start from main; PRs target main.
Merging and deployment are separate decisions, not authorized by these prompts.
```

### Prepare before publishing

**Paste into Copilot Chat Agent - 09: Draft the handoff**

```text
Prepare, but do not publish, a draft PR for the current website change.
Inspect the diff and Git status.
Report the actual origin, branch, proposed base repository/branch, and exact files
to include. Flag secrets, local databases, generated files, or unrelated changes.
The proposed PR base is main in the confirmed website fork.

Propose a commit message and a concise PR body containing:
- Correct issue reference and agreed scope.
- Main changes and notable decisions.
- Build, smoke-check, and feature-check results actually observed.
- Failures, unverified cases, and review questions.

Do not claim a check ran without output/evidence.
Do not stage, commit, push, create a PR, merge, or deploy.
Stop for approval of the target and file list.
```

Read the proposed description as if you did not watch the demo. Does it tell you
what changed, why, and how to verify it?

### Publish only after approving the displayed target

**Paste into Copilot Chat Agent - 10: Publish the agreed draft**

```text
We approve the exact file list, commit message, remote, feature branch,
and draft PR base proposed above. If any target is ambiguous, ask before acting.

Stage only those files, create the reviewed commit, push the confirmed feature
branch, and open the draft PR with the reviewed description.
Do not overwrite remote history or include unrelated changes.
Link the correct issue; use a closing keyword only if it resolves an issue in
the intended repository. Do not accidentally close the teaching repository's issue.

Return the actual PR URL and available CI status. Pending is not passing.
Stop on access/policy errors. Do not change credentials, bypass checks,
merge the PR, dispatch a workflow, or deploy.
```

If publication is unavailable, keep the local diff and proposed PR body as the
exercise outcome; do not represent it as a created PR.

**Check together**

- Correct fork, feature branch, base, and issue?
- Only the intended files?
- Observed check results, not promises?
- Actual CI status?
- Clear request for human review?

The sample's current PR workflow builds/publishes but does not execute the live
CMS smoke script. A push to main can deploy when hosting is configured, so leave
the PR unmerged unless a separate, authorized merge decision is made.
AI review does not replace required checks or authorized review.

**Presenter walkthrough:** Open the actual draft PR and connect its description
to the reviewed diff and check results. If publication is blocked, clearly label
the proposed PR body and local diff as an unpublished handoff.

**Takeaway:** We own the change even when AI wrote every line.

---

## 95-103 min: Switch to Copilot CLI

> **Big idea:** Same engineering discipline. Different starting context and interface.

Issue:
[jpeterson0207/agentic-contoso-web#2 - technical-details tabs](https://github.com/jpeterson0207/agentic-contoso-web/issues/2).
All CLI prompts are included here. Start early if the pace allows; an eight-minute
slot is not a promise of a completed feature. Adapt the issue reference to the
intended repository before making changes.

### Brief: what stays the same, what changes?

> "We are changing the interface, not abandoning the workflow. The terminal gives
> us an agent that can inspect, edit, test, and work with GitHub. It still needs
> the right directory, context, permissions, and evidence."

| Same | Different or re-verified |
| --- | --- |
| Goal, evidence, plan, small diff, checks, PR review. | Terminal working directory, branch, and actual tool configuration. |
| Copilot's shared runtime across supported surfaces. | Editor selections and chat decisions do not automatically follow. |
| Human responsibility for approvals and correctness. | Commands/results are the main interaction; inspect their actual effects. |

### Before leaving VS Code: create a deliberate handoff

**Paste into Copilot Chat Agent - 11: Package the context**

```text
Create a short handoff for a NEW Copilot CLI session investigating this issue:
https://github.com/jpeterson0207/agentic-contoso-web/issues/2

Include the website repository identity, instruction-file locations, relevant
product-model/detail-page files, and known local validation commands.
State that the CLI must verify its own checkout, branch, and actual API data.
Label anything about technical-details data that we have not verified.
The next issue starts from the confirmed main baseline on its own feature branch,
with a PR back to main. Do not assume the image PR was merged.
The first CLI step is read-only planning. Do not transfer approvals to the new session.

Return at most 180 words. Do not edit or make remote changes.
```

### Switch applications, not documents

In the intended website checkout or a deliberately prepared worktree:

```powershell
git status --short --branch
git remote get-url origin
copilot
```

`copilot` starts Copilot CLI; `gh` is GitHub CLI. These commands do not discard
existing work. Running the CLI in VS Code's integrated terminal does not
automatically transfer the editor conversation or extension tools.

Paste the handoff as background, then use C01-C06 **in Copilot CLI**, one prompt
at a time. Use the installed client's planning workflow for exploration and
inspect its effective permissions. Avoid blanket approval flags.

### C01 - Inspect the starting point

```text
Read-only preflight for the technical-details issue.
Treat the handoff as background to verify, not as inherited approval.
Show the actual origin, current branch/worktree, working-tree status, and repository
instruction file paths you inspect. Identify main's proposed baseline commit and
compare it with available remote metadata; do not fetch or update refs yet.

Read https://github.com/jpeterson0207/agentic-contoso-web/issues/2.
If retrieval is unavailable, state that and ask for the issue text.
Inspect the product model, detail page, CSS, and existing validation entry points.

Report the proposed baseline, likely affected files, prerequisites, and gaps.
The implementation must use its own feature branch from confirmed main,
with its PR back to main in the confirmed fork.
If the checkout is dirty, the baseline is stale/unclear, or the target is wrong,
stop for a decision. Do not create/switch branches, edit files, or change services.
```

**Look for:** Actual paths and tool results, not an assumption that the CLI knows
what happened in VS Code. Expand one call and inspect its target and output.

### C02 - Inspect the contract and plan the tabs

```text
Plan issue 2 without editing.
Inspect an actual published product response from the already-running local sample
CMS to establish the technical-details field and nested data shape.
If the CMS is unreachable or suitable data is absent, report the prerequisite gap.
Do not invent fields, use editorial credentials, or change CMS data/schema.

Propose separate description and technical-details tabs using the existing stack.
Preserve all existing product features in the confirmed baseline, HTML encoding,
catalog navigation, draft/missing 404s, and unavailable-CMS behavior.
No new frontend framework or package unless separately justified and approved.

Ask us to decide the default tab, absent-details behavior, and remaining display
ambiguities. Include keyboard/focus behavior and accessible tab/panel relationships.
Return minimal file changes and observable normal, missing-data, keyboard,
and regression acceptance checks. Stop for answers and plan approval.
```

**Decision point:** Agree on observable keyboard/focus behavior, not just two
buttons that look like tabs.

---

### Full CLI implementation: continue if time permits

> **Clean break:** If not implementing this issue live, continue to
> [Switch to the GitHub Copilot App](#103-111-min-switch-to-the-github-copilot-app).
> C03-C06 remain here for independent practice. Do not skip their approval or
> verification steps to fit the clock.

#### C03 - Create the feature branch and implement

```text
We approve the technical-tabs plan and the explicit decisions above.
If a material decision is unanswered or the baseline changed, stop.

In the confirmed clean website checkout, create feature/technical-details-tabs
from the confirmed main baseline. If the branch exists, main is stale/unclear,
or existing work would be affected, stop. Do not reset, rebase, discard work,
or reuse the earlier image feature branch.

Implement only the agreed website changes using the observed CMS contract.
Preserve the product features and publication/error behavior present in main.
Add focused coverage using existing repository patterns where appropriate.
Do not install tooling or start/stop services without separate approval.

Report changed files and uncertainties.
Do not commit, push, create a PR, merge, or deploy.
```

#### C04 - Validate and explain the actual diff

```text
Validate the technical-tabs feature against our agreed acceptance criteria.
Run the existing Release build and relevant checks in the website checkout,
including the live website smoke script if both sample apps are running.
Use actual repository commands; do not invent a test project or assume dotnet test
is the runner.

Inspect the diff for scope, correct API mapping, HTML encoding, and preservation
of existing fields/features, pagination/navigation, 404s, and CMS-failure handling.
Verify tab switching, keyboard/focus behavior, accessible relationships, and the
agreed absent-details case with browser tools if available.
If browser access or a fixture is unavailable, request human verification and
mark the case unverified rather than claiming success.
Confirm the running website serves the code being checked.

Report each check as passed, failed, blocked, or not run, with actual evidence.
Do not modify code, suppress checks, commit, push, or change services.
Propose needed corrections separately and stop for approval.
```

**Human check:** Switch tabs with pointer and keyboard; inspect both panels and a
product without technical details where available. Compilation alone does not
verify accessibility or live data.

#### C05 - Prepare the PR without publishing

```text
Prepare the technical-tabs handoff without changing Git or GitHub.
Confirm origin, feature branch, intended file list, and diff against main.
The PR base must be main in the confirmed website fork.

Propose a commit message and draft PR title/body containing the correct issue
reference, agreed scope, actual check results, limitations, and review questions.
Use a closing keyword only if the change fully resolves the issue in that repository.
Do not close or claim ownership of an issue in a different teaching fork.
Exclude unrelated files, secrets, generated output, and local data.
Identify outstanding failures and unverified acceptance checks.

Stop for approval of the exact file list, message, remote, branch, and PR base.
Do not stage, commit, push, open a PR, or merge.
```

#### C06 - Publish only the reviewed draft

```text
We approve the exact file list, commit message, remote, feature branch, and draft
PR details just reviewed for the technical-tabs change.
Re-verify these targets and stop if any is ambiguous or has changed.

Stage only the approved files, create the reviewed commit, push that feature
branch to the confirmed origin, and open the draft PR with explicit base main.
Use the reviewed issue reference. Do not force push or include unrelated changes.

Return the actual PR URL, base/head branches, head commit, and available CI status.
Pending is not passing. Stop on errors without changing credentials or policy.
Do not mark ready, approve, merge, dispatch a workflow, or deploy.
```

**Takeaway:** A good handoff transfers intent and evidence without pretending
shared memory. The CLI can complete the workflow, not just suggest commands.

---

## 103-111 min: Switch to the GitHub Copilot App

> **Big idea:** Before directing an agent, know where its work will happen.

Issue:
[jpeterson0207/agentic-contoso-web#3 - landing page, navigation, and search](https://github.com/jpeterson0207/agentic-contoso-web/issues/3).

The GitHub Copilot **desktop app** is a dedicated agent interface built on Copilot
CLI. It is not the generic Microsoft Copilot app or simply another name for
the GitHub-hosted coding agent.
All desktop prompts are included below. Start early if the pace allows; use the
clean break before implementation if there is not enough time.

### Brief: what stays the same, what changes?

> "This is a dedicated place to direct agent sessions and review their work.
> Notice the workspace and execution location, not just the model. We still inspect
> tools, verify behavior, and own the PR."

| Same | Different or re-verified |
| --- | --- |
| Context, tools, narrow approvals, actual checks, human review. | Dedicated session/workspace and work-review controls. |
| Copilot capabilities; not automatically a third harness. | The app is built on CLI, but available UI/integrations can differ. |
| A correct feature branch and PR base. | The app may create a worktree/branch; confirm main as its base before starting. |

### Optional discussion before switching

**Paste into Copilot Chat Agent - 12: Spot the hidden requirement**

```text
Discuss this requirement without implementing or using tools:
"Add a company landing page, navigation to the product catalog, and product search."

Our catalog is paginated at 12 products per page.
Give three questions a developer should resolve before coding.
Include the difference between filtering the visible page and searching the
whole catalog. Keep the answer under 120 words.
Do not remove search from the scope just to simplify the task.
```

### Switch applications, not documents

In the installed app, inspect the equivalents of:

1. **Repository/folder:** the intended website fork.
2. **Environment:** **This computer** for the local sample.
3. **Workspace:** a dedicated feature worktree based on confirmed `main`, or a
   separately prepared clean feature worktree.
4. **Mode:** Plan for investigation; a collaborative implementation mode after approval.
5. **Model/effort and tool permissions:** approved settings with narrow approvals.

Creating the session worktree/branch can itself change local Git state before a
prompt runs. Choose its base knowingly and record its branch rather than asking
for a second branch later. Session mode and tool permissions are separate controls.
Labels vary by version; do not enable broad autonomy merely to accelerate the demo.

| Local session | Cloud session |
| --- | --- |
| Commands run in the configured local environment. | Commands run in a separate remote environment. |
| Can use the local sample CMS if reachable from that environment. | Its `localhost` is not our presentation machine. |
| Our choice for Day 1. | Not needed for this exercise. |

A separate worktree isolates working files, not a shared CMS database, ports,
credentials, or external services. Local execution is not offline model processing;
organization data-handling rules still apply.

Use D01-D06 **in the desktop app**, one prompt at a time.

### D01 - Verify the workspace

```text
Read-only preflight for the landing-page/search issue.
Verify the selected website checkout's origin, branch/worktree, working-tree
status, and repository instruction file paths you inspect.
Report the execution location you can establish and UI-only facts the human
must verify. Do not infer this from the prompt.

Identify the confirmed main baseline and compare it with the session's starting
commit. This issue needs a separate clean feature workspace based on main.
Do not assume earlier unmerged image or technical-tabs changes are present.
Stop if the baseline is stale/unclear, the workspace is dirty, or commits are unexpected.

Read the issue:
https://github.com/jpeterson0207/agentic-contoso-web/issues/3
If retrieval is unavailable, ask for its text.
Inspect routes, layout/navigation, catalog client, and existing check scripts.
Do not create/switch branches, edit files, update refs, or change services.
```

**Look for:** The real feature worktree and baseline. A visible branch name alone
does not prove which code the session or running website uses.

### D02 - Resolve scope and plan

```text
Plan issue 3 without editing or introducing infrastructure.
We need a company overview landing page, navigation to the catalog, and product
search. Preserve all existing features in the confirmed main baseline.

Inspect the routes, published catalog/API contract, pagination, and actual sample
data from the already-running local CMS. Report missing prerequisites rather than
inventing data, endpoints, or business facts.
Ask us to agree:
- Landing/catalog routes and the search form/results location.
- Search fields, matching behavior, and whether it covers all published products.
- Blank queries, no results, paging with a query, and return navigation.
- Appropriate company-overview copy.

Do not silently remove search or narrow it to the first 12 products.
If the existing API lacks direct catalog-wide search, explain a bounded approach
for this sample and its limits before implementation.
No new search service, CMS writes, credentials, or new framework.

The existing smoke script expects catalog cards at the home route.
Identify legitimate assertion/route updates if the catalog moves, preserving
original coverage rather than deleting failing checks.
Return a minimal plan and observable feature/regression checks.
Stop for decisions and approval; do not implement.
```

**Decision point:** Filtering the visible page and searching the whole catalog
are different behaviors. Agree which one fulfills the issue.

---

### Full desktop implementation: continue if time permits

> **Clean break:** If not implementing this issue live, continue to
> [Review and Prepare for the Self-Paced Replay](#111-120-min-review-and-prepare-for-the-self-paced-replay).
> D03-D06 remain here for independent practice. Begin the closing section by
> minute 111 even if this workflow is unfinished.

#### D03 - Implement in the confirmed feature workspace

```text
We approve the landing/navigation/search plan and explicit decisions above.
If a material requirement remains unresolved, ask before editing.

Use the dedicated feature branch/worktree verified in D01, based on confirmed main.
Recheck that this is a feature branch, not main, and the baseline has not changed.
Do not create a second branch if the app already made one.
If a suitable feature workspace does not exist, stop and request its setup.

Implement only the agreed website changes using the existing stack.
Keep search coverage and matching semantics exactly as agreed.
Preserve existing features, encoding, publication boundaries, draft/missing 404s,
and unavailable-CMS behavior. Do not turn API errors into empty results.
Update directly affected smoke checks for agreed route changes without reducing
coverage. Add focused checks using existing patterns where appropriate.

Do not write CMS content/schema, add infrastructure, install tooling, or start/stop
services without separate approval. Do not commit, push, open a PR, merge, or deploy.
Report changed files and outstanding questions.
```

#### D04 - Validate the whole journey

```text
Validate the actual landing/navigation/search implementation and inspect its diff.
Run the existing Release build and relevant checks, including the updated live
website smoke check if both apps are running.

Use browser tools if available to verify:
- Landing page to catalog, search results, details, and return navigation.
- A known matching query, no-results query, and agreed blank-query behavior.
- Query-preserving pagination and keyboard form/navigation.
- If catalog-wide search was agreed, a known matching product outside the first
  catalog page where the fixture contains more than one page.
- Existing product fields/features and draft/missing-item checks still work.
- Relevant unavailable-CMS handling, without disrupting shared services.

Use actual data and expected results, not just a successful HTTP status.
Do not seed or modify CMS data to manufacture a case.
If fixtures or browser tools are unavailable, request human checks and identify
what remains unverified. Confirm the running site serves THIS worktree.

Report passed, failed, blocked, and not-run cases with evidence.
Do not edit code, suppress checks, commit, push, or change services.
Propose needed corrections separately for approval.
```

A worktree does not isolate processes, ports, or a shared CMS. If the website runs
from another checkout, arrange an explicitly approved local process handoff or a
separate verified port before claiming integrated success.

#### D05 - Prepare the PR without publishing

```text
Prepare the landing/navigation/search handoff without changing Git or GitHub.
Confirm origin, feature branch, exact file list, and diff against main.
The PR base must be main in the confirmed website fork.

Propose a commit message and draft PR title/body with the correct issue reference,
agreed search/route decisions, changes, actual check results, limitations, and
review questions. Explain how smoke-check updates preserve coverage.
Use a closing keyword only if it fully resolves an issue in that repository,
not an issue in a different teaching fork. Exclude unrelated work and local data.

Stop for approval of the exact file list, message, remote, branch, and PR base.
Do not stage, commit, push, create a PR, or merge.
```

#### D06 - Publish only the reviewed draft

```text
We approve the exact files, commit message, origin, feature branch, and draft PR
details just reviewed for the landing/navigation/search change.
Re-verify the targets and stop if anything is ambiguous or changed.

Stage only those files, create the reviewed commit, push that feature branch,
and open the draft PR with explicit base main in the confirmed fork.
Use the reviewed issue reference. Do not force push or include unrelated changes.

Return the actual PR URL, base/head branches, head commit, and available CI status.
Do not invent passing checks or conceal unverified behavior.
Stop on access/policy errors. Do not mark ready, approve, merge, dispatch, or deploy.
```

Show where the app exposes the actual changes, tool results, PR, and CI status.
If a feature or integration is unavailable, explain the gap rather than
reconfiguring policy or installing tooling live.

**Takeaway:** Interface, context, execution location, and permissions are separate choices.

---

## 111-120 min: Review and Prepare for the Self-Paced Replay

> **The habit we want:** Brief -> evidence -> plan -> small change -> checks -> review.

### One workflow, three surfaces

| Question | VS Code Agent | Copilot CLI | Copilot desktop app |
| --- | --- | --- | --- |
| Where do I start? | Workspace and editor/chat context. | Terminal directory and session context. | Selected repository/project and session context. |
| What do I inspect? | Attached files, tool calls, diff, output. | Supplied files/handoff, commands, diff, output. | Attached context, session/worktree, tools, artifacts/diff. |
| What stays my responsibility? | Scope, permissions, verification, PR. | Scope, permissions, verification, PR. | Scope, permissions, verification, PR. |

Exact features, context discovery, sandbox support, billing, and approval UI vary
with version, plan, and organization policy. Do not assume a setting or approval
in one client transfers to another.

### Before I trust "done"

```text
[ ] Did it work in the right repository and branch?
[ ] Can I explain the diff?
[ ] Did we test the requested behavior, not just compile?
[ ] Did important existing behavior stay intact?
[ ] Are failures and unverified cases visible?
[ ] Is the PR ready for another human to review?
```

**Paste into Copilot Chat Agent - 13: Produce an honest handoff**

```text
Summarize this workshop session using only evidence available in this conversation.
Use four headings:
1. Decisions we made.
2. Actions and checks actually completed.
3. Failures, assumptions, and unverified outcomes.
4. Questions, observations, or ideas to investigate during the self-paced replay.

Distinguish plans and prepared examples from executed work.
Do not invent successful tests, a created PR, or tool outcomes from the separate
CLI/desktop sessions. Mark those unknown unless we supplied their evidence.
Do not use tools or change anything. Keep the summary under 250 words.
```

### After the session: replay the workflow in your own repository

Use the shared guide and prompts at your own pace before Day 2. The assignment is
to repeat the demonstrated workflow, not to complete extra features during the call.
There is no requirement to finish the full replay in a 30-60 minute timebox.

1. **Prepare your own target.** Follow the sample onboarding if using your own
   sample forks, or choose another small, team-approved task. Confirm origin,
   baseline branch/commit, and existing work. Do not copy deployment configuration
   or credentials from the demonstration.
2. **Start a fresh task conversation.** Work through prompts 01-05 for understanding
   and planning. Adapt repository names, paths, and the issue URL to your task.
   Forks do not automatically copy issues; use an appropriate issue in your own
   repository or clearly identify the teaching issue as a read-only reference.
3. **Implement only after review.** Use prompts 06-08 to confirm the target, create
   a dedicated feature branch, make the approved change, and inspect its diff.
   Answer actual clarification questions rather than assuming our demo decisions apply.
4. **Verify actual behavior.** Use the relevant build, regression, and feature
   checks for your repository. Keep failures and unverified cases visible.
5. **Prepare a normal review handoff.** Use prompt 09. Use prompt 10 only after
   explicitly approving the file list, commit, push, and draft PR target.
   Publishing does not authorize merging or deployment. If publishing is blocked,
   retain the diff and proposed PR body.
6. **Explore other surfaces if available and approved.** Use the CLI prompts
   C01-C06 and desktop prompts D01-D06 in this guide. Each has a planning stage
   followed by separately approved implementation and PR steps. Re-verify context
   and permissions in each session; no one must install extra products.
7. **Summarize honestly.** Use prompt 13, adapted to your replay. Include evidence
   from other sessions only when you actually supply it.

Do not force an outcome to match the demonstration or bypass a policy/access block.
An observed blocker is useful feedback, not a failed assignment.

### Bring this back to shape Day 2

Share a short, sanitized account of:

- The task and tool/surface you used.
- A useful prompt, clarification, or context source.
- What differed from the demonstration or required correction.
- Checks actually performed, plus failures or gaps.
- Questions, thoughts, and ideas you want to explore next.

Jay and Andrew will look for common themes and use them to refine Day 2: for
example, context gaps, instruction discovery, repeated commands, permission
confusion, or validation difficulties. The customization theme remains a starting
point, not a fixed agenda that ignores what the team uncovers.

Follow team policies; do not share restricted code, credentials, customer data, or
private configuration. Approximate effort is useful reflection, not proof that AI
improved productivity or a basis for ranking individuals.

### Keep exploring

- [VS Code: context](https://code.visualstudio.com/docs/chat/copilot-chat-context)
- [VS Code: tools and approvals](https://code.visualstudio.com/docs/agents/run/tools)
- [GitHub: Copilot CLI](https://docs.github.com/en/copilot/concepts/copilot-surfaces/copilot-cli)
- [GitHub: Copilot desktop app](https://docs.github.com/en/copilot/concepts/copilot-surfaces/github-copilot-app)
- [GitHub: local and cloud sandboxes](https://docs.github.com/copilot/concepts/security-governance-and-network-settings/about-cloud-and-local-sandboxes)

**Next week:** Build from the team's replay experience. The working theme is making
useful context repeatable with repository instructions, AGENTS.md, and skills.

<details>
<summary>Sample-app setup and evidence boundaries</summary>

Before attempting the independent replay, follow the
[CMS onboarding runbook](ONBOARDING.md) and
[website onboarding runbook](../../agentic-contoso-web/docs/ONBOARDING.md).
The local sample needs Git, .NET 10 SDK, both checkouts, and PowerShell 7 for the
smoke checks. Complete the private local login before sharing the screen.
Do not reinstall Umbraco, reset data, or configure cloud infrastructure in this session.

Images and technical details must be available as published content in the demo
CMS. Follow [catalog seeding](CATALOG-SEEDING.md) separately, with approval, if needed.
Public media bytes are not secured merely by attaching them to unpublished content.
Use only appropriate sample assets.

The diagrams explain the workflow; they are not execution evidence. Verify running
apps, published data, installed product behavior, access, and actual check results
in your own setup. Keep any prepared examples clearly labeled. If blocked, record
the evidence for follow-up rather than bypassing permissions, changing credentials,
or broadening access.

Product references were checked during initial drafting on December 9, 2026.
Relevant repository evidence:
[client](../../agentic-contoso-web/src/Contoso.Web/Services/CatalogClient.cs),
[smoke checks](../../agentic-contoso-web/scripts/Test-Website.ps1),
and [CI/deployment gates](../../agentic-contoso-web/.github/workflows/build-deploy.yml).
Sibling links assume these checkout names; use actual fork paths if different.

</details>
