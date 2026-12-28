<!-- No h1 caption: GitHub renders the repository name and description above. -->
<!-- markdownlint-disable-next-line MD041 -->
[![CI](https://github.com/octanevz/codex-debate/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/octanevz/codex-debate/actions/workflows/ci.yml)

`codex-debate` is a Claude Code skill that lets two AI models check each other's reasoning. Claude leads the debate. OpenAI's Codex CLI attacks a document, a decision or code, and Claude accepts or rebuts each objection on its merits. They continue round by round until they agree or reach a round cap, and you get a report of every point.

## When to use it

A debate costs time and money. Use it where a mistake is expensive, such as a design you will build on, a decision that is hard to reverse, a policy people will rely on, or a risky refactoring. For quick questions and routine reviews, ask Claude or Codex directly.

The skill is designed for these models:

| Side | Recommended | Where to set it |
| --- | --- | --- |
| Claude (leads) | Opus 5.6 or later, or Fable 5.2 or later | `/model` in Claude Code, before the debate |
| Codex (attacks) | GPT-6.3 Astra or later, `high` reasoning effort | your Codex configuration, or [in the request](#codex-model-and-effort) |

You can use other models, but a weaker leader can accept bad objections, and a weaker reviewer can miss problems.

## Installation

You need:

- Claude Code with plugin support (the `/plugin` command);
- the [Codex CLI](https://github.com/openai/codex) on your `PATH`, a released version from 0.180.0 on. Set up access to its model provider first; the skill cannot do that for you. For OpenAI, log in with `codex login` or an API key; you need a ChatGPT plan that includes Codex, or a funded OpenAI API account;
- Bash 3.2 or later and standard Unix tools. The skill is tested on Linux, its script also with the Bash version that macOS ships. Windows is untested.

In Claude Code:

```text
/plugin marketplace add octanevz/codex-debate
/plugin install codex-debate@octanevz
```

To update, run these commands in a terminal and restart Claude Code:

```bash
claude plugin marketplace update octanevz
claude plugin update codex-debate@octanevz
```

If you have v0.1.0, update to v0.2.0 or later before your next debate: in some Codex configurations, v0.1.0 could let Codex write files. See the [changelog](plugins/codex-debate/CHANGELOG.md).

## Usage

**Before your first debate:** Codex sends the subject, and any other file it reads on your computer, to its model provider. In an advisory debate it may read the whole project, unless you say "only the text". Your Codex command rules and permission profiles do not apply. See [Security, data and cost](#security-data-and-cost).

Ask in plain language, or call the skill by name:

```text
/codex-debate:codex-debate debate `specs/auth-design.md` with Codex until you agree
```

Your wording decides whether your file is changed:

| You ask for | What happens to your files |
| --- | --- |
| a debate about a named file "until you agree" | Claude may edit the file in every round |
| a "second opinion" on a file, or only a review | Your file stays as it is; Claude edits a copy and shows you the diff |
| a debate about a topic, without a file | Claude writes the outcome to a new file, the position file |

Claude creates new files under unused names in the working directory and reports their paths. Edits stay in place if the debate ends without agreement or stops because of an error.

You can also choose:

- the [autonomy mode](#autonomy-modes): whether Claude asks you during the debate (default: no);
- the [rigor](#rigor-advisory-or-binding): an opinion (default) or a binding record;
- the round cap: "max 3 rounds", "up to 10 rounds" (default: 5);
- the [Codex model and effort](#codex-model-and-effort);
- Codex's [web search](#web-search).

Ready-to-copy requests: [technical examples](docs/examples-technical.md) and [non-technical examples](docs/examples-non-technical.md).

## How a debate works

1. Claude sends Codex the subject and the debate rules.
2. Codex replies with numbered objections, such as "3. Session tokens never expire.", and a fixed verdict line: agreement or dispute.
3. Claude rules on each objection: it accepts it and applies the fix (or says why none is needed), or rebuts it with reasons.
4. Claude sends its rulings back, and steps 2 and 3 repeat in the same Codex session.
5. The debate ends when Codex declares agreement and neither a material point of Claude's nor a request for evidence is open, or at the round cap.
6. You get a report: each objection with its ruling and reason, the final document or diff, and everything still unresolved.

At the cap, open points are reported as unresolved, never as agreed. A fix that Claude accepts from Codex's last reply is labeled "unreviewed by Codex".

Allow several minutes per Codex call. Each round needs one; retries, repository exploration and late requests for evidence can add calls beyond the cap. A call that takes longer than 10 minutes can continue in the background, and Claude waits for it. If background tasks are turned off (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=1` or bare mode), Claude Code stops such a call instead, and the debate ends there. In an unattended session (`claude -p`, the Agent SDK, CI or a cloud session), Claude Code by default stops a call after two hours, and the debate ends there as a fault. Claude Code may ask for your permission before each call; if you do not allow the script for the session, `auto` mode stops at every round.

If a round fails because of a passing provider or network error, such as a dropped connection or a timeout, after Codex has confirmed its read-only settings, Claude restarts the debate once in a new Codex session and carries its rulings over. Any other failure ends the debate, and the report says why.

## Options

### Autonomy modes

Name the mode or describe it; an explicit name wins.

| Mode | Behavior | Also selected by |
| --- | --- | --- |
| `auto` (default) | Runs to agreement or the cap, with a one-line status per round | |
| `interactive` | After each Codex reply, shows the objections and Claude's proposed rulings, and waits for you | "check in with me each round" |
| `deadlock` | Like `auto`, but asks you when a point stays disputed for two rounds and neither side moves | "only interrupt me if you two get stuck" |

To break a deadlock, pick a side, add a constraint, or send both in another direction.

### Rigor: advisory or binding

**Advisory** (default) gives you a considered opinion. Codex may look around in the project with read-only commands, also when Claude pastes the subject: it can read related files, inspect the Git history, and run linters and calculations, and it cites what it finds. For a large code base it can use subagents, which work in the same sandbox and use more tokens. If it needs something its sandbox blocks, such as a test run, it asks, and Claude runs it or says why not. The conclusions reflect the files as they were when read. In three cases Claude gives Codex only the text, and the script takes away its command tool: you ask for that, there is no project folder, or the text comes from outside (a web page, the work of a vendor or contractor, or a stranger's pull request, not the work of a colleague). If such a text does not fit into one prompt (about 400,000 characters, because the context of GPT-6.3 Astra must also hold a revised version), Codex reads a text from outside from files; in the other two cases Claude asks you for a smaller scope. In all these debates Codex starts in an empty folder: the `AGENTS.md`, the Codex settings and the skills of the project do not apply, also your own, while those in your Codex home and your own skills in `~/.agents/skills` do.

**Binding** is for an agreement you will rely on later. Ask for it with "binding", "gate the merge on this" or "a mutually agreed record". Everything under review is pinned, as text in the prompt or as Git commits, so the agreement names the exact versions it covers. When the subject is a diff or a repository, Codex reads a separate worktree at the exact commit, and Claude checks in Git what a ruling or the agreement cites from it. Anything else Codex must ask for, and an unresolved request blocks agreement; a request first made in the last round gets one extra exchange. This proves what was agreed, not that it is right: two models can agree and both be wrong. The transcripts are the evidence, and they are in a temporary directory, so ask Claude to save them somewhere durable.

> [!WARNING]
> Binding debates that need Codex to explore the repository, or that review a refactoring diff, are experimental. They need a Git repository with everything in scope committed. Claude adds a temporary Git worktree outside your checkout and removes it at the end. Codex starts in an empty folder and reads the worktree by its full path. So the settings (`.codex/config.toml`), the `AGENTS.md`, the skills and the programs of that commit do not take effect, also not your own, because nobody has reviewed them yet; Codex can still read them as files. Claude's Git commands for this worktree also run no hooks and no filters, which could be programs of the branch; files stored with Git LFS therefore stay pointers there, and the report names them as not covered if they matter. For a diff from outside, Codex gets only the text. In a shallow clone, Claude asks you which commit a diff starts from, because Git can pick the wrong one there.

### Codex model and effort

Say "model gpt-6.3-astra" or "effort xhigh"; the choice applies to the main Codex agent in every call; a custom subagent of yours can have its own model and effort, which Codex does not report. Which effort levels exist depends on the model. Do not use `persistent` for a debate: Codex then gets a time budget of 24 hours for every call. For the most effort, choose `max`, not `ultra`: with GPT-6.3 Astra in Codex 0.180.0, `ultra` works at `xhigh` and makes Codex use subagents on its own, which costs more tokens. Otherwise Codex uses your Codex configuration. Without an effort setting there, it uses the model's default, which for GPT-6.3 Astra is below `high`; to change it, set `model_reasoning_effort = "high"` in `~/.codex/config.toml`. If the model or effort is weaker than recommended, Claude tells you when it reports on round 1, and again in the report. To keep subagents out of every debate, set `enabled = false` under `[agents]` in `~/.codex/config.toml`; a project's own `.codex/config.toml` does not apply where Codex [starts in an empty folder](#rigor-advisory-or-binding).

### Web search

In an advisory debate, Codex can search the web if its model and provider offer that, unless your Codex configuration turns it off (Codex's default is `cached`, a web index kept by OpenAI), and it must give a URL for every fact it takes from there. To set it for one debate, say "with live web search" or "without web search"; the modes are `disabled`, `cached`, `indexed` and `live`. If the outcome depends on facts that change, such as versions, prices or laws, Claude can choose live search itself and says so in the report. It does not do that for a confidential subject or one you do not control, and any web search setting in your Codex configuration wins. If the `.codex/config.toml` of the project has one, web search is off wherever Codex [starts in an empty folder](#rigor-advisory-or-binding), unless you name a mode.

Binding debates turn web search off. To allow it, say "binding, with web search". What Codex finds then counts only as a lead: Claude opens the page itself and puts the passage into the debate with URL and retrieval time. A claim that depends on a passage Claude cannot confirm stays unresolved. The agreement covers what the page said at that time, not that it is true or still there. While Codex explores a repository before round 1, web search stays off; in the rounds about a diff or a repository, Codex can both read the commit and search. Search queries leave your computer, so do not use this for a confidential subject.

## Debate shapes

How you phrase the request decides what the debate tests. These are prompt patterns, not separate modes; combine them with any mode and rigor. The [technical](docs/examples-technical.md) and [non-technical](docs/examples-non-technical.md) examples have a request to copy for each shape; their "Selects" column names it.

**Single prosecutor** (default). Codex attacks, Claude rules, as in the example under [Usage](#usage). Use it to stress-test your work.

**Socratic interrogation.** Codex attacks with the questions the document should answer but doesn't. Use it for early drafts, policies and specs, where the main risk is what they leave unsaid. Good answers invite new questions, so expect some open questions at the cap.

**Devil's advocate.** Codex makes the strongest case against a decision you have already made, and Claude defends it. The aim is a joint verdict: the decision stands, with its remaining risks named, or it should be revisited.

**Pre-registered assessment.** Claude writes down its own findings before Codex speaks, so Codex cannot influence them. Codex then attacks them and fills the gaps.

**Blind review, then cross-attack.** Both sides review the subject without seeing the other's findings, then attack each other's lists to produce one joint list. Claude saves its findings to a file before Codex starts, and the report names it. Two independent reviews can find different problems, at extra cost.

**Add-on: fresh-eyes verdict.** If you ask for it, a new Codex session without memory of the debate attacks the agreed result. This can reveal weaknesses that both debaters overlooked. It is one extra call: Claude does not debate the reply, and the report gives its verdict and open objections next to the verdict of the debate, so that you decide.

## Security, data and cost

- **Codex runs in a read-only sandbox.** One bundled script makes every call, turns approvals off, and checks the settings Codex reports. If they are wrong, Claude stops and warns you, because Codex may already have run with wider rights. Claude reviews every suggestion and makes all changes itself.
- **Codex can still read.** The sandbox does not limit reading to the files you name. What Codex reads, and everything Claude sends it, goes to its model provider, normally OpenAI. Only its instructions tell it to stay inside the project and to leave files with credentials closed. Where Codex is meant to judge only the text (you ask for "only the text", there is no project folder, a text or a diff from outside that fits into the prompt, and every binding debate that is not about a diff or a repository), the script takes away its subagents and its tools for running commands and opening images; an MCP server you have configured can still read files, and Codex keeps its patch tool: the sandbox stops it from writing, but it tells Codex whether a path exists and whether a file holds a line that Codex names. In advisory debates Codex can also [search the web](#web-search) if its model and provider offer that, unless your configuration turns it off; binding debates turn it off unless you ask for it.
- **Your Codex command rules do not apply.** These are the `.rules` files in `~/.codex/rules` and in a project's `.codex/rules`. An `allow` rule could let a command skip the sandbox, and Codex can only ignore all of your rules or none. If the skill finds rules that forbid a command or ask first, Claude shows them and starts the debate only after your yes. This search can miss unusual rules.
- **Rule files of the system configuration stay active.** Codex cannot ignore the rule files in `/etc/codex/rules`, where an administrator puts them, and a command that such a rule allows runs outside the sandbox. If there are any, Claude shows them and starts the debate only after your yes.
- **Your Codex permission profiles do not apply.** The read-only sandbox replaces a profile set with `default_permissions`, and a debate never loads a file that you select with `codex --profile <name>`. If such a profile denies reading some files, for example `.env`, Codex can read them during a debate. If the skill finds such a setting, Claude names the file and line and starts the debate only after your yes. The search reads configuration files; it does not see defaults that device management sets on a Mac.
- **Settings of an administrator can win over the skill.** They can turn one of the features below back on, or subagents where the skill turns them off, and replace the web search mode, even in a binding debate, or the effort you asked for. If they force another approval policy than `never`, or a permission profile that allows writes, no debate is possible: Codex could leave the sandbox or write files in the first call, and the skill stops after it. If they set up managed networking, Codex's commands can reach the hosts and the Unix sockets it allows (on Linux only if it allows all sockets), and so local services such as Docker, which act outside the sandbox. Claude tells you and starts the debate only after your yes if `/etc/codex/managed_config.toml` contains a setting other than the choice of the model provider, if a feature stays on, or if `/etc/codex/requirements.toml` limits the approval policies or the permission profiles, names a configuration server (`[config_server]` or `[gateway]`), sets up managed networking (`[network_proxy]`, `[experimental_network]` or `[permissions.network]`), or limits web search in a debate that sets cached, indexed or live search. Claude names the settings but never sees their values, because these files can hold credentials. Apart from features that stay on, the skill does not see what device management sets on a Mac or what a configuration server or a ChatGPT workspace sends to Codex.
- **The sandbox covers shell commands and file patches, not every tool.** The script also turns off image generation, memories, plugins and Codex's connected apps for the debate, and the feature `multi_agent_v2`, which would override the switch for subagents, where Codex's feature list names them; if it does not, the report says so. MCP servers, other connectors, hooks and a notification program (`notify`) you have configured for Codex, and policy managed by your administrator, stay active and act outside the sandbox. They are your own trust decision. So are the startup files of your shell (such as `.zshrc`), which Codex runs outside the sandbox when a session starts, and the programs on your `PATH`: the script ignores entries that are no absolute path, such as `./bin`, but Claude's own commands do not, and an absolute entry can also lie in a project. The prompts tell Codex to use no MCP server. In an advisory debate you can allow one by name, such as "Codex may use the MCP server docs". It must already be set up in your Codex configuration, it gets whatever Codex sends it, and it works outside the sandbox. In Codex 0.180.0, a debate refuses an MCP tool unless you have approved it in your Codex configuration, its server marks it as read-only, or its server marks it as both non-destructive and closed-world. Nobody checks what a server says about its tools, so such a tool can write, and only the prompt tells Codex not to. Codex starts your MCP servers with every call, also those in the `.codex/config.toml` of a project that you trust in Codex and start the debate in, except where it [starts in an empty folder](#rigor-advisory-or-binding). Anything in your Codex configuration, or in that of your administrator, that passes on what Codex does can receive the content of the debate: prompts, also earlier ones, replies, and text that Codex reads. Examples are `notify` and the export of OpenTelemetry logs (`[otel]`).
- **Claude can run commands that Codex asks for,** such as a test, if they are safe and within the task. They run with the permissions of your Claude Code session, not in Codex's sandbox. Claude is told not to run code from outside your team, such as the tests of a stranger's pull request, unless you ask for that run.
- **Documents can manipulate the review.** If you don't control the content, treat the verdict as advisory, even in a binding debate.
- **In a blind review, only an instruction keeps Codex away from Claude's findings.** Claude saves them outside the project and does not tell Codex about them, but the sandbox would not stop Codex from reading them. If that is not enough for you, add "only the text".
- **Project instructions reach Codex.** Codex can also receive project instructions from `AGENTS.md` and follow references they contain, which can influence the review even when the subject is fenced. Codex loads these files itself and sends them to its model provider. Where Codex [starts in an empty folder](#rigor-advisory-or-binding), it does not load those of the project; the ones in your Codex home still apply. A `$name` in an inlined subject that matches an enabled Codex skill also loads that skill's instructions, outside the fence. The skill can be one of yours or, in the other advisory debates, one that the project brings: Codex reads `.agents/skills` and `.codex/skills` in the working folder and in each folder above it up to the repository root, also in a project you have not trusted.
- **Both sides cost usage:** your Claude Code session and your account with Codex's model provider, normally OpenAI.
- **Local records:** the transcripts are in a temporary directory, which your system may clear. Codex keeps its session under `~/.codex` (or `$CODEX_HOME`) until you delete it. The report names both and offers to delete them. Parts of a deleted session can remain in Codex's database files.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the development setup and the tests.
