# Codex Debate

Claude Code skills that get you a second opinion from an independent AI agent. Current skills:

- **codex-debate**: an iterative adversarial debate between Claude (leading agent) and the headless [Codex CLI](https://github.com/openai/codex) over a spec, design, plan, document, position, refactoring, or codebase, running to convergence or a round cap.

## Installation

```text
/plugin marketplace add octanevz/codex-debate
/plugin install codex-debate@octanevz
```

You need current releases of Claude Code, Git, Bash (5 or later; on macOS from Homebrew) and the Codex CLI (0.180.0 or later) with access to its model provider; for OpenAI, that is a login with a ChatGPT plan that includes Codex or a funded OpenAI API account. Older versions are neither detected nor tested.

## Recommended models

The skill is meant for subjects where errors are expensive, with Claude Opus 5.6+ or Fable 5.2+ selected in Claude Code and GPT-6.3+ Astra at `high` effort on the Codex side.

## Security and cost notes for codex-debate

- The skill runs Codex read-only: a bundled script fixes the read-only sandbox, turns approvals off, and stops the debate if Codex reports any other setting. Claude reviews every suggestion and applies accepted changes itself.
- Your Codex command rules (`.rules` files) and permission profiles do not apply during a debate. If the skill finds some that restrict Codex, or files of an administrator in `/etc/codex`, which can win over the script, Claude asks you before the debate starts.
- The sandbox covers shell commands and file patches. The script also turns off image generation, memories, plugins and Codex's connected apps. MCP servers, which the prompts forbid unless you name one, other connectors, hooks, a notification program (`notify`), log exporters (`[otel]`), the startup files of your shell and administrator-managed policy work outside the sandbox and remain your own trust decision.
- Debated content, and whatever Codex reads in your project (unless you say "only the text"), is sent to Codex's model provider, normally OpenAI, whose usage costs apply.
- Transcripts are written to a temporary directory, and Codex stores its session under `$CODEX_HOME` (default `~/.codex`) until deleted. The skill discloses both and deletes them on request; parts of a deleted session can remain in Codex's database files.

Full documentation, worked examples, and the compliance test suite live in the [repository](https://github.com/octanevz/codex-debate).
