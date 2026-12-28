# Codex Debate

Claude Code skills that get you a second opinion from an independent AI agent. Current skills:

- **codex-debate**: an iterative adversarial debate between Claude (leading agent) and the headless [Codex CLI](https://github.com/openai/codex) over a spec, design, plan, document, position, refactoring, or codebase, running to convergence or a round cap.

## Installation

```text
/plugin marketplace add octanevz/codex-debate
/plugin install codex-debate@octanevz
```

The codex-debate skill additionally requires Bash 3.2 or later with standard Unix tools, and the `codex` CLI, version 0.180.0 or later, installed and with access to its model provider; for OpenAI, that is a login with a ChatGPT plan that includes Codex or a funded OpenAI API account.

## Recommended models

The skill is meant for subjects where errors are expensive, with Claude Opus 5.6+ or Fable 5.2+ selected in Claude Code and GPT-6.3+ Astra at `high` effort on the Codex side.

## Security and cost notes for codex-debate

- The skill runs Codex read-only: a bundled script fixes the read-only sandbox, turns approvals off, ignores your Codex command rules (`.rules` files) and permission profiles, and stops the debate if Codex reports any other setting. The skill looks for rules that forbid a command or ask first, for permission profiles, for rule files of the system configuration, which stay active, and for settings of an administrator, which can win over the script; if it finds any, Claude asks you before the debate starts. Claude reviews every suggestion and applies accepted changes itself. The sandbox covers shell commands and file patches; the script also turns off image generation, memories, plugins, Codex's connected apps and the feature `multi_agent_v2`, which would override the switch that turns subagents off, where Codex's feature list names them (the report says so if it does not, or if an administrator keeps one on). Subagents of Codex work in the same sandbox. MCP servers, which the prompts forbid unless you name one for an advisory debate, other connectors, hooks, a notification program (`notify`), the startup files of your shell and administrator-managed policy work outside the sandbox and remain your own trust decision. Anything configured there that passes on what Codex does, such as `notify` or the export of OpenTelemetry logs (`[otel]`), can receive the content of the debate.
- Debates call the external Codex CLI: its model provider's usage costs apply, and debated content (inlined subjects, and whatever Codex reads in your project, which an advisory debate allows unless you say "only the text") is sent to Codex's model provider, normally OpenAI.
- Debate transcripts are written to a temporary directory, and Codex durably stores its session under the active Codex home (`$CODEX_HOME`, default `~/.codex`) until deleted; the skill discloses both and deletes them on request; parts of a deleted session can remain in Codex's database files.

Full documentation, worked examples, and the compliance test suite live in the [repository](https://github.com/octanevz/codex-debate).
