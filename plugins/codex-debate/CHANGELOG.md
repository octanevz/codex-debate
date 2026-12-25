# Release Notes

## v0.2.0 - codex-debate: closed two write paths, tuned for current models

Requires Codex CLI 0.180.0 or later.

### Security

v0.1.0 could let Codex write files although its sandbox was reported as `read-only`. Update if either case applies to you:

- **Automatic approval review** is enabled in your Codex configuration. Since Codex 0.174, `codex exec` follows the configured approval policy, so an approved command could leave the sandbox.
- **An `allow` rule** exists in your Codex command rules (`.rules` files in `~/.codex/rules` or a project's `.codex/rules`). A command that matches such a rule skips the sandbox, even with approvals off.

Both are closed: every call now turns approvals off and ignores user and project command rules. Codex can only ignore all of them or none, so the skill looks for rules that forbid a command or ask first; if it finds any, Claude shows them and asks you before the debate starts. It asks in the same way about two things it cannot change: rule files of the system configuration (`/etc/codex/rules`), which stay active and can let a command skip the sandbox, and a permission profile (`default_permissions`), which the read-only sandbox replaces, so that a file the profile denies Codex to read becomes readable.

### Highlights

- **One script makes every Codex call.** `scripts/codex-call.sh` (Bash 3.2 or later, no extra dependencies) fixes the read-only flags, accepts no others, and checks exit code, run header and session on every call, and the verdict on every debate round. The debate stops if Codex reports anything but the required settings. Color forced by the environment (`FORCE_COLOR`) no longer breaks that check.
- **Fewer tools outside the sandbox.** The sandbox covers shell commands and file patches only. Every call now also turns off subagents, image generation, memories, plugins and Codex's connected apps, where Codex's feature list names them (the report says so if it does not), and the prompts name the tools Codex may use. MCP servers, other connectors and hooks remain your own trust decision.
- **Tuned for Claude Opus 5.6 / Fable 5.2 and GPT-6.3 Astra.** Skill text and prompts are shorter and say each rule once. On Opus 5.6 the per-round status line could stay hidden; it is now sent as its own message. A Codex call that outlasts Claude Code's 10-minute limit and continues in the background no longer ends the debate. If a round fails with a passing provider or network error, such as a dropped connection or a timeout, after Codex has confirmed its read-only settings, Claude restarts the debate once in a new Codex session. A call that loses the network now ends with such a fault; Codex 0.180 would otherwise retry without end. Codex can no longer set itself a goal, which would keep a call running turn after turn. If your Codex model or effort is weaker than recommended, Claude says so when it reports on round 1.
- **Clearer agreement.** Codex may agree only when it has no material objection left and needs no more evidence. In binding debates, an agreement no longer counts if Codex compacted its session while files were listed only as unchanged, and each file is fenced verbatim, so that the agreed text is the text of the file.
- **Binding debates turn web search off**, and Codex no longer reads saved memories in any debate. In advisory debates Codex must give a URL for every fact it takes from the web. Codex is asked to list its most material objection first, so that the length limit cannot cut it.
- **Current CLI options.** `--effort` replaces the deprecated `-c model_reasoning_effort`; the fixed list of effort levels is gone, since levels depend on the model.
- **Documentation.** The README states which models the skill is designed for and when to use it. Examples moved to `docs/`, split into technical and non-technical.
- **Tests.** The Codex stub now derives its reported settings from the flags it receives; before, it always reported safe values. New: free tests for the script (in CI, also with Bash 3.2 and on macOS), a free test of the real CLI against a mock model, the scenarios `unsafe-header`, `restrictive-rules`, `second-opinion`, `round-cap`, `direct-read`, `fault-restart`, `fault-twice`, `interactive-stop`, `deadlock-ask`, `weak-settings`, `compaction-agreement`, `evidence-at-cap`, `binding-explore`, `position-file`, `user-options`, `diff-review`, `refused-login`, `rules-confirmed`, `rules-declined`, `fresh-eyes`, `blind-review`, `declined-evidence`, `binding-restart`, `rules-restart`, `delete-records`, `delete-fails`, `delete-leftover` and `retry-fails`, and live checks that Codex is denied writes in both cases above. Scenarios run on Opus by default. The triggering suite fails a case when a run is broken, instead of counting it as "not invoked".

**Full changelog:** <https://github.com/octanevz/codex-debate/compare/codex-debate--v0.1.0...codex-debate--v0.2.0>

## v0.1.0 - codex-debate: adversarial Claude-vs-Codex debates

First release of the codex-debate plugin, shipping the `codex-debate` skill: an iterative adversarial debate between Claude (leading agent) and the headless Codex CLI over any subject (specs, designs, plans, code, security reviews, or non-technical positions), running until both converge or a round cap is reached.

### Highlights

- **Debate protocol.** Codex needs no counterpart skill or preloaded context: canonical, Codex-negotiated prompt fragments carry every rule (reply cap, deep-dive exemption, numbered objections, strict `VERDICT: AGREEMENT` / `VERDICT: DISPUTE REMAINS` grammar), session resume preserves Codex's memory across rounds, and Claude rules on every point independently (concede and record, revise when warranted, or rebut), tracked in a stable-ID dispute ledger. Three interaction modes: autonomous, interactive, and pause-on-deadlock; autonomous runs emit a per-round status line (round count vs cap, Codex's verbatim verdict, dispute-ledger tally) as the user's live signal between calls.
- **Topic-generic by design.** The templates work for any subject, technical or not: claim-structured subjects get numbered claims for citation; creative or precisely formatted text is fenced verbatim (injection-defended) with objections anchored by short quoted phrases or structural positions.
- **Two rigor levels.** Advisory debates deliver a considered opinion over inlined subjects or direct file reads with spot-checked `file:line` citations; binding debates (opt-in) produce a mutually agreed record over pinned content only: fenced bytes or SHA-pinned trees, with version manifests, an evidence channel, and repo-scale exploration mechanics in a dedicated protocol reference.
- **Three debate shapes, documented.** The user guide describes a ladder of ready-to-copy prompt shapes: single prosecutor (the default), pre-registered assessment, and blind commit followed by cross-attack, with split technical and non-technical example tables crossing shapes with modes and rigor, and a live-trail section for terminal multiplexers. The guide was itself refined by running blind Claude/Codex cross-attack reviews with the skill.
- **Hard rule: Codex never writes.** Every Codex invocation runs in a read-only sandbox with approvals disabled, verified via the run header; Codex proposes, Claude applies. No task instruction, user request, or Codex offer constructs a write-enabled call, and applying a Codex-authored patch unreviewed counts as Codex writing.
- **Marketplace layout and CI.** The repository is a Claude Code marketplace with the plugin under `plugins/codex-debate/` (installations ship only the plugin), strict-validated manifests, per-plugin release tags, and CI running shellcheck, shfmt, markdownlint, and manifest validation on every push and pull request, hardened with pinned tool versions, checksums, and least-privilege permissions. Contributor documentation (test prerequisites, costs, pre-PR checklist) lives in CONTRIBUTING.md.
- **Tested end to end.** Compliance scenarios drive a real headless agent against a stubbed Codex CLI with recorded RED baselines (including sandbox write-temptation and creative-subject anchoring, the latter asserting byte-for-byte fencing and per-objection anchor resolution); a live contract check validates the canonical wording against the real Codex CLI; a triggering suite measures routing including the pure-delegation no-trigger gate; an install smoke test verifies the packaged artifact.

**Full changelog:** <https://github.com/octanevz/codex-debate/releases/tag/codex-debate--v0.1.0>
