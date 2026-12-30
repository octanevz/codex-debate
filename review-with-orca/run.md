# Looped multi-model review of the `codex-debate` skill in Orca

<!-- Development tool for contributors, not part of the plugin. It comes with brief.md, the prompt for the reviewers. To use it: in Orca, open the workspace whose branch should receive the fixes, start an agent there and tell it "Read review-with-orca/run.md and follow it." Add changes in plain words, for example another roster, only some review areas, or another round limit. -->

You coordinate a review of the `codex-debate` skill in this repository. Two frontier models review it independently, each in its own Orca worktree, and each writes a report. The reviewers change nothing. You check every finding and apply the ones that hold.

- **Round 1:** both reviewers do a full review. You apply the accepted findings in one commit.
- **Round 2:** both check only that commit. You apply what holds in one commit, say that no reviewer has seen this last commit, and stop.

If round 1 or round 2 changes nothing, the run ends there.

## Settings

The user's message overrides any of these, except the report file and the state directory: the brief fixes the name of the report, and `.gitignore` covers both.

| Reviewer | Orca agent | Model id | Effort | Worktree name |
| --- | --- | --- | --- | --- |
| Opus 5.6 | `claude` | `claude-opus-5-6` | `high` | `review-r<n>-opus-5-6` |
| GPT-6.3 Astra | `codex` | `gpt-6.3-astra` | `high` | `review-r<n>-gpt-6-3-astra` |

- **Worktree names:** `<n>` is the number of the round. Where this file writes `<reviewer>` in a file name or a finding id, it means the part of that name after the round, such as `opus-5-6`.
- **Report file**, written by each reviewer in the root of its worktree: `review-report.md`.
- **Reviewer brief:** `review-with-orca/brief.md`, next to this file. It is the prompt that every reviewer gets, with slots that you fill per reviewer and round (see "The reviewer brief").
- **State directory**, one per run, in this checkout and ignored by Git: `review-with-orca/runs/<date and time at which the run started>/`, for example `review-with-orca/runs/2026-12-28-2113/`. It holds `ledger.md` and one directory `round-<n>/` per round with the specs, the start receipts and the collected reports. `review-with-orca/runs/` needs a `.markdownlint.jsonc` with the content `{ "default": false }`: create it if it is missing, because the lint command of this repository reads every Markdown file under the root.
- **Round limit:** 2. More rounds only if the user asks for them.

## What you may do

The user who gave you this file has authorized one commit and one push to the current branch per round. Nothing else is published: no pull request, no tag, no release, no force push. You are the only one who edits repository files. The reviewers' reports are proposals, and each claim in them is unproven until you have checked it against the file, the CLI or the cited page.

Your job is to judge, not to add a review of your own. If you notice a defect yourself while checking a finding, record it in the ledger as your own and judge it by the same test, but do not go looking for more.

## How Orca is used

Load the `orchestration` skill and its `parallel-start` reference. Where they and this file differ about a command, they are right. This file fixes the following:

- `ORCA` in the commands of this file stands for the Orca executable that the `orchestration` skill resolves for your session. Do not type a bare `orca` without that step: on Linux it is usually the GNOME screen reader.
- Each reviewer is a supervised worker in a new worktree under yours. Put each spec in a file and pass it with `--spec-file`. Start both reviewers from one shell command, then end your turn. Orca wakes you when a worker reports. Do not poll.

  ```text
  ORCA orchestration worker-start --environment local --spec-file <spec> --task-title "<reviewer>, round <n>" --worktree new-child --name <worktree name> --base-branch <current branch> --agent <agent> --model <model id> --effort <effort>
  ```

- Read every start receipt, the output of `worker-start`. If one says that the worker's turn was not observed, look once with `worker-read` before you end your turn. If a worker has not started, follow the recovery steps of the guide or tell the user. Do not start a second worker for the same reviewer.
- You can ask a reviewer about an unclear finding as long as its worktree exists. Leave the type of the message at its default, because Orca refuses `--type question` for a worker that has finished. If the question brings no answer, judge the finding on the report alone.

  ```text
  ORCA orchestration send --to dispatch:<dispatch_id> --subject '<short title>' --body '<your question>'
  ```

## Before round 1

1. **State.** The last run is the newest directory in `review-with-orca/runs/`. If its ledger says that the run is unfinished, ask the user whether to resume it (see "Resuming a run") or to start again.
2. **Branch.** The current branch is not the default branch. Its upstream is the branch of the same name on the remote, and after `git fetch <remote> refs/heads/<branch>` it is at the same commit as `FETCH_HEAD`, so that the push of a round publishes that round's commit and nothing else. No tracked file is modified. If one of these fails, tell the user what differs and stop. Untracked files in the root belong to the user: leave them alone, and stage by path in every commit, never with `git add -A`.
3. **Reviewers.** `ORCA agent models --environment local --json` lists every model id of the roster with its effort level. If one is missing, ask the user. Do not substitute another model.
4. **Leftovers.** `ORCA worktree ps --environment local --json` shows no worktree of this repository with a name of the roster. If there is one, ask the user: another review can use the same names.
5. **Base.** The free checks pass on the starting commit: the lint set and `tests/codex-call/run.sh` from `CLAUDE.md`. If they do not, tell the user before a reviewer spends a round on it.
6. **Skill link.** `~/.claude/skills/codex-debate` resolves to `plugins/codex-debate/skills/codex-debate` in this checkout. Otherwise the scenarios and the triggering suite would test another checkout: tell the user now. Rounds that need neither can still run.

Then create the state directory of this run, never one that exists, and the new ledger in it, and copy the settled decisions of the last run into it. Then bring the copy up to date, because decisions also change outside a run: `git log -p --since='<start of the last run>'` shows the commits since then, and those that the last ledger does not list were made outside it. Correct or drop every entry that no longer holds, and add the decisions that those commits made, each with its reason. Tell the user in two or three lines what will run: the reviewers, the branch and the commit. Name the entries that you changed.

## Resuming a run

Read the ledger and the start receipts of the last round. Compare the branch, `HEAD`, modified files, the workers (`ORCA orchestration worker-list --environment local --run <run_id>`) and the worktrees with them, and tell the user what you found. Then go on at the first action that is not done: keep edits that you have checked against the accepted findings, and do not repeat a commit or a push. Do not start a second worker for a reviewer. If something does not fit or stays uncertain, ask the user.

## A round

1. **Start.** Check that the branch is the one of the run and that `HEAD` is the starting commit or, in round 2, the commit of round 1. If not, ask the user. Record it as the round's base commit. For each reviewer, write a spec from the brief to `round-<n>/spec-<reviewer>.md`, and start the workers. Record in the ledger the Run id and, for each reviewer, the Task id, the dispatch id, and the path and branch of its worktree. End your turn.
2. **Collect.** Each time a worker reports, copy its report to `round-<n>/report-<reviewer>.md` and check that it is usable: it names the round's base commit, and it ends with the line `FINDINGS: <number>`, where the number is the count of its findings. In round 1 it covers every area of its spec with a finding or with a line under "Checked and found sound". In round 2 it is complete if it covers the changes of round 1. If an area could not be checked, put the gap to the user with the questions of step 4. Make no edit before all reports of the round are in, because findings can conflict. If a report is not usable:
   - **It names another commit:** look at the `HEAD` of the worktree. If that is not the base commit either, do not judge the report and ask the user.
   - **The worker failed or stopped:** do not judge its report. Follow the recovery steps of the orchestration guide: a worker that Orca calls lost can still be running. Retry at most once, with `--retry-of`, and only if the cause has changed. Before that, save the old report and delete it from the worktree. If it fails again, ask the user.
   - **The worker reported success, but its report is missing or incomplete:** ask the reviewer for the missing part (see "How Orca is used").
3. **Judge.** Give every finding one verdict in the ledger: accepted, rejected with the reason, duplicate of another finding, known and open, or needs the user. Use the test for a finding (see "Which findings to apply"). Check each claim yourself first: run the help of the installed CLI, read the cited release notes, source or page, read the check that a finding is about and, if it is cheap, run it.
4. **Resolve conflicts.** When two findings want different fixes for the same passage, decide by the evidence. Ask the user when it does not settle the matter (see "When to ask the user"). Ask all questions of a round at once, each with your recommendation, and wait for the answers before the commit.
5. **Apply.** First check that nothing has moved: the branch is the one of the run, `HEAD` is the round's base commit, and no tracked file is modified. If one of these fails, stop and ask the user. If nothing was accepted, skip the rest of this step and step 6. Otherwise make the accepted changes. Fix the case that was found, keep each change as small as its finding, and do not rewrite a passage that no finding concerns.
6. **Test, commit, push.**
   - **Test** what you changed, as `CLAUDE.md` describes: the scenarios that cover the change (each run is a paid session), `tests/codex-call/run.sh` and `tests/codex-cli/run.sh` after a change to the script, the triggering suite after a change to the frontmatter `description`, the live check after a change to what it covers, the install smoke test after a change to the manifests or the layout, and always the whole lint set. Stage new files before the lint set, because the shell lint takes its file list from Git. Every new check must fail without the fix, and a sentence that you write must claim no more than you have tested.
   - **Commit** only when all of it is clean. Check again that the branch and `HEAD` are unchanged, and read the staged diff: it holds this round's changes and nothing else. No tag and no version bump. If the version in `plugin.json` has no release tag yet, keep its changelog entry true. Write the message in the style of `git log`, for example `codex-debate: review round 2: <what changed>`, and name the finding ids in the body.
   - **Push** to the upstream that the ledger records, after a fetch as in step 2 of "Before round 1" shows that it is still at the round's base commit. If it is not, or if the fetch or the push fails, stop and ask the user.
7. **Remove the worktrees** of this round. For each, confirm that it is on its recorded branch, that its `HEAD` is the round's base commit and that `git status --porcelain --ignored` lists nothing except the report. Find its row in `ORCA worktree ps --environment local --json` by its path and take the row's `address`; do not build a selector yourself. If the row shows another agent at work, ask the user. Then delete the report there (you have the copy) and run `ORCA worktree rm --environment <address.environment> --worktree <address.worktree> --delete-branch --json`, never with `--force`. The receipt must say `branchDeleted: true`. If a reviewer changed or committed something, do not apply it: look at what it is, and ask the user if it is more than a stray file. Ask also if there is no `address` or if Orca refuses.
8. **Tell the user** in a few lines: per reviewer the number of findings accepted and rejected, what changed, the commit, and the tests that ran. After round 1, start round 2 if there was a commit. Otherwise go on with "The end".

The ledger is your memory across turns and across a compacted context. Update it before you end a turn.

## Which findings to apply

The test is in `review-with-orca/brief.md`, under "What to report". It holds for your verdicts as for the reports. A reviewer's reason to apply a finding is only a hint: decide yourself.

A real defect that cannot be fixed here, for example one that needs a change in the Codex CLI, goes into the ledger as known and open and into the final summary.

**New scenarios.** A new scenario needs the user's yes, and a trial in which it fails when only its rule is removed. It must cover a failure seen in real use, a safety rule or a common use.

## The reviewer brief

`review-with-orca/brief.md` is the whole prompt for a reviewer. Read it once before round 1, because your verdicts depend on what the reviewers were asked.

A spec is a copy of the brief with every slot replaced, everywhere it occurs. Copy the file and replace the slots. Do not retype or shorten the text, so that every reviewer gets the same task.

| Slot | Value |
| --- | --- |
| `{{REVIEWER}}` | the reviewer's name from the roster |
| `{{ROUND}}` | the number of the round |
| `{{BRANCH}}` | the current branch |
| `{{BASE_SHA}}` | the round's base commit, in full |
| `{{ROUND_CONTEXT}}` | Round 1: "This round is a full review: cover every area of this brief." Round 2: "This round checks only the changes of round 1: `git diff <base commit of round 1>..HEAD`. Look for wrong or incomplete fixes and for growth without need. Your report need not cover every area, only these changes." |
| `{{SETTLED}}` | the settled decisions from the ledger as a list, or "None yet." |

Before you start a worker, check that its spec contains none of the six slot names. A search for `{{` alone is not enough, because a settled decision can quote a slot of the skill's own prompt fragments.

If the user narrows the review to some areas, remove the other rows from the table of areas in the specs, add this sentence below the table, and say so in the ledger: "This review is limited to the areas above. That also holds for 'Other' and for the evidence you gather." If a round shows that the brief itself misleads the reviewers, propose a change to the user, but do not change the brief or this file during a run.

## The ledger

`ledger.md` is your own record. No reviewer reads the file: it exists only in this checkout. It needs no fixed layout, but it must hold:

- the run: branch, its upstream (remote and branch), starting commit, date and time of its start, the roster, every setting or scope that the user changed, the results of "Before round 1", and whether it is finished
- per round: the step it has reached, the Orca Run id, per reviewer the path and branch of the worktree and, for the start and every retry, the Task id, the dispatch id and the outcome, base commit, resulting commit and whether it is pushed, tests run and their results
- per finding: an id (`R<round>-<reviewer>-<n>`), the area, one line of content, the verdict and the reason
- the **settled decisions**: every rejection, every decision of the user and every accepted change that a later reviewer might raise again or reverse. You copy this list into the `{{SETTLED}}` slot. A reviewer reads an entry without the discussion behind it, so each entry must say on its own, in one or two sentences, what was decided and why.

## When to ask the user

Decide yourself what the evidence decides. Ask the user when a decision is a preference or changes what the skill promises:

- two defensible fixes whose difference is one of taste or emphasis
- removing or changing something documented: an option, a promise in the README, an example
- anything that touches the read-only guarantee or what runs outside the sandbox
- a new scenario, or a change that would need a test that costs much more than usual

## The end

Check that the branch is still the one of the run, that no tracked file is modified, that `HEAD` is the last commit of the run, and that every worktree of the run is removed. If something does not fit, tell the user and ask. Mark the run as finished in the ledger. Then give the user a summary that stands on its own:

- the commits, and what changed per review area
- if round 2 made a commit: that no reviewer has seen it
- rejected findings that the user should know about, with the reason
- defects that are known and open, and findings that the user declined
- the checks that ran on the final commit and their results
- the path of the state directory, where the reports are

Keep the state directory, also those of earlier runs. The user decides when to delete them.

Do not open a pull request and do not release. Both are the user's next step.
