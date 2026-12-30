# Release Notes

## v0.2.3 - codex-debate: no more manifest warning in Claude Desktop

### Fixed

- **Manifest warning.** Claude Desktop reported an unrecognized key `$schema` in `plugin.json`. The key only served autocomplete in editors and is removed. The warning was harmless, and the skill itself is unchanged.

**Full changelog:** <https://github.com/octanevz/codex-debate/compare/codex-debate--v0.2.2...codex-debate--v0.2.3>

## v0.2.2 - codex-debate: new icon

### Highlights

- **New icon.** The plugin has a new icon, and the README shows the matching logo. The skill itself is unchanged.

**Full changelog:** <https://github.com/octanevz/codex-debate/compare/codex-debate--v0.2.1...codex-debate--v0.2.2>

## v0.2.1 - codex-debate: every point gets an answer, length per point

### Highlights

- **No silent agreement.** Codex now answers every point that Claude raises and asks it to judge, by its ID and with a reason, or marks it `not examined`. A point without a reasoned answer stays open whatever the verdict says, also after a general "I agree with all your points": Claude asks again, and the report never presents it as agreed. In a real review, Codex had never mentioned 24 of Claude's 33 points, and the debate still ended in an agreement.
- **Length follows the number of points.** About 100 words per objection and one line per point that Codex agrees with replace the limit of about 400 words per reply, which left little room when both sides bring their own list. One longer `DEEP-DIVE:` per reply stays.
- **Tests.** The live contract check also looks for an answer to Claude's own points. A new scenario, `skipped-point`, has Codex agree without answering one.

**Full changelog:** <https://github.com/octanevz/codex-debate/compare/codex-debate--v0.2.0...codex-debate--v0.2.1>

## v0.2.0 - codex-debate: tuned for Opus 5.6, Fable 5.2 and GPT-6.3 Astra, two write paths closed

Requires current releases of Claude Code, Git, Bash (5 or later; on macOS from Homebrew) and the Codex CLI (0.180.0 or later). Older versions are neither detected nor tested.

### Security

v0.1.0 could let Codex write files although its sandbox was reported as `read-only`. Update if either case applies to you:

- **Automatic approval review** is enabled in your Codex configuration. Since Codex 0.174, `codex exec` follows the configured approval policy, so an approved command could leave the sandbox.
- **An `allow` rule** exists in your Codex command rules (`.rules` files in `~/.codex/rules` or a project's `.codex/rules`). A command that matches such a rule skips the sandbox, even with approvals off.

Both are closed: every call now turns approvals off and ignores user and project command rules. If the skill finds rules that restrict Codex, a permission profile, or files of an administrator in `/etc/codex`, Claude asks you before the debate starts.

### Removed

- **Binding mode.** It recorded which bytes were agreed on, not that the agreement is right. A request for a binding debate now gets a normal one that names the commit or file version.
- **The mode `deadlock`.** Use `interactive` to decide during the debate.

### Highlights

- **Tuned for the latest models:** Claude Opus 5.6 or Fable 5.2 leading, and GPT-6.3 Astra at `high` effort attacking. The skill text and prompts were revised for them. The per-round status line is now a message of its own. If your Codex model or effort is weaker than recommended, Claude says so.
- **One script makes every Codex call.** `scripts/codex-call.sh` fixes the read-only flags, accepts no others, and checks exit code, run header, session and verdict. The debate stops if Codex reports anything but the required settings, and a reply gets its normal file name only after it has passed the checks.
- **Reviews of branches and local changes.** Claude and Codex review the diff from the merge base to the tip, or your uncommitted changes. Your checkout stays as it is, and the findings go into the report.
- **Codex can check more.** It may look around in the project with read-only commands, also when the subject is pasted into the prompt, and may use subagents in the same sandbox. For what its sandbox blocks, such as a test run, it can ask, and Claude supplies the output or says why not.
- **"Only the text" is enforced.** The script then takes away Codex's tools for running commands and opening images, turns web search off unless you name a mode, and starts Codex in an empty folder. This is also the rule for text from outside your team, such as a stranger's pull request, whose code Claude does not run unless you ask for that run. If your Codex version does not offer the switches for these tools, the debate does not start.
- **Fewer tools outside the sandbox.** Every call turns off image generation, memories, plugins and Codex's connected apps. The prompts forbid MCP servers, unless you name one.
- **Long calls and faults.** A call that takes longer than 10 minutes can continue in the background; an unattended session stops it after two hours by default. After a passing provider or network error, Claude restarts the debate once in a new Codex session. A call that loses the network now ends instead of retrying without end.
- **Clearer agreement.** Codex may agree only when it has no material objection left and needs no more evidence. A change after its last reply is labeled "unreviewed by Codex".
- **Blind reviews leave a record.** Claude saves its own findings to a file before Codex is called, and the report names that file.
- **Deleting a debate.** The report offers to delete the transcripts and the Codex sessions, and says that parts of the text can remain in Codex's database files.
- **Tests.** Free tests of the call script and of the real CLI against a mock model, and a smaller set of scenarios for common uses and safety rules.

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
