<!-- No h1 caption: GitHub renders the repository name and description above. -->
<!-- markdownlint-disable MD033 MD041 -->
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/logo-dark.svg">
  <img src="assets/logo-light.svg" alt="codex-debate" width="420">
</picture>
<!-- markdownlint-enable MD033 MD041 -->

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

The skill and its prompts were written with the vendors' prompting guides in mind: [Claude Opus 5.6](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-6), [Claude Fable 5.2](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-fable-5-2) and [GPT-6.3 Astra](https://developers.openai.com/api/docs/guides/latest-model?model=gpt-6.3-astra#prompting-best-practices).

## Installation

You need:

- a current release of Claude Code;
- the [Codex CLI](https://github.com/openai/codex), 0.180.0 or later, on your `PATH`. Set up access to its model provider first; the skill cannot do that for you. For OpenAI, log in with `codex login` or an API key; you need a ChatGPT plan that includes Codex, or a funded OpenAI API account;
- Git, and Bash 5 or later (on macOS from Homebrew).

Older versions are neither detected nor tested. The skill is tested on Linux, its script also on macOS. Windows is untested.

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

**Before your first debate:** Codex sends the subject, and any other file it reads on your computer, to its model provider. It may read the whole project, unless you say "only the text". Your Codex command rules and permission profiles do not apply. See [Security, data and cost](#security-data-and-cost).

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
- [what Codex can read](#what-codex-can-read): the project (default) or only the text;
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

Allow several minutes per Codex call. Each round needs one; a retry can add another. A call that takes longer than 10 minutes can continue in the background, and Claude waits for it. If background tasks are turned off (`CLAUDE_CODE_DISABLE_BACKGROUND_TASKS=1` or bare mode), Claude Code stops such a call instead, and the debate ends there. In an unattended session (`claude -p`, the Agent SDK, CI or a cloud session), Claude Code by default stops a call after two hours, and the debate ends there as a fault. Claude Code may ask for your permission before each call; if you do not allow the script for the session, `auto` mode stops at every round.

If a round fails because of a passing provider or network error, such as a dropped connection or a timeout, after Codex has confirmed its read-only settings, Claude restarts the debate once in a new Codex session and carries its rulings over. Any other failure ends the debate, and the report says why.

## Options

### Autonomy modes

Name the mode or describe it; an explicit name wins.

| Mode | Behavior | Also selected by |
| --- | --- | --- |
| `auto` (default) | Runs to agreement or the cap, with a one-line status per round | |
| `interactive` | After each Codex reply, shows the objections and Claude's proposed rulings, and waits for you | "check in with me each round" |

### What Codex can read

**The project** (default). Codex may look around in the project with read-only commands, also when Claude pastes the subject: it can read related files, inspect the Git history, and run linters and calculations, and it cites what it finds. For a large code base it can use subagents, which work in the same sandbox and use more tokens. If it needs something its sandbox blocks, such as a test run, it asks, and Claude runs it or says why not. The conclusions reflect the files as they were when read.

**Only the text.** The script takes away Codex's tools for running commands and opening images, turns web search off, and starts Codex in an empty folder, so that nothing of the project reaches it: no `AGENTS.md`, no Codex settings, no skills. Your own global instructions, settings and skills still apply. This applies if you ask for "only the text", if there is no project folder, or if the text comes from outside: a web page, the work of a vendor or contractor, or a stranger's pull request, not the work of a colleague. If the text does not fit into one prompt (about 400,000 characters), Claude asks you for a smaller scope.

### Branches and local changes

Ask for a review of a branch or of your uncommitted changes. For a branch, Claude and Codex review the diff from the merge base with the target branch to the tip, and the report names both commits. The branch need not be checked out. Your checkout stays as it is, and the findings go into the report. If you ask, Claude also implements them after the debate: for local changes, in your files, without staging or committing; for a branch, on a new branch in a separate worktree.

A verdict is an opinion, also if you want to gate a merge on it: two models can agree and both be wrong.

### Codex model and effort

Say "model gpt-6.3-astra" or "effort xhigh"; the choice applies to every call of the debate. Otherwise Codex uses your Codex configuration. Without an effort setting there, it uses the model's default, which for GPT-6.3 Astra is below `high`; to change it, set `model_reasoning_effort = "high"` in `~/.codex/config.toml`. If the model or effort is weaker than recommended, Claude tells you when it reports on round 1, and again in the report.

Which effort levels exist depends on the model. For the most effort, choose `max`: `ultra` lets Codex use subagents on its own, except where it gets only the text, and `persistent` gives it a time budget of 24 hours for every call.

### Web search

Codex can search the web if its model and provider offer that, unless your Codex configuration turns it off (Codex's default is `cached`, a web index kept by OpenAI). It must give a URL for every fact it takes from there. To set it for one debate, say "with live web search" or "without web search"; the modes are `disabled`, `cached`, `indexed` and `live`. Where Codex gets only the text, web search is off unless you name a mode.

## Debate shapes

How you phrase the request decides what the debate tests. These are prompt patterns, not separate modes; combine them with any mode. The [technical](docs/examples-technical.md) and [non-technical](docs/examples-non-technical.md) examples have a request to copy for each shape; their "Selects" column names it.

**Single prosecutor** (default). Codex attacks, Claude rules, as in the example under [Usage](#usage). Use it to stress-test your work.

**Socratic interrogation.** Codex attacks with the questions the document should answer but doesn't. Use it for early drafts, policies and specs, where the main risk is what they leave unsaid. Good answers invite new questions, so expect some open questions at the cap.

**Devil's advocate.** Codex makes the strongest case against a decision you have already made, and Claude defends it. The aim is a joint verdict: the decision stands, with its remaining risks named, or it should be revisited.

**Pre-registered assessment.** Claude writes down its own findings before Codex speaks, so Codex cannot influence them. Codex then attacks them and fills the gaps.

**Blind review, then cross-attack.** Both sides review the subject without seeing the other's findings, then attack each other's lists to produce one joint list. Claude saves its findings to a file before Codex starts, and the report names it. Two independent reviews can find different problems, at extra cost.

## Security, data and cost

- **Codex runs in a read-only sandbox.** One bundled script makes every call, turns approvals off, and checks the settings Codex reports. If they are wrong, Claude stops and warns you, because Codex may already have run with wider rights. Claude reviews every suggestion and makes all changes itself.
- **What Codex can read.** The sandbox does not limit reading to the files you name. Only its instructions tell Codex to stay inside the project and to leave files with credentials closed. If that is not enough, say "only the text"; Codex then keeps only its patch tool, which cannot write but can tell it whether a file holds a line that it names, and any MCP server you have configured.
- **Where the data goes.** What Codex reads, and everything Claude sends it, goes to its model provider, normally OpenAI. Web search queries leave your computer too.
- **Which of your rules do not apply.** Your Codex command rules (`.rules` files) and permission profiles (`default_permissions`) have no effect during a debate, so Codex could read a file that a profile denies. If the skill finds a rule that forbids a command or asks first, or a profile, Claude shows you where and starts only after your yes. It asks in the same way about files of an administrator in `/etc/codex`: they stay active and can win over the skill. The search is simple and can miss unusual settings.
- **What runs outside the sandbox.** The sandbox covers shell commands and file patches. The script also turns off image generation, memories, plugins and Codex's connected apps. MCP servers, other connectors, hooks, a notification program (`notify`), log exporters (`[otel]`) and the startup files of your shell stay active; they are your own trust decision, and some can receive the content of the debate. In a project that you trust in Codex, that includes MCP servers named in its `.codex/config.toml`, also on a colleague's branch that you have checked out.
- **MCP servers.** The prompts tell Codex to use none. You can allow one by name, such as "Codex may use the MCP server docs". It must be set up in your Codex configuration. Because approvals are off, Codex refuses a tool unless your configuration or that of a project you trust in Codex approves it, or its server marks it as read-only or as both non-destructive and closed-world. Nobody checks these marks, so only the prompt tells Codex to use nothing that writes.
- **Claude can run commands that Codex asks for,** such as a test, if they are safe and within the task. They run with the permissions of your Claude Code session. Claude is told not to run code from outside your team unless you ask for that run.
- **Documents can manipulate the review.** If you don't control the content, do not rely on the verdict. Instructions can also come from the project's `AGENTS.md`, and a `$name` in the subject can load a Codex skill of that name.
- **Both sides cost usage:** your Claude Code session and your account with Codex's model provider.
- **Local records:** the transcripts are in a temporary directory, which your system may clear. Codex keeps its session under `~/.codex` (or `$CODEX_HOME`) until you delete it. The report names both and offers to delete them. Parts of a deleted session can remain in Codex's database files. Claude Code also keeps its own record of your session, normally under `~/.claude/projects/`; it can contain the prompts and replies, and this deletion leaves it alone.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the development setup and the tests.
