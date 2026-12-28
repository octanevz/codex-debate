# CLAUDE.md

Guidance for Claude Code and other coding agents (see `AGENTS.md`) when working in this repository, ordered by workflow: edit → test → lint → release.

Layout: the repository root is the marketplace (`.claude-plugin/marketplace.json`); each installable plugin lives under `plugins/<plugin>/` with its own `.claude-plugin/plugin.json`, `skills/<name>/` directories, `README.md`, `LICENSE`, and `CHANGELOG.md`. Tests, baselines, and contributor files stay at the repository root — installations copy only the plugin directory.

## Editing and testing skills

- When editing a skill that has a compliance suite under `tests/<name>/`, run the relevant scenarios before committing (each scenario run costs one headless Claude session); CONTRIBUTING.md documents usage. The suites load the skill via a `~/.claude/skills` symlink into `plugins/<plugin>/skills/<name>/`.
- Add a scenario only for a failure seen in real use, for a safety rule, or for a common use without a test. Prefer a free script test.
- After changing `scripts/codex-call.sh`, run `tests/codex-call/run.sh` (free, in CI). The script may assume Bash 5 and current tools, but must work with the BSD tools of macOS.
- After changing `scripts/codex-call.sh` or upgrading Codex, also run `tests/codex-cli/run.sh`: the real CLI against a local mock model (free, no login, not in CI; needs `python3`).
- Some suites include a live check against a real external CLI (currently `tests/codex-debate/live-contract.sh`, covering `scripts/codex-call.sh` and every prompt fragment except `verdict-retry.md`). Run a live check after changing what it covers or upgrading the CLI it calls, not routinely.
- After changing a skill's frontmatter `description`, run the triggering suite (`tests/skill-triggering/run.sh`; costs API calls, not in CI): compliance suites exercise behavior after invocation, not routing. (`claude plugin eval` could replace this suite; it needs Claude Code 2.1.269 or later.)
- After changing manifests or the repository layout, run the install smoke test: `tests/plugin-install/smoke.sh`.
- Recorded RED baselines under `tests/<name>/baselines/` are historical evidence; do not overwrite them.

## Left out on purpose

Binding mode, support for old tool versions, the mode `deadlock`, fresh-eyes reviews, the analysis of administrator settings, and tests for rare edge cases. The skill serves one developer who asks for a second opinion on their own machine, and these cost more upkeep than they are worth there, so do not add them back.

## Before committing: lint and format

CI (`.github/workflows/ci.yml`) runs these on every push to `main` and every PR; run them locally first and fix findings — each must come back clean.

```bash
# all from the repository root

# shell scripts: every tracked script and test stub, same command as CI
git ls-files '*.sh' 'tests/*/bin/*' | xargs shellcheck

# report formatting diffs; fix with: shfmt -w <files>
shfmt -d .

# test checks that cannot fail: in `check "name $(cmd)" $?` the substitution
# replaces the result, so save it first (rc=$?); must print nothing
! grep -rnE '^[[:space:]]*(check|ok)[[:space:]].*\$\(.*\$\?"?[[:space:]]*(#.*)?$' tests

# call script
tests/codex-call/run.sh

# markdown
markdownlint-cli2 "**/*.md"

# manifests
claude plugin validate . --strict
claude plugin validate plugins/codex-debate --strict
```

Notes:

- `shfmt` reads its settings (indent, case indent, redirect spacing) from the repository root `.editorconfig`, so running from the root works; run it without style flags. The pinned style covers shipped skill scripts, each suite's top-level scripts and `bin/codex`; nested `scenarios/*/checks.sh` stay on shfmt's default style.
- Markdown lint config is layered: the root `.markdownlint.jsonc` plus ones further down (for the shipped prompts `plugins/.markdownlint-cli2.jsonc`, outside the plugin so that it does not ship) that exempt prompt/fixture payload files (delivered verbatim to agents, not documents) from document-shape rules. Always lint from the repository root; from a subdirectory, config discovery stops at the working directory and produces spurious findings.
- CI pins its tool versions (shfmt, markdownlint-cli2, Claude Code CLI), which may differ from what is installed locally; when local and CI results disagree, the versions pinned in `.github/workflows/ci.yml` are the authority.

## Releasing

- A release ships as a single commit: the plugin/test changes, the version bump, and the changelog entry together.
- The version lives only in `plugins/<plugin>/.claude-plugin/plugin.json` — the marketplace entry carries no version, so there is nothing to keep in sync.
- Add a `plugins/<plugin>/CHANGELOG.md` entry (changelog style, newest first) with a `**Full changelog:**` compare link; repeated per-version headings are fine — `MD024` is relaxed to `siblings_only`. First-release exception: a plugin's first version has no prior tag to compare against, so its entry links the release tag instead (as v0.1.0 does).
- Tag with `claude plugin tag plugins/<plugin>` — it creates an annotated `<plugin>--v<version>` tag after validating the manifests agree — and push the branch and tag together.
