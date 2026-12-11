# The AI Control Panel: What Do All These Options Do?

**A field guide for learning and optional classroom discussion.**
Start with VS Code, then translate the concepts to Copilot CLI, Claude Code,
and the GitHub Copilot desktop app.

This is a map of common controls, not an inventory of Jay's installed configuration.
We have not inspected anyone's editor, extensions, accounts, or organization policies.
Labels and availability vary. **Match the purpose, not the exact icon.**

Related:
[Day 1 facilitator guide](DAY-1-FACILITATOR-GUIDE.md) |
[Models, harnesses, and interfaces](AI-TOOLS-DISCUSSION-COMPANION.md)

---

## 1. You do not need to understand thirty controls to start

> **Before a task, answer six questions. Learn the rest when it solves a real problem.**

| Question | What to identify |
| --- | --- |
| **Where am I working?** | Repository, branch/worktree, and execution location. |
| **What runs the agent?** | Selected harness/session target, not just the visible application. |
| **What kind of work am I requesting?** | A question, a plan, implementation, or a specialized role. |
| **What reasons about it?** | Selected model or automatic selection, with ordinary defaults initially. |
| **What can it see and do?** | Relevant context, instructions, tools, and integrations. |
| **What can happen without asking me?** | Effective permission mode, saved approvals, and applicable restrictions. |

For Day 1, use the verified, organization-approved local setup, a fresh task
conversation, relevant files, and a review-oriented permission mode. Start with
default reasoning/context options unless the task shows a need to change them.
Do not install extra tooling merely to match the presenter's menu.

### A picture of the controls

```mermaid
flowchart TB
    TASK["Your task"] --> SESSION["WHERE + HOW: repository, environment, harness, role"]
    SESSION --> LOOP["Agent work loop"]
    MODEL["REASONING: model, effort, context capacity"] --> LOOP
    CONTEXT["INFORMATION: attachments, instructions, skills, retrieved evidence"] --> LOOP
    TOOLS["CAPABILITY: tools, extensions, MCP, connectors"] <--> LOOP
    CONTROL["BOUNDARIES: approvals, sandbox, organization policy"] -. "Constrain actions" .-> LOOP
    LOOP --> CHECK["YOUR CHECK: diff, actual behavior, validation, PR review"]
```

These are responsibilities, not exact process/network boundaries. The selected
model can run somewhere different from the tools that edit your files.

---

## 2. Why everyone's screen can look different

Two developers can open the same repository and still have different experiences.

| Difference | What it can change |
| --- | --- |
| VS Code version, release channel, and feature rollout | Layout, labels, experimental controls, supported integrations. |
| Window width and chat placement | Whether a control is visible, collapsed, or inside a menu. |
| Selected harness and session type | Available tools, agents, customizations, approvals, and models. |
| Account, plan, and organization policy | Access to models/features and permitted behavior. |
| Selected model | Reasoning options, context sizes, supported input types. |
| Extensions and model-provider integrations | Extra tools, models, commands, views, and authentication requirements. |
| User profile and personal customizations | Editor preferences, installed extensions, instructions, skills, and defaults. |
| Workspace/repository configuration | Project instructions, shared customizations, and project settings. |
| Local, WSL, remote, container, or cloud environment | Files, runtimes, tools, network access, and where settings/integrations are available. |
| Existing session state | Conversation context, selected options, and saved session approvals. |

**A missing button is not proof of a broken installation.** First identify which
layer differs. Do not bypass organization controls or install unapproved extensions
to make a screenshot match.

---

## 3. The controls, grouped by what they change

### A. Session and workspace: where the work happens

| Control or concept | What it means | Easy mistake |
| --- | --- | --- |
| **Repository / folder** | The project the session operates on. Context attachments may reference other projects without changing the execution workspace. | Assuming an attached CMS repo is now the primary editing target. |
| **Branch / worktree** | Which version and working directory receive edits. | Browsing an app running from one checkout while reviewing another. |
| **Execution target / environment** | Local, WSL, connected host, container, or managed cloud environment where workspace tools run. | Assuming its `localhost` is always your laptop. |
| **Harness / Session Target** | The runtime coordinating context, state, tools, and approvals. Some target menus also offer execution choices. | Assuming every session in VS Code uses the same harness. |
| **New / resume session** | Start a task conversation or continue existing state. | Expecting a new conversation to inherit decisions from another. |

A new conversation is not a clean Git checkout. A separate worktree is not a security
sandbox. Resuming a session does not prove the repository has stayed unchanged.

### B. Model and reasoning: what thinks about the task

| Control or concept | What it means | Practical starting point |
| --- | --- | --- |
| **Model picker** | Select a supported model. Availability depends on harness and access/policy. | Use an approved available model; evaluate the work, not the name. |
| **Auto / routing / orchestration** | The system chooses a model or coordinates model work according to the selected feature. These are not all identical. | Use an approved default; record the choice if comparing results. |
| **Thinking / reasoning effort** | Adjust supported reasoning behavior, potentially affecting latency and usage. | Keep the default until complexity justifies changing it. |
| **Context size / extended context** | Capacity the selected configuration can consider at once. | More capacity is not automatically more useful information. |
| **Usage / credits / limits** | Account- and product-specific consumption information. | Check actual billing/usage details, not assumptions from another product. |

#### Context size, attached context, and context usage are different

```text
CAPACITY     How much can this configuration consider at once?

CONTENTS     Which instructions, conversation, files, and tool results
             were actually supplied or retrieved?

USAGE        How much of the available context budget is currently occupied?
```

A large context window does not automatically read a whole repository. It does
not override content exclusions or file permissions. A smaller, focused evidence
set can be more useful than a large collection of irrelevant material.

Instructions, conversation history, and tool outputs can consume context too.
As a session grows, a client may summarize/compact earlier material. That is not
perfect recall. Check important decisions and prepare a deliberate handoff when
starting a new task/session.

Larger context and higher effort can affect latency and cost depending on the
product/model. Do not quote a universal price or assume the largest option is best.

### C. Context and guidance: what informs the work

| Control or concept | What it contributes | What it does not guarantee |
| --- | --- | --- |
| **Add Context / file attachment / selection** | Specific material to consider. | A whole folder is fully read or every attachment is relevant. |
| **Issue / PR attachment** | Requirements or review context. | Successful retrieval, authorization to edit, or complete acceptance criteria. |
| **Repository instructions** | Persistent project conventions and commands, where discovered and applicable. | Identical file discovery/precedence across clients or enforcement like access controls. |
| **Personal instructions / memory** | Preferences or retained context, where supported and enabled. | Your colleague or another session has the same knowledge. |
| **Skills** | Reusable procedures and supporting resources, loaded when relevant or explicitly invoked where supported. | New permissions, installed dependencies, or execution on every request. |
| **Slash commands / reusable prompts** | A way to invoke a feature, procedure, or prompt; meaning depends on client/harness. | The same command name exists or behaves identically everywhere. |

**Listed is not the same as loaded.** A customization can be installed but disabled,
available but irrelevant, or loaded without being followed correctly. Inspect
available session indicators and validate behavior on a representative task.

### D. Agents and delegation: how the task is approached

| Control or concept | What it changes | What to inspect |
| --- | --- | --- |
| **Ask / Plan / Agent or equivalent role** | Guidance and capabilities for explanation, planning, or implementation. Exact semantics vary. | Does this role have editing or command tools? What actions can exploration involve? |
| **Custom agent** | A focused role with task-specific instructions and often a tool selection. | Its source, purpose, tools, and compatibility with the current harness. |
| **Subagent / delegation** | Another agent works on a bounded part of the task with its supported context/tools. | What it receives, where it works, and how its result is checked. |
| **Autonomous / continue-working mode** | How persistently the agent proceeds without additional steering, where supported. | Do not confuse persistence with the separate permission controls. |

**An agent is not necessarily a model.** A custom "reviewer" can use the same model
as an implementer, with different guidance/tools. A second agent's opinion is not
automatically independent acceptance or authorized human approval.

### E. Tools and integrations: what actions are possible

| Control or concept | What it provides | Important boundary |
| --- | --- | --- |
| **Tools picker / Tools tab** | Capabilities offered to the agent: reads, search, editing, commands, tests, and more. | Offering a tool is not approving its use. |
| **VS Code extension** | Editor features and sometimes agent tools or model access. | Installing one does not make all its capabilities usable by every external CLI. |
| **MCP server** | A standardized connection exposing capabilities/resources to compatible clients. | Configuration, authentication, and trust still matter in each setup. |
| **Connector** | A supported service integration, where offered. | Signing in may grant access to data/actions; review scope. |
| **Plugin** | A package that can bundle skills, agents, hooks, integrations, or other customizations. | Review source and contents rather than treating a package as harmless text. |
| **Hook** | Configured code that runs at lifecycle events. | It can execute or mutate state; a read-only conversational request is not a technical no-side-effects guarantee. |

#### The four states of a tool

```text
AVAILABLE    The session can offer it to the agent.
REFERENCED   We requested or pointed to it.
APPROVED     This call is allowed under effective rules.
EXECUTED     There is an actual result to inspect.
```

These are distinctions, not four mandatory UI steps. Some calls are automatically
allowed under effective rules, and a referenced tool can still be unavailable.

Tools can be built in, extension-provided, or externally connected. Some editor
tools require the contributing window/extension to remain connected.

**Scope warning:** Current VS Code documentation says Copilot tool selections can
persist across windows/profiles for the harness and host, not just one prompt.
Do not casually toggle tools during class assuming the change is temporary.

### F. Permissions and review: what happens without another question

| Control or concept | What it controls | What it does not prove |
| --- | --- | --- |
| **Permission mode / level** | Which actions need confirmation under the effective runtime rules. | Manual means every action prompts, or automatic means safe. |
| **One-time / session / persistent approval** | How broadly and how long matching actions are approved. | Approval to read implies approval to edit, push, or merge. |
| **Sandbox / network restrictions** | Technical limits on supported tool execution. | The agent's output is correct or model processing is local. |
| **Workspace trust** | Whether workspace-dependent editor features may run. | Every agent command or extension is authorized or sandboxed. |
| **Stop / cancel / interrupt** | Halt or redirect ongoing work, as supported. | A completed external side effect is undone. |
| **Diff / keep / undo / review** | Inspect or manage local edits through supported workflows. | An external PR, pushed commit, deployment, or CMS write has been reversed. |

Always inspect **the actual target, command/action, and approval scope**.
Organization restrictions still apply. A permission prompt is not a security
sandbox, and a prompt saying "do not edit" is guidance rather than access enforcement.

---

## 4. Skill, tool, agent, or instruction? One example makes it clearer

Suppose the task is "add a product image and prepare a PR."

| Building block | Example contribution |
| --- | --- |
| **Instruction** | "Preserve draft/missing 404s; use the existing website smoke check." |
| **Skill** | A reusable procedure for preparing a well-evidenced PR. |
| **Custom agent** | A reviewer role focused on serious regressions. |
| **Tool** | Read the client, edit a Razor page, run the smoke script, or create a PR. |
| **MCP / connector** | Supply compatible GitHub issue/PR capabilities when configured. |
| **Permission** | Allow a particular command or approved feature-branch push. |
| **Hook** | Run a configured check at a supported workflow event. |

The instruction describes a rule. The skill describes a method. The agent provides
a role. The tool performs an action. None is a substitute for checking the result.
Not every task needs all of them.

---

## 5. What changes when we switch products?

| Concept | Copilot in VS Code | Copilot CLI | Claude Code | GitHub Copilot desktop app |
| --- | --- | --- | --- | --- |
| **Primary interaction** | Editor/chat beside code and extensions. | Terminal session, or supported programmatic use. | Terminal, desktop Code tab, or supported IDE integration. | Dedicated agent/session interface. |
| **Harness** | Inspect the selected session target; VS Code supports multiple harnesses. | Copilot runtime. | Claude Code's agent system. | Built on Copilot CLI. |
| **Model / effort / context** | Model picker and supported parameter controls. | Supported session/configuration controls. | Supported model/reasoning/context options for its version and surface. | Supported model/session controls. |
| **Initial context** | Workspace plus attached editor/session context and discovered guidance. | Starting directory/session plus supplied and retrieved context. | Selected project/session plus supplied and retrieved context. | Selected project/repository/session plus attachments and retrieved context. |
| **Tools** | Built-in and compatible extension/integration tools. | Built-in and configured compatible integrations. | Built-in and configured compatible integrations. | Built-in and configured compatible integrations. |
| **Skills / agents / hooks** | Depend on selected harness, format, source, and environment. | Supported Copilot customizations. | Supported Claude Code customizations/configuration. | Supported Copilot app customizations. |
| **Permissions** | The selected harness's rules and effective policy. | Copilot rules and effective configuration/policy. | Claude Code modes/rules and applicable policy. | Copilot app/session controls and effective policy. |
| **Execution** | Depends on the selected session/environment. | Local or supported cloud/remote workflow. | Depends on surface/session: local or supported remote/cloud workflow. | Local or supported cloud session. |

This is a concept map, not a feature-parity promise. Confirm exact controls in the
installed version. The Copilot harness has a shared runtime across supported
Copilot surfaces; that does not make their interfaces or all integrations identical.

### What does not automatically follow you

- The active editor selection, attachments, or conversation decisions.
- Every installed extension or editor-provided tool.
- The same customizations, with the same discovery and precedence.
- Every permission decision, account, model choice, or usage limit.
- The same environment, working directory, ports, or running applications.

Some supported sessions, settings, and managed controls can be shared across
surfaces. Verify that deliberately; do not assume either total sharing or total
separation.

**Starting a CLI in VS Code's integrated terminal does not turn it into the editor
agent.** It is still a separate program/session unless an explicit integration
provides additional connection.

**Claude Desktop detail:** Its Code tab is Claude Code. Chat and Cowork are other
surfaces; "I use Desktop" alone does not identify which workflow is active.

---

## 6. Where did this setting come from, and who will it affect?

Do not use one universal precedence ladder for every tool. Check the effective
value, its source, and the product's rules.

| Possible source | Scope question to ask before changing it |
| --- | --- |
| Current request | Does it guide this task only, and is it overridden by other instructions? |
| Session state | Will it remain when I resume? Does it seed defaults for new sessions too? |
| Workspace / repository | Is this personal to the workspace or a tracked team-wide change? |
| User / profile / host configuration | Does this affect other projects, windows, profiles, or remote sessions? |
| Extension / plugin / integration | Is the control contributed by something separately installed and enabled? |
| Organization / device / service policy | Is this a managed default, an enforced restriction, or an account-level capability? |

A **managed default** and an **enforced restriction** are not the same. A selectable
default may be changeable; an enforced limit is not something to work around.

Examples from current official documentation:

- VS Code model effort/context choices can be remembered per session, and the
  last configuration for a model can influence new conversations.
- Copilot session approvals and persistent approvals have different lifetimes.
- Claude Code distinguishes user, shared-project, project-local, and managed settings.
  Its local terminal, IDE-extension, and desktop surfaces can read shared settings
  files; cloud sessions do not automatically have all local settings.
- Copilot enterprise-managed settings can apply across supported Copilot clients.
  Runtime enforcement and editor/service policies are distinct layers; those
  Copilot runtime controls are not automatically Claude Code's controls.

Do not copy entire settings/configuration files into chat. They can contain keys,
private endpoints, account details, paths, or organization-sensitive information.

---

## 7. A five-minute class orientation, not a configuration workshop

**Say:** "Your screen does not need to match mine. Let's identify the same concepts."

1. **Minute 1:** Show the repository/session target and where tools execute.
2. **Minute 2:** Show the role, selected model, and supported effort/context controls.
   Leave the defaults alone.
3. **Minute 3:** Show an explicit file attachment and one actual file-read result.
4. **Minute 4:** Inspect tools/customizations without installing or toggling anything.
5. **Minute 5:** Show effective permissions, explain one-time versus saved approvals,
   and locate the diff/review output.

Stop there. Skills authoring, plugins, hooks, custom agents, and model tuning can
wait until a task demonstrates a need.

### A read-only orientation prompt

Use the approved sample checkout. Check existing hooks/integrations before assuming
any conversational request is technically side-effect-free.

```text
Help us orient ourselves in this sample coding session.
Use only necessary local read/search tools; do not edit files, run builds,
install anything, contact services, or change configuration.

Report briefly:
1. The repository/working directory and branch you can verify.
2. Repository instruction file paths actually inspected.
3. Relevant read/search/edit/test tools available to this session,
   distinguishing availability from actions you have actually executed.
4. UI-only details the human should verify: harness, model, effort/context
   configuration, permission mode, and execution location.
5. Important unknowns or missing context.

Do not infer runtime identity from this prompt, display private configuration,
or claim that you can inspect every editor/account/policy setting.
```

Pair that answer with the real UI. An agent's self-report is not a replacement for
checking the selected controls.

---

## 8. When something differs: diagnose the layer first

| Symptom | First things to inspect |
| --- | --- |
| "I do not have that model." | Harness, account/plan, organization policy, model visibility/provider setup. |
| "I do not see context size or reasoning effort." | Whether the selected model and installed client support those options. |
| "I have the skill, but it did not run." | Selected harness, enablement, relevance/invocation, supported format, and actual load evidence. |
| "The agent cannot access GitHub." | Tool availability, integration authentication/scope, policy, and network—not just the prompt. |
| "It never asks before running that command." | Effective permission mode, runtime rules, saved approvals, and applicable policy. |
| "The CLI cannot use the tool visible in my editor." | Whether that tool depends on an extension/window or has a separately configured CLI integration. |
| "It lost an earlier decision." | Correct session, context pressure/compaction, supplied handoff, and whether the decision was explicit. |
| "It says the app works, but my browser disagrees." | Actual running checkout, process, port, execution environment, and observed check output. |

If policy or access blocks the task, capture the non-sensitive evidence and ask the
appropriate owner. Do not switch identities, weaken protections, or enable broad
permissions as a classroom fix.

**The summary:** Model controls change reasoning. Context controls change information.
Tools change capability. Permissions change authority. Environment changes where
actions happen. **None removes our responsibility to verify the result.**

---

## 9. Official references and boundaries

Product references checked **December 9, 2026**:

- [VS Code Chat view and session controls](https://code.visualstudio.com/docs/agents/run/chat-view)
- [VS Code models, reasoning effort, and context size](https://code.visualstudio.com/docs/agent-customization/language-models)
- [VS Code customization types and discovery](https://code.visualstudio.com/docs/agent-customization/overview)
- [VS Code tools and tool-selection scope](https://code.visualstudio.com/docs/agents/run/tools)
- [VS Code approvals and permission scope](https://code.visualstudio.com/docs/agents/run/approvals)
- [VS Code enterprise-management layers](https://code.visualstudio.com/docs/enterprise/manage-ai-settings)
- [VS Code harness concepts](https://code.visualstudio.com/docs/agents/concepts/agent-harnesses)
- [GitHub Copilot CLI](https://docs.github.com/en/copilot/concepts/copilot-surfaces/copilot-cli)
- [GitHub Copilot desktop app](https://docs.github.com/en/copilot/concepts/copilot-surfaces/github-copilot-app)
- [Claude Code settings and scopes](https://code.claude.com/docs/en/settings)
- [Claude Code in the desktop app](https://code.claude.com/docs/en/desktop)

This guide does not prescribe a universal configuration, verify any customer's
setup, or change editor settings. Use current product documentation and actual
session controls when translating it to a particular installation.
