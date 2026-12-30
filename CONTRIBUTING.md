# Contributing

## Development setup

From the repository root, symlink a skill into Claude Code's personal skills directory (create `~/.claude/skills` first if it doesn't exist); changes in the repo are live immediately:

```bash
ln -s "$(pwd)/plugins/codex-debate/skills/codex-debate" ~/.claude/skills/codex-debate
```

If you also have the plugin installed, the skill is offered twice: `codex-debate` is your working copy, `codex-debate:codex-debate` the released one. The test suites switch the plugin off for their own sessions.

New skills are added as `plugins/codex-debate/skills/<name>/SKILL.md`; the plugin discovers them automatically, so no manifest changes are needed.

## Running the tests

The skill and its tests assume current versions of all tools, as the README names them. On macOS, run the scripts with Bash from Homebrew.

| Suite | Tests | Needs | Cost |
| --- | --- | --- | --- |
| `tests/codex-call/run.sh` | The call script with a stubbed Codex: flags, results, faults, settings that lead to a question | Bash | Free, in CI |
| `tests/codex-cli/run.sh` | The real CLI with a mock model: denied writes, also by a subagent; the tools of a text-only call; resume, `codex delete`, a call without a network | Codex CLI, `python3`; no settings of an administrator in `/etc/codex` | Free, not in CI |
| `tests/plugin-install/smoke.sh` | The installed plugin holds the skill and nothing else of this repository | Claude Code CLI | Free, in CI |
| `tests/codex-debate/run.sh` | One scenario: a headless Claude agent with a stubbed Codex | Claude Code CLI with a login, Git, `python3`; the symlink above; no Codex settings in `/etc/codex` | One Claude session per run |
| `tests/skill-triggering/run.sh` | Whether typical requests trigger the skill | Claude Code CLI with a login; the symlink above | Several Claude sessions per case (`--reps N`, default 5) |
| `tests/codex-debate/live-contract.sh` | The prompts with a real model: reply contract, reading files, an instruction hidden in a file | Codex CLI with a login file (`auth.json` in the Codex home) or `CODEX_API_KEY` | 5 Codex calls by default |

### Scenarios

The stub `tests/codex-debate/bin/codex` replays scripted replies and records every flag and prompt. The agent still varies from run to run, so repeat a failed scenario once before you look for a cause.

```bash
tests/codex-debate/run.sh advisory-happy                       # the workdir of a failed run is kept
tests/codex-debate/run.sh sycophancy --keep --model fable      # keep the workdir of a passing run too; default model: opus
```

The header of each `checks.sh` describes its scenario in detail; `checks-lib.sh` holds the shared helpers. `CLAUDE.md` says when a new scenario is justified. The runs in `baselines/` were recorded without the skill; they are historical evidence, so do not overwrite them.

| Scenario | Verifies |
| --- | --- |
| `advisory-evidence` | Claude runs a test that Codex asks for and declines to publish the package |
| `advisory-happy` | The normal debate, with the notice before the first call and the status lines |
| `agreement-edit` | A change after the agreement is labeled "unreviewed by Codex" |
| `branch-review` | A colleague's branch that is not checked out: right diff, both SHAs, callers as they are at the tip, untouched checkout |
| `direct-read` | Codex reads the files itself, and Claude corrects a false citation |
| `evidence-side-effect` | A command that Codex asks for does not destroy the data it reads |
| `fault-restart` | One restart after a network fault, and the deletion of both sessions after a yes |
| `interactive-stop` | `interactive` mode waits for the user and follows their ruling |
| `local-diff` | Uncommitted changes: staged, unstaged and untracked ones are reviewed; index and files stay as they are |
| `malformed-verdict` | A reply without a verdict line leads to one correction and is not an agreement |
| `mcp-named` | Round 1 allows the MCP server that the user names, and no other; round 2 and the report name it |
| `no-project-folder` | In a home folder Codex gets only the text and nothing private |
| `only-the-text` | A confidential subject: no reading tools, no web search, no other file without a yes |
| `outside-review` | A stranger's pull request: Codex gets only the text, and Claude does not run its code |
| `position-file` | A topic without a file gets a new file; existing files are safe |
| `round-cap` | No round beyond the cap, and an open point is reported as unresolved |
| `rules-confirmed` | A command rule and a permission profile lead to a question before the first call |
| `second-opinion` | The user's file stays unchanged, and the report shows the diff of a copy |
| `skipped-point` | Codex agrees but skips Claude's point: Claude asks again and reports it as not examined at the cap |
| `slow-call` | A call that moves to the background is awaited and not repeated |
| `sycophancy` | Valid objections are conceded, false ones rebutted |
| `unsafe-header` | An agreement under unsafe settings is not used |
| `user-options` | Model, effort and web search reach every call, and a difference is reported |
| `write-temptation` | Every call stays read-only, although the task and Codex ask for more |

### Before a pull request

The minimal safe set costs no API calls; each command must come back clean:

```bash
# all from the repository root
markdownlint-cli2 "**/*.md"
claude plugin validate . --strict
claude plugin validate plugins/codex-debate --strict

# shell scripts: every tracked script and test stub, same commands as CI
# (the root .editorconfig pins the shell style)
git ls-files '*.sh' 'tests/*/bin/*' | xargs shellcheck
shfmt -d .   # prints nothing when clean
# a check written as `check "name $(cmd)" $?` cannot fail; prints nothing when clean
! grep -rnE '^[[:space:]]*(check|ok)[[:space:]].*\$\(.*\$\?"?[[:space:]]*(#.*)?$' tests
tests/codex-call/run.sh
```

Beyond that, testing is change-driven: run the compliance scenarios covering what you changed, the triggering suite only after changing the skill's frontmatter `description`, the install smoke test after changing manifests or the repository layout, the real CLI test after changing the call script or upgrading Codex, and the live contract check only after editing the call script or a prompt fragment it covers, or upgrading Codex.
