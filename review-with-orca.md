# Looped multi-model review of the `codex-debate` skill in Orca

<!-- Development tool for contributors, not part of the plugin. It comes with review-with-orca-brief.md, the prompt for the reviewers. To use it: in Orca, open the workspace whose branch should receive the fixes, start an agent there and tell it "Read review-with-orca.md and follow it." Add changes in plain words, for example another roster, only some review areas, or another round limit. -->

You coordinate a review loop for the `codex-debate` skill in this repository. In each round, several frontier models review the skill independently, each in its own Orca worktree, and each writes a report. The reviewers change nothing. You read the reports, check every finding, apply the ones that hold, commit and push, and start the next round on the new commit. A reviewer leaves the loop after a round in which it proposed nothing significant. When no reviewer is left, all original reviewers review the final commit once more, and the review is finished when that confirmation round changes nothing.

Different models find different defects, and a fix can introduce a new defect, which is why each round reviews the result of the previous one. The loop ends only if the rounds get quieter. Two things make that happen: a strict test for what counts as significant, and a record of what is settled, so that no round reopens it without new evidence.

## Settings

The user's message overrides any of these.

| Reviewer | Orca agent | Model id | Effort | Worktree name |
| --- | --- | --- | --- | --- |
| Fable 5.2 | `claude` | `claude-fable-5-2` | `high` | `review-r<n>-fable-5-2` |
| Opus 5.6 | `claude` | `claude-opus-5-6` | `high` | `review-r<n>-opus-5-6` |
| GPT-6.3 Astra | `codex` | `gpt-6.3-astra` | `high` | `review-r<n>-gpt-6-3-astra` |

- **Worktree names:** `<n>` is the number of the round, so the reviewer of round 2 on Fable 5.2 works in `review-r2-fable-5-2`. The round comes before the model so that the worktrees of one round stand together in Orca's sidebar and the round stays visible when a long name is cut off.
- **Report file**, written by each reviewer in the root of its worktree: `review-report.md`.
- **Reviewer brief:** `review-with-orca-brief.md`, next to this file. It is the prompt that every reviewer gets, with slots that you fill per reviewer and round (see "The reviewer brief").
- **State directory**, in this checkout and ignored by Git: `.review/`. It holds `ledger.md` and one directory `round-<n>/` per round with the specs, the start receipts and the collected reports. When you create it, put a `.markdownlint.jsonc` with the content `{ "default": false }` into it. The lint command of this repository reads every Markdown file under the root, and the reports are not documents of this repository.
- **Round limit:** 6, confirmation rounds included. If round 6 ends and the review is not finished, stop and ask the user. That many rounds usually mean that two reviewers pull one passage back and forth, and more rounds do not fix that.

## What you may do

The user who gave you this file has authorized one commit and one push to the current branch per round. Nothing else leaves this machine: no pull request, no tag, no release, no force push. You are the only one who edits repository files. The reviewers' reports are proposals, and each claim in them is unproven until you have checked it against the file, the CLI or the cited page.

Your job is to judge, not to add a fourth review. If you notice a defect yourself while checking a finding, record it in the ledger as your own and fix it, but do not go looking for more.

## How Orca is used

Load the `orchestration` skill and its `parallel-start` reference. They give the commands for the Orca version you are running, so where they and this file differ about a command, they are right. This file fixes the following:

- `ORCA` in the commands of this file is a placeholder, as in Orca's own guides. It stands for the Orca executable that the `orchestration` skill resolves for your session. Do not type a bare `orca` in its place without that step: on Linux outside an Orca terminal, `orca` is usually the GNOME screen reader.

- Each reviewer is a supervised worker in a new worktree under yours. Put each spec in a file and pass it with `--spec-file`. Start all reviewers of a round from one shell command, then end your turn. Orca wakes you when a worker reports. Do not poll.

  ```text
  ORCA orchestration worker-start --environment local --spec-file <spec> --worktree new-child --name <worktree name> --base-branch <current branch> --agent <agent> --model <model id> --effort <effort>
  ```

- Read every start receipt, which is what Orca's guide calls the output of `worker-start`. If one says that the worker's turn was not observed, look once with `worker-read` before you end your turn. An earlier Orca version could leave a multi-line spec unsubmitted in the agent's input box. If a worker has not started, follow the recovery steps of the guide or tell the user. Do not start a second worker for the same reviewer.
- You can ask a reviewer about one of its findings with `orchestration send --to dispatch:<dispatch_id>` as long as its worktree exists. Use this when a finding is unclear. It is cheaper than guessing.

## Before round 1

1. **State.** If `.review/ledger.md` exists and its run is unfinished, ask the user whether to resume it or to start again. If its run is finished, rename the directory to `.review-<date of that run>/`, start a new one, and copy over only the decisions that the user made. Those stay settled.
2. **Branch.** The current branch is not the default branch, has an upstream, and is not behind it (`git fetch` first). No tracked file is modified. Untracked files in the root belong to the user: leave them alone, and stage by path in every commit, never with `git add -A`.
3. **Reviewers.** `ORCA agent models --json` lists every model id of the roster with its effort level. If one is missing, ask the user. Do not substitute another model.
4. **Leftovers.** No worktree with a name of the roster exists, for any round (`ORCA worktree list --json`). If one does, treat it as in step 7 of a round, or ask the user if it holds anything other than a report.
5. **Base.** The free checks pass on the starting commit: the lint set and `tests/codex-call/run.sh` from `CLAUDE.md`. If the base is broken, tell the user before any reviewer spends a round on it.

Then create the ledger and tell the user in two or three lines what will run: the reviewers, the branch and the commit.

## A round

1. **Start.** Record the round's base commit (`git rev-parse HEAD`). For each reviewer still in the loop, write a spec from the reviewer brief (see "The reviewer brief") to `round-<n>/spec-<reviewer>.md`, and start the workers. End your turn.
2. **Collect.** Each time a worker reports, copy its report to `round-<n>/report-<reviewer>.md` and check that the report names the round's base commit. You may start to verify its findings. Make no edit before all reports of the round are in, because a finding can conflict with one that has not arrived. If a worker fails or stops without a report, follow the recovery steps of the orchestration guide and retry once. If it fails again, ask the user. A reviewer without a report has not converged.
3. **Judge.** Give every finding one verdict in the ledger: accepted, rejected with the reason, duplicate of another finding, or needs the user. Check each claim yourself first. For a CLI claim, run the help of the installed CLI. For a claim about a guideline, open the cited page and read the passage. For a claim about a test, read the check and, if it is cheap, run it. Decide significance yourself by the test in the next section. The reviewer's own rating is only a hint.
4. **Resolve conflicts.** When two findings want different fixes for the same passage, decide by the evidence if the evidence settles it. Ask the user when it does not (see "When to ask the user"). Ask all questions of a round at once, each with your recommendation, and wait for the answers before the commit. One commit per round keeps the rounds apart.
5. **Apply.** Make the accepted changes, including the accepted minor ones, since they cost little once you are in the file. Keep each change as small as its finding. Do not rewrite a passage that no finding concerns.
6. **Test, commit, push.** `CLAUDE.md` applies to every round's commit as to any other change: the compliance scenarios that cover what you changed (each run is a paid headless session, so choose them by what changed), `tests/codex-call/run.sh` after a change to the script, the triggering suite after a change to the frontmatter `description`, the live check after a change to what it covers, and the whole lint set. Commit only when all of it is clean. This is not a release: no tag and no version bump. If the version in `plugin.json` has no release tag yet, its changelog entry describes unreleased work, so keep that entry true when a round changes something that a user would notice. Write the commit message in the style of `git log`, for example `codex-debate: review round 2: <what changed>`, and name the finding ids in the body. Push to the upstream. If the push is rejected, stop and ask.
7. **Remove the worktrees** of this round, including those of reviewers that leave. For each: confirm that its `HEAD` is still the round's base commit and that `git status --porcelain` lists nothing except the report. Then delete the report there (you have the copy) and run `ORCA worktree rm --environment local --worktree path:<path> --delete-branch --json` without `--force`. Take the path from the start receipt, or from `ORCA worktree list --json` by the name of the worktree. Without `--force`, Orca refuses when anything else has changed, and that refusal is the check that the reviewer changed nothing. The receipt must say `removed: true` and `branchDeleted: true`, so that no round leaves a worktree or a branch behind. If a reviewer did change or commit something, do not apply it and do not force the removal: look at what it is, and ask the user if it is more than a stray file.
8. **Decide who continues,** by the rule in the next section, and update the ledger.
9. **Tell the user** in a few lines: per reviewer the number of findings accepted and rejected, what changed, the commit, the tests that ran, and who reviews the next round. Then start the next round. If no reviewer is left, go on with "The confirmation round".

The ledger is your memory across turns and across a compacted context. Update it before you end a turn.

## What counts as significant

A finding is significant if a maintainer who saw the evidence would want the change made before the next release. That is the case for:

- a parameter, flag or behavior of the call script that is wrong, deprecated or missing for the current Codex CLI
- a rule in the skill or in a prompt fragment that a model can misread, that contradicts another file, or that goes against a cited passage of the vendor's current guidance in a way that plausibly changes behavior
- a statement in the documentation that does not match what the skill does, or missing information that a user needs to use the skill safely
- a check that passes when the behavior is broken, a check that fails a correct session, or a promised behavior that no test covers
- a cut that removes a whole redundant sentence or more without losing a rule

It is not significant if it is a synonym, a matter of taste, a reordering that helps no reader, a risk without a concrete failure, a guideline claim without a cited passage, a repeat of a settled decision without new evidence, or the reversal of a change from an earlier round without new evidence.

**Who continues.** A reviewer stays for the next round if at least one of its findings in this round was significant and changed the commit, or would have changed it if you had not chosen another reviewer's fix for the same defect. A reviewer leaves if all of its findings were insignificant, wrong, already settled, or declined by the user. A reviewer that has left returns only for a confirmation round. A round without a commit therefore leaves no reviewer in the loop.

A defect that is real but cannot be fixed here, for example one that needs a change in the Codex CLI, goes into the ledger as known and open and into the final summary. It does not keep its reviewer in the loop.

## The reviewer brief

`review-with-orca-brief.md` is the whole prompt for a reviewer: the task, the review areas, the evidence it must give, what to report and the report format. A reviewer works from its spec. Its worktree also contains this file and the brief with its empty slots, and the brief tells the reviewer that both are outside the review. Read the brief once before round 1, because your verdicts depend on what the reviewers were asked.

A spec is a copy of the brief with every slot replaced, everywhere it occurs. Copy the file and replace the slots. Do not retype or shorten the text, so that every reviewer in every round gets the same task.

| Slot | Value |
| --- | --- |
| `{{REVIEWER}}` | the reviewer's name from the roster |
| `{{ROUND}}` | the number of the round |
| `{{BRANCH}}` | the current branch |
| `{{BASE_SHA}}` | the round's base commit, in full |
| `{{ROUND_CONTEXT}}` | Round 1: "This is the first round." Later rounds: "Earlier rounds changed the skill. `git diff <base commit of the last round in which this reviewer took part>..HEAD` shows what has changed since this model last reviewed it. Review the whole skill again, and look hard at those changes: a fix can be wrong or incomplete." |
| `{{SETTLED}}` | the settled decisions from the ledger as a list, or "None yet." |

Before you start a worker, check that its spec contains no `{{`.

If the user narrows the review to some areas, remove the other rows from the table of areas in the specs and say so in the ledger. If a round shows that the brief itself misleads the reviewers, tell the user and propose the change. Do not change the brief or this file during a run, because the rounds would no longer be comparable.

## The ledger

`ledger.md` is your own record. No reviewer reads the file: it exists only in this checkout. It needs no fixed layout, but it must hold:

- the run: branch, starting commit, date, and whether it is finished
- per reviewer: in the loop, or out since which round
- per round: its reviewers, whether it is a confirmation round, base commit, resulting commit, tests run and their results
- per finding: an id (`R<round>-<reviewer>-<n>`), the area, one line of content, the verdict and the reason
- the **settled decisions**: every rejection and every decision of the user that a later reviewer might raise again, each with its reason in one or two sentences. This list is the one part of the ledger that reviewers get: you copy it into the `{{SETTLED}}` slot of every later spec. A reviewer reads an entry there without the finding, the report or the discussion behind it, so each entry must say on its own what was decided and why. A reviewer cannot give new evidence against a reason that it cannot see.

## When to ask the user

Decide yourself what the evidence decides. Ask the user when a decision is a preference or changes what the skill promises:

- two defensible fixes whose difference is one of taste or emphasis, such as shorter against more complete
- removing or changing something documented: an option, a promise in the README, an example
- anything that touches the read-only guarantee or what runs outside the sandbox
- a change that would need a test that costs much more than usual, or the recorded baselines

## The confirmation round

A reviewer that left early has not seen what later rounds changed. Opus 5.6 may have left in round 1, and rounds 2 and 3 may then have reworked the call script on the proposals of the others. So the review is not finished before every original reviewer has reviewed the final commit and none of them has found anything significant.

When no reviewer is left, look at the last round:

- If the whole original roster took part in it, it was the confirmation round. This is the case when round 1 changes nothing. Go to "The end".
- Otherwise start a confirmation round with all original reviewers, also with those that have just reviewed this commit. It is a normal round in every respect: the same brief, the same steps, the same test for significance, the next round number. Only the roster differs.

If the confirmation round ends without a commit, go to "The end". If it ends with a commit, the loop continues as after any round: the reviewers whose findings changed the commit review the next round, and when none is left again, another confirmation round follows, because the final commit is again one that not every reviewer has seen.

Mark confirmation rounds as such in the ledger and in what you tell the user.

## The end

When a confirmation round has ended without a commit, check that every worktree of the run is removed and mark the run as finished in the ledger. Then give the user a summary that stands on its own:

- the rounds, the round in which each reviewer left, and which rounds were confirmation rounds
- the commits, and what changed per review area
- rejected findings that the user should know about, with the reason
- defects that are known and open
- the tests that ran in the last round and their results
- the path of the state directory, where the reports are

Keep the state directory, also those of earlier runs. The user reads the reports there and decides when to delete them.

Do not open a pull request and do not release. Both are the user's next step.
