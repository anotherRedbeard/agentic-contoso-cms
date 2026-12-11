# Models, Harnesses, and Interfaces

## Making sense of your AI development tools

**A discussion companion for Jay, Andrew, and the class.** Use it when the topic
comes up; it is not another required segment in the
[Day 1 agenda](DAY-1-FACILITATOR-GUIDE.md).

**Our starting point:** The team uses Copilot and a separate Claude product or
workflow. We have not established the exact Claude interface, mode, configuration,
or reasons for using it. Discover those rather than treating assumptions as facts.

> **The useful question is not "Which brand wins?"**
> It is "Which setup helps you complete this task, with evidence you can trust?"

---

## 1. The one-minute explanation

> "The model is the reasoning engine. The harness is the software that gives it
> context, coordinates tools and permissions, and keeps the work moving.
> The interface is where we interact with that system.
>
> Switching models does not necessarily change the harness. Switching from an
> editor to a terminal does not necessarily change it either.
>
> Before comparing two tools, let's identify the actual setup and task."

### A map of the moving parts

```mermaid
flowchart TB
    PERSON["You: goal, decisions, review"] <--> UI["Interface: editor, terminal, desktop"]
    UI <--> HARNESS["Harness: context, session state, tool coordination, approvals"]
    HARNESS <--> MODEL["Model: reasoning and proposed actions"]
    HARNESS <--> TOOLS["Tools: read, search, edit, test, GitHub"]
    TOOLS --> ENV["Execution environment: local, WSL, remote, cloud"]
    POLICY["Account access and organization policy"] -. "Constrain the setup" .-> HARNESS
```

This shows responsibilities, not exact process or network boundaries. The model,
harness, and tools need not run on the same machine.

| Layer | Plain-language question | Example |
| --- | --- | --- |
| **Interface / surface** | Where am I interacting with the agent? | VS Code Chat, a terminal, a desktop app. |
| **Model** | What reasons about the task? | A selected Claude-family model or another supported model. |
| **Harness** | What coordinates context, tools, state, and the agent loop? | Copilot harness or Claude Code's agent system. |
| **Execution environment** | Where do commands run and files change? | Local checkout, WSL, connected host, cloud workspace. |
| **Access and policy** | What account, permissions, and rules apply? | Organization-approved access, allowed tools, usage/billing settings. |

Two other terms you may hear:

- **Host:** The application/process that runs a harness and manages its sessions.
  The visible chat panel is not itself that runtime.
- **Agent role or mode:** A task behavior such as planning or implementation.
  A mode changes how a session operates; it does not necessarily replace its harness.

**Do not turn this into a vocabulary test.** The point is to ask more precise
questions when behavior differs.

---

## 2. What the harness actually does

![An agent loop: task and context inform a model, proposed tool actions pass a permission boundary, results return as evidence, and a human checks the outcome.](images/day-1-agent-loop.svg)

The harness coordinates a loop like this:

1. Prepare the request using the prompt, relevant instructions, context, and tools.
2. Ask the model for a response or proposed action.
3. Apply permission rules and route an allowed tool call to its environment.
4. Return the result to the model for the next step.
5. Track conversation/session state and present progress for us to inspect.

The model may request another tool, ask a question, propose a change, or finish.
The harness can also encounter errors or limits; it does not guarantee success.

### Why the same model can behave differently

Imagine the same model family working on the same product-images issue:

| Setup A | Setup B |
| --- | --- |
| Has only a pasted issue description. | Can inspect the repo, API response, and existing checks. |
| Cannot run a build. | Has an approved build tool in the correct checkout. |
| Has no project conventions in context. | Has relevant repository instructions. |
| Produces a plausible implementation sketch. | Can attempt an implementation and return validation evidence. |

The difference is not necessarily the model. Context, available tools, harness
behavior, permissions, environment, and human guidance all contribute.

**More access is not automatically better.** Give the setup the minimum capabilities
needed for the task, with appropriate controls and review.

---

## 3. Untangle the product names before comparing

### Copilot: one name, several surfaces and configurations

| What someone says | What to clarify |
| --- | --- |
| "I use Copilot Chat." | Which application and session type? In VS Code, which harness and model are selected? |
| "I use Copilot Agent." | Which interface, harness, tools, permission mode, and execution location? "Agent" alone is not a complete setup description. |
| "I use Copilot CLI." | A terminal interface to Copilot agent capabilities; verify its local/remote setup and configuration. |
| "I use the Copilot desktop app." | GitHub Copilot's dedicated app, documented as built on Copilot CLI; not the generic Microsoft Copilot app. |
| "I selected Claude in Copilot." | A Claude model in the Copilot harness is not Claude Code. Verify whether they selected a model or a separate harness. |

Current VS Code documentation describes a shared Copilot runtime across VS Code,
Copilot CLI, and the GitHub Copilot app. These are **not automatically three
different harnesses**. A shared runtime also does not mean every session has
identical context, integrations, permissions, or state.

VS Code supports multiple harnesses. The editor window alone does not establish
which one a session uses.

### Claude: Desktop and Code are not necessarily alternatives

> **Important:** Anthropic's current documentation describes Claude Code as the
> **Code tab inside the Claude Desktop app**, as well as a terminal-based workflow.

```text
Claude Desktop app
  |
  +-- Chat       Conversational workspace
  |
  +-- Cowork     Another agentic work surface
  |
  +-- Code       Claude Code in the desktop app

Terminal
  |
  +-- Claude Code CLI
```

Availability and labels depend on version, platform, plan, and policy. This is a
product map, not a claim that the team uses every surface shown.

| What someone says | What to clarify |
| --- | --- |
| "I use Claude Desktop." | Which tab or workflow: Chat, Cowork, Code, or something else in their installed version? |
| "I use Claude Code." | Terminal, desktop Code tab, IDE integration, or another supported surface? Where does it execute? |
| "Claude understands our repository." | Attached documents, project context, local file tools, a connected repo, or something else? |
| "Claude can make changes." | Which files/tools can it access, which permission mode is active, and how are changes reviewed? |

Do not assume Desktop Chat has no tools: attachments and configured integrations
can change what it can access. Conversely, do not assume opening a desktop app
gives it unrestricted access to the repository.

### Four statements worth remembering

```text
Claude model inside Copilot  !=  Claude Code

Claude Desktop              !=  necessarily chat-only

Different interface         !=  necessarily different harness

Same harness                !=  identical session configuration
```

Here, `!=` means "does not necessarily mean / is not equivalent to."

---

## 4. A neutral five-to-ten-minute discovery conversation

**Opening**

> "We know people use both Copilot and Claude tooling. We are not here to take
> away something useful. We'd like to understand the actual workflows so we can
> teach practices that help across both."

These are prompts to use with participants, not an intake form they must complete.
Ask for one concrete example rather than a feature inventory.

| Ask the participant | Listen for / follow up |
| --- | --- |
| "Show us which application and tab or command you start with." | Establish the product/surface before using the brand as shorthand. |
| "Walk us through one recent small task." | Starting information, actions, intervention, final artifact. |
| "Why did you choose that setup for this task?" | Convenience, available tools, useful results, speed, habit, or policy. Treat each as a hypothesis to understand. |
| "What context did you provide, and what did it retrieve itself?" | An actual file read or tool result versus an assumption of repository awareness. |
| "Where did commands run and files change?" | Local checkout, separate worktree, WSL, remote/cloud environment. |
| "What required your approval?" | Effective scope and persistence of permissions, not just remembered dialog labels. |
| "What did you have to correct?" | Missing context, misunderstood requirements, rework, review burden. |
| "How did you decide the result was ready?" | Diff review, focused tests, real behavior, PR review—not just an agent summary. |

Ask them to show only sanitized sample material and non-sensitive settings.
No tokens, account identifiers, private instructions, proprietary code, or customer logs
are needed for this discussion. Do not collect individual performance rankings.

### What we should be able to say afterward

```text
For this type of task, they use:
  Surface:
  Harness, if verified:
  Model, if visible:
  Execution environment:
  Relevant tools/context:
  Permission approach:

They choose it because:
Their main friction is:
They check the result by:
What remains unknown:
```

It is fine to leave a field **unknown**. An agent's confident self-description is
not proof of the runtime, billing account, or effective organization policy.
Check the application's UI/settings or official documentation when needed.

---

## 5. Compare a workflow, not two brand names

> "Better for which task, in which setup, measured how?"

If a comparison would help, use one small sample task and separate branches or
worktrees. Do not have two agents editing the same files at the same time.

### A bounded comparison

1. Start from the same committed sample revision and agreed acceptance criteria.
2. Provide equivalent relevant context and permitted capabilities.
3. Record the actual surface, harness where known, advertised model/version,
   execution environment, mode, instructions, and important integrations.
4. Give both attempts the same timebox and a consistent human-intervention policy.
5. Compare the resulting diff and checks, not just the prose.
6. Report limitations. One attempt is an illustration, not a benchmark.

Two useful questions require different comparisons:

- **Which configured workflow helps this team?** Compare their real approved setups.
  Attribute the outcome to the whole setup, not solely to the model or harness.
- **What difference might the harness make?** Keep the advertised model/version,
  task, context, and permissions as comparable as possible. Even then, hidden
  configuration and variability limit causal conclusions.

The same model name does not guarantee identical instructions, parameters, or
backend configuration. If access or models differ, say so explicitly.

| Observe | Setup A | Setup B |
| --- | --- | --- |
| Understood the requirement and asked useful questions | | |
| Retrieved relevant evidence and exposed context gaps | | |
| Made a small, explainable diff | | |
| Passed agreed behavior and regression checks | | |
| Needed human corrections or recovery | | |
| Made tool activity and permissions understandable | | |
| Produced a reviewable handoff | | |
| Effort, elapsed time, and visible usage/cost limitations | | |

Do not compare costs without checking actual plans and available usage records.
Do not equate fewer approvals with better safety, fewer tokens with better work,
or more generated code with more value.

---

## 6. Paste-ready prompts for discussion and investigation

### A. Explain the distinction without a sales pitch

```text
Explain interface, model, agent harness, execution environment, and permission
mode to a developer familiar with Git but new to AI agents.
Use one small bug-fix example and a compact table.
Explain why choosing a Claude model in Copilot is not the same as using Claude Code,
and why a desktop app can contain more than one work surface.
Do not rank vendors or assume our installed versions/configuration.
Discuss only; do not use tools or change anything.
Keep the answer under 250 words. Mark product-specific uncertainty explicitly.
```

### B. Inspect context without pretending the agent can identify everything

Use only in an approved sample repository. The operator verifies UI-only details.

```text
Perform a read-only context check in this sample repository.
Identify the checkout path, current branch, and repository instruction file paths
you actually inspect. Describe which relevant local read/search tools are available.
Do not display credentials, environment-variable values, or private configuration.

Separate:
1. Facts supported by inspected files/tool results.
2. Session/UI settings the human must verify, including selected harness/model,
   permission mode, execution location, and account/policy.
3. Anything you cannot establish.

Do not infer your product identity from the wording of this prompt.
Do not edit files, run builds, install tools, or contact external services.
```

### C. Give both setups a comparable planning task

```text
In this sample website, plan one CMS-provided image per catalog card and product
detail page. Inspect the repository instructions, current client, and rendering code.
Use the same supplied sanitized API-response sample for the image data contract.
If the sample is missing or insufficient, state the gap rather than guessing fields.

Propose minimal file changes, questions that need human decisions, and checks for
normal images, absent images, and preserved pagination/error behavior.
No gallery, hardcoded product content, CMS changes, new packages, or infrastructure.

Read-only planning: do not edit, execute builds, contact services, commit, or push.
Return a concise plan with evidence paths and clearly labeled assumptions.
```

Supply the API sample deliberately and use the same starting revision on both
sides. Compare the plan's quality; this prompt alone does not evaluate implementation.

### D. Transfer a task without assuming shared memory

```text
Prepare a handoff for a new agent session using only evidence from this conversation.
Include the goal, agreed decisions, repository/branch, relevant paths, observed
check results, unresolved questions, and the next permitted action.
Exclude secrets and private configuration.
Separate completed work from proposed work.
Tell the next session what it must re-verify rather than assuming shared context
or approvals. Keep the handoff under 200 words. Do not use tools or make changes.
```

---

## 7. Questions likely to come up

| Question | Useful answer |
| --- | --- |
| "Is Claude smarter than Copilot?" | That mixes a model family and a product family. Identify the selected model, harness, context, and task before comparing. |
| "If both use Claude, should the results match?" | No. Context, instructions, tools, model configuration, and variability can differ. |
| "Is the CLI a different harness from the editor?" | Not necessarily. Interfaces can share a runtime; inspect the actual session. |
| "Does a local agent keep all data on my laptop?" | No. Local tool execution does not establish where model processing occurs. Verify the approved data path and policy. |
| "Does a separate worktree make the agent safe?" | It separates working files, not command/network access or shared services. A worktree is not a security sandbox. |
| "Does plan mode mean nothing can happen?" | Verify its actual semantics. Exploration can still involve reads and commands; source-edit restrictions are not a universal no-side-effects guarantee. |
| "Can we share one instruction file across tools?" | Share durable conventions where supported, but verify discovery and format for each setup. Do not assume identical loading or precedence. |
| "Should we standardize on just one tool?" | First understand tasks, policy/support needs, useful outcomes, friction, and cost. Standardization is a team decision, not a conclusion from one demo. |

**Close with:** "What is one useful practice we can carry between both setups?"

Expected examples: bounded task briefs, deliberate context, explicit stop points,
focused changes, observable checks, and human-owned PR review.

---

## 8. Sources and limits

Official references checked **December 9, 2026**:

1. [VS Code: understand agent harnesses](https://code.visualstudio.com/docs/agents/concepts/agent-harnesses)
   - Definitions, shared Copilot runtime, models versus harnesses, hosts, and environments.
2. [VS Code: choose an agent harness](https://code.visualstudio.com/docs/agents/run/agent-harnesses)
   - Session selection and available integrations; availability is policy-dependent.
3. [Anthropic: how Claude Code works](https://code.claude.com/docs/en/how-claude-code-works)
   - Agent loop, tools, context, and Claude Code as the layer around the model.
4. [Anthropic: desktop application](https://code.claude.com/docs/en/desktop)
   - Claude Desktop's Code tab, other work surfaces, environment and permission controls.
5. [GitHub: Copilot app](https://docs.github.com/en/copilot/concepts/copilot-surfaces/github-copilot-app)
   - Desktop interface built on Copilot CLI and its session workflows.

These references describe current products, not the customer's installed setup.
We have not inspected customer accounts, tools, policies, usage records, or source code.
Feature availability and terminology can change; verify before a live comparison.
This companion does not modify the facilitator agenda or prescribe a migration.
