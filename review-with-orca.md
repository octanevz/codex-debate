# Looped multi-model review of the `codex-debate` skill in Orca

<!-- Development tool for contributors, not part of the plugin. It comes with review-with-orca-brief.md, the prompt for the reviewers. To use it: in Orca, open the workspace whose branch should receive the fixes, start an agent there and tell it "Read review-with-orca.md and follow it." Add changes in plain words, for example another roster, only some review areas, or another round limit. -->

You coordinate a review loop for the `codex-debate` skill in this repository. In each round, several frontier models review the skill independently, each in its own Orca worktree, and each writes a report. The reviewers change nothing. You read the reports, check every finding, apply the ones that hold, commit and push, and start the next round on the new commit. A reviewer stays in the loop while it finds significant defects that the round fixes, also when the fix follows another reviewer's proposal. When no reviewer is left, all original reviewers review the final commit, and the review is finished when a round of all of them changes nothing, or when the user ends it because such a round found only minor defects.

Different models find different defects, and a fix can introduce a new defect, which is why each round reviews the result of the previous one. The loop ends only if the rounds get quieter. Two things make that happen: a strict test for what counts as significant, and a record of what is settled, so that no round reopens it without new evidence. The test for significance decides who stays in the loop. It does not end the run by itself: every commit, also one that holds only minor fixes, is followed by another round, unless the user decides otherwise after a confirmation round (see "The confirmation round").

## Settings

The user's message overrides any of these, except the report file and the state directory: the brief fixes the name of the report, and `.gitignore` covers both.

| Reviewer | Orca agent | Model id | Effort | Worktree name |
| --- | --- | --- | --- | --- |
| Fable 5.2 | `claude` | `claude-fable-5-2` | `high` | `review-r<n>-fable-5-2` |
| Opus 5.6 | `claude` | `claude-opus-5-6` | `high` | `review-r<n>-opus-5-6` |
| GPT-6.3 Astra | `codex` | `gpt-6.3-astra` | `high` | `review-r<n>-gpt-6-3-astra` |

- **Worktree names:** `<n>` is the number of the round, so the reviewer of round 2 on Fable 5.2 works in `review-r2-fable-5-2`. The round comes before the model so that the worktrees of one round stand together in Orca's sidebar and the round stays visible when a long name is cut off. Where this file writes `<reviewer>` in a file name or a finding id, it means the part of that name after the round, such as `fable-5-2`.
- **Report file**, written by each reviewer in the root of its worktree: `review-report.md`.
- **Reviewer brief:** `review-with-orca-brief.md`, next to this file. It is the prompt that every reviewer gets, with slots that you fill per reviewer and round (see "The reviewer brief").
- **State directory**, in this checkout and ignored by Git: `.review/`. It holds `ledger.md` and one directory `round-<n>/` per round with the specs, the start receipts and the collected reports. When you create it, put a `.markdownlint.jsonc` with the content `{ "default": false }` into it. The lint command of this repository reads every Markdown file under the root, and the reports are not documents of this repository.
- **Round limit:** 6, confirmation rounds included. If round 6 ends and the review is not finished, stop and ask the user. That many rounds usually mean that two reviewers pull one passage back and forth, and more rounds do not fix that.

## What you may do

The user who gave you this file has authorized one commit and one push to the current branch per round. Nothing else is published: no pull request, no tag, no release, no force push. You are the only one who edits repository files. The reviewers' reports are proposals, and each claim in them is unproven until you have checked it against the file, the CLI or the cited page.

Your job is to judge, not to add a fourth review. If you notice a defect yourself while checking a finding, record it in the ledger as your own and fix it, but do not go looking for more. The one exception is the rest of a class of which a finding shows one case (step 5 of a round).

## How Orca is used

Load the `orchestration` skill and its `parallel-start` reference. They give the commands for the Orca version you are running, so where they and this file differ about a command, they are right. This file fixes the following:

- `ORCA` in the commands of this file is a placeholder, as in Orca's own guides. It stands for the Orca executable that the `orchestration` skill resolves for your session. Do not type a bare `orca` in its place without that step: on Linux outside an Orca terminal, `orca` is usually the GNOME screen reader.

- Each reviewer is a supervised worker in a new worktree under yours. Put each spec in a file and pass it with `--spec-file`. Start the reviewers of a round in groups of at most four, each group from one shell command, and the next group when the starts of the group before have returned. Then end your turn. Orca wakes you when a worker reports. Do not poll.

  ```text
  ORCA orchestration worker-start --environment local --spec-file <spec> --task-title "<reviewer>, round <n>" --worktree new-child --name <worktree name> --base-branch <current branch> --agent <agent> --model <model id> --effort <effort>
  ```

  The title tells the workers of a round apart. Without it, Orca takes the first line of the spec, which is the same for all of them.

- Read every start receipt, which is what Orca's guide calls the output of `worker-start`. If one says that the worker's turn was not observed, look once with `worker-read` before you end your turn. An earlier Orca version could leave a multi-line spec unsubmitted in the agent's input box. If a worker has not started, follow the recovery steps of the guide or tell the user. Do not start a second worker for the same reviewer. The retry of a failed worker in step 2 of a round is not a second worker: it continues the same Task.
- You can ask a reviewer about one of its findings as long as its worktree exists. Use this when a finding is unclear. It is cheaper than guessing. Leave the type of the message at its default, because Orca refuses `--type question` for a worker that has finished. Such a question is not a new attempt at the review. If it fails or brings no answer, the report that you have stays valid: judge the finding on the report alone.

  ```text
  ORCA orchestration send --to dispatch:<dispatch_id> --subject '<short title>' --body '<your question>'
  ```

## Before round 1

1. **State.** If `.review/ledger.md` exists and its run is unfinished, ask the user whether to resume it or to start again. To resume, follow "Resuming a run" instead of the steps below. If its run is finished, or the user wants to start again, the old state is archived, but only at the end of this list (see below it).
2. **Branch.** The current branch is not the default branch. Its upstream is the branch of the same name on the remote, and after `git fetch <remote> refs/heads/<branch>` the two are at the same commit, so that the push of a round publishes that round's commit and nothing else. Fetch the branch by its full ref and compare with `FETCH_HEAD`: this fetch fails when the branch is gone on the remote, which a plain `git fetch` does not show. No tracked file is modified. If one of these fails, tell the user what differs and stop. The user decides, for example, whether commits that are not pushed yet may go out with the first round. Untracked files in the root belong to the user: leave them alone, and stage by path in every commit, never with `git add -A`.
3. **Reviewers.** `ORCA agent models --environment local --json` lists every model id of the roster with its effort level. If one is missing, ask the user. Do not substitute another model.
4. **Leftovers.** No worktree with a name of the roster exists in this repository, for any round. Look with `ORCA worktree ps --environment local --json`, as the `orca-cli` guide describes: if the listing says `truncated: true`, complete it with `--limit`, and consider only the rows of this repository. A name alone proves neither that a worktree is yours nor that nothing runs in it. A second review in another workspace of this repository uses the same names. Remove a leftover only if all of this is true now: it is a child of your workspace, a ledger in this checkout (also an archived one) records its dispatch and its base commit, its report is saved in a state directory or it has none, and no worker is live in it. For that, read `ORCA orchestration worker-list --environment local --run <run_id>` with the Run id from that ledger, every page of it, and treat a missing worker or a liveness of `unverifiable` as uncertain. Its row must also show no live terminal and no agent at work. Then follow step 7 of a round. If anything is uncertain, ask the user.
5. **Base.** The free checks pass on the starting commit: the lint set and `tests/codex-call/run.sh` from `CLAUDE.md`. If the base is broken, tell the user before any reviewer spends a round on it.
6. **Skill link.** The compliance scenarios and the triggering suite load the skill through the link `~/.claude/skills/codex-debate` (see `CONTRIBUTING.md`), and neither checks where it points. Check that it resolves to `plugins/codex-debate/skills/codex-debate` in this checkout. If it does not, for example because your workspace is a linked worktree, those suites would test another checkout: tell the user now. Rounds that need neither suite can still run.

When the list is done and nothing in it has stopped you, archive an old state directory: rename it to `.review-<date and time at which that run started>/`, and never onto a directory that exists. Then create the new ledger and copy into it only the decisions that the user made in the old run. Those stay settled. Tell the user in two or three lines what will run: the reviewers, the branch and the commit.

## Resuming a run

A resumed run continues from its ledger and skips "Before round 1". Before you continue, compare four things and tell the user what you found:

1. **Ledger.** Read the roster, the scope, the settled decisions, and the last round with the step that it reached. Read also the start receipts in that round's directory, and add to the ledger what a receipt shows and the ledger lacks: a start can have been interrupted before it was recorded. If a receipt is missing or cut off, the outcome of that start is unknown: follow the `parallel-start` reference for that case before anything else, and add the workers that it confirms to the ledger. If the Run id or the state of a worker stays uncertain, ask the user. If no round has started, begin with round 1.
2. **Branch.** The branch is the one of the run. `HEAD` is the last round's resulting commit, or its base commit if that round has not committed. A modified tracked file or a commit that is not pushed means that step 5 or step 6 of a round was interrupted: compare the changes with the accepted findings in the ledger and continue from there. Ask the user about any change that the ledger does not explain.
3. **Workers.** `ORCA orchestration worker-list --environment local --run <run_id>`, with the Run id from the ledger, shows the workers of the last round. Read every page of it and compare it with the dispatch ids in the ledger. A worker that is missing there, or whose liveness is `unverifiable`, is unresolved: ask the user. For each reviewer, take the latest attempt at the review that the ledger or the listing shows. A question about a finding is not one. If the attempt has finished, copy its report unless the state directory holds it, and check it as in step 2 of a round unless the ledger records it as usable. Treat a failed worker as in that step, and do not retry a failure that a later attempt has replaced.
4. **Worktrees.** The worktrees that the ledger records for the last round are not leftovers. Every other worktree with a name of the roster is one (step 4 of "Before round 1").

Then resume at the first action that is not done within the step that was interrupted. Do not repeat the whole step:

- In step 1, compare the start receipts with the ledger and start only a reviewer that has no worker.
- In step 5, keep the edits that you have verified against the accepted findings and make only the changes that are still missing.
- In step 6, if the round's commit exists, do not commit again. Check it against the accepted findings and the recorded tests. Then fetch the upstream as in step 2 of "Before round 1" and check that it is still the remote and the branch that the ledger records for this run. If the upstream already contains the round's commit, record the push as done. If it is still at the round's base commit, push the commit. In every other case, also when the fetch fails, stop and ask the user.

Stop and ask the user if you cannot bring any of this into agreement.

You may be a new chat that did not start these workers. Orca may then not wake you when one of them reports, and it can refuse your `send` to a finished one with `consumer_fenced`. Tell the user and ask how to go on. Do not poll, and do not start a second worker for the same reviewer.

## A round

1. **Start.** Check that the branch is the one of the run and that `HEAD` is the commit on which the round before ended, or the starting commit in round 1. If not, stop and ask the user. Record that commit as the round's base commit. For each reviewer still in the loop, write a spec from the reviewer brief (see "The reviewer brief") to `round-<n>/spec-<reviewer>.md`, and start the workers. Record in the ledger the Run id and, for each reviewer, the Task id and the dispatch id from its receipt, and the path and the branch of its worktree (`git -C <path> branch --show-current`). End your turn.
2. **Collect.** Each time a worker reports, copy its report to `round-<n>/report-<reviewer>.md` and check that it is usable: it names the round's base commit, it covers every area of its spec with a finding or with a line under "Checked and found sound", and it ends with the line `SIGNIFICANT FINDINGS: <number>`, where the number is the count of its findings that are rated significant. A report without findings and with the count 0 is complete if it covers every area. A line that says that an area could not be checked, and why, covers the area but leaves a gap: put the gap to the user with the questions of step 4. Keep a report that is not usable under another name, such as `report-<reviewer>-rejected-1.md`, so that `report-<reviewer>.md` is always the one you judge, and record in the ledger every retry and follow-up with its ids and its outcome, and each report that you found usable. You may start to verify its findings. Make no edit before all reports of the round are in, because a finding can conflict with one that has not arrived. A reviewer without a usable report has not converged. What you do then depends on the case:
   - **The report names another commit,** whatever the worker reported. This case comes first. Look at the `HEAD` of the worktree. If it is the base commit, only the report is wrong: go on with the case below that fits what the worker reported. If it is another commit, do not judge the report and ask the user, because the worktree was created from the wrong base and a retry in it repeats the mismatch.
   - **The worker failed or stopped,** whether or not it left a report. Do not judge a report of a failed attempt. Follow the recovery steps of the orchestration guide first: a worker that Orca calls lost can still be running. Retry at most once, with `--retry-of` as the guide describes, and only if the cause has changed. Immediately before the retry, save the failed attempt's report if there is one and delete it from the worktree, so that the retry has to write its own. If it fails again, ask the user.
   - **The worker reported success, but its report is missing or incomplete.** `--retry-of` does not apply, because the Task is complete. Send the reviewer a request for the missing part (see "How Orca is used"), wait for its follow-up report and check the report again.
3. **Judge.** Give every finding one verdict in the ledger: accepted, rejected with the reason, duplicate of another finding, known and open (see the next section), or needs the user. "Needs the user" is not a final verdict: before the round ends, the user's answer turns it into accepted or declined by the user. Check each claim yourself first. For a CLI claim, run the help of the installed CLI. For a claim about a newer release, read the cited release notes or source. For a claim about a guideline, open the cited page and read the passage. For a claim about a test, read the check and, if it is cheap, run it. Decide significance yourself by the test in the next section. The reviewer's own rating is only a hint.
4. **Resolve conflicts.** When two findings want different fixes for the same passage, decide by the evidence if the evidence settles it. Ask the user when it does not (see "When to ask the user"). Ask all questions of a round at once, each with your recommendation, and wait for the answers before the commit. One commit per round keeps the rounds apart.
5. **Apply.** First check that nothing has moved while the reviewers worked and the user answered: the branch is the one of the run, `HEAD` is the round's base commit, and no tracked file is modified. If one of these fails, stop and ask the user. Make this check also when nothing was accepted. In that case skip the rest of this step and step 6, and record in the ledger that the round ends on its base commit. Otherwise make the accepted changes, including the accepted minor ones, since they cost little once you are in the file. If a finding is one case of a wider class, such as one Git setting of many that change a diff, check the rest of the class before you fix it, and fix the cases that you can reproduce, as findings of your own. Otherwise each round finds the next case. Keep each change as small as its finding. Do not rewrite a passage that no finding concerns.
6. **Test, commit, push.** `CLAUDE.md` applies to every round's commit as to any other change: the compliance scenarios that cover what you changed (each run is a paid headless session, so choose them by what changed), `tests/codex-call/run.sh` after a change to the script or to a Git command of the binding protocol, `tests/codex-cli/run.sh` after a change to the script, the triggering suite after a change to the frontmatter `description`, the live check after a change to what it covers, the install smoke test after a change to the manifests or the layout, and the whole lint set. Test your own fixes as hard as the reviewers test the skill, because a fix that is wrong or incomplete costs a further round: every new check must fail without the fix, a changed command must also run on the oldest systems that `CONTRIBUTING.md` names (their images hold no Git, so install it there to test a Git command), and a sentence that you write, also in the changelog, must claim no more than you have tested. Before a run of the compliance scenarios or the triggering suite, the skill link must point into this checkout (step 6 of "Before round 1"). If it does not, stop and ask. Stage the paths of this round's changes, new files included, before you run the lint set, because the shell lint takes its file list from Git. Commit only when all of it is clean. Immediately before the commit, check again that the branch is the one of the run and that `HEAD` is the round's base commit, and read the staged diff: it holds this round's changes and nothing else. This is not a release: no tag and no version bump. If the version in `plugin.json` has no release tag yet, its changelog entry describes unreleased work, so keep that entry true when a round changes something that a user would notice. Write the commit message in the style of `git log`, for example `codex-debate: review round 2: <what changed>`, and name the finding ids in the body. Before you push, fetch the upstream as in step 2 of "Before round 1" and check that it is still the remote and the branch that the ledger records for this run and that it is still at the round's base commit. If not, or if the fetch fails, stop and ask the user. Otherwise push the round's commit to that upstream. If the push is rejected, stop and ask.
7. **Remove the worktrees** of this round, including those of reviewers that leave. For each: confirm that it is still on the branch that the ledger records for it, that its `HEAD` is still the round's base commit and that `git status --porcelain --ignored` lists nothing except the report. Git ignores the report, so it appears there as ignored (`!!`), and the plain status would hide it together with any other ignored file. Then find the row of the worktree in `ORCA worktree ps --environment local --json` by its path, in a complete listing as in step 4 of "Before round 1", and copy the row's `address`, as the `orca-cli` guide describes. Do not build a selector yourself. If the row has no `address`, change nothing in the worktree and ask the user. If the row shows an agent other than the reviewer's that is at work, for example one that the user started there, ask the user before the removal, because the removal stops it. Only then delete the report there (you have the copy) and run `ORCA worktree rm --environment <address.environment> --worktree <address.worktree> --delete-branch --json` without `--force`. Without `--force`, Orca refuses when a tracked or an untracked file has changed. That refusal is a second check that the reviewer changed nothing, but it does not see ignored files. The receipt must confirm the removal and say `branchDeleted: true`, so that no round leaves a worktree or a branch behind. If it says something else, such as another `branchDeleteOutcome`, or if Orca refuses after it has stopped the sessions, record in the ledger what is left and ask the user before "The end". If a reviewer did change or commit something, do not apply it and do not force the removal: look at what it is, and ask the user if it is more than a stray file.
8. **Decide who continues,** by the rule in the next section, and update the ledger.
9. **Tell the user** in a few lines: per reviewer the number of findings accepted and rejected, what changed, the commit, the tests that ran, and who reviews the next round. Then start the next round, or go on with "The confirmation round" if no reviewer is left. Before you start a round of either kind, check the round limit in "Settings".

The ledger is your memory across turns and across a compacted context. Update it before you end a turn.

## What counts as significant

A finding is significant if a maintainer who saw the evidence would want the change made before the next release. That is the case for:

- a parameter, flag or behavior of the call script that is wrong, deprecated or missing for the installed Codex CLI or for the latest released one
- a rule in the skill or in a prompt fragment that a model can misread, that contradicts another file, or that goes against a cited passage of the vendor's current guidance in a way that plausibly changes behavior
- a statement in the documentation that does not match what the skill does, or missing information that a user needs to use the skill safely
- a check that passes when the behavior is broken, a check that fails a correct session, or a promised behavior that no test covers
- a cut that removes a whole redundant sentence or more without losing a rule

It is not significant if it is a synonym, a matter of taste, a reordering that helps no reader, a risk without a concrete failure, a guideline claim without a cited passage, a repeat of a settled decision without new evidence, or the reversal of a change from an earlier round without new evidence. Reject a finding of the last three kinds. Do not accept it as minor: without the cited passage or the new evidence it is not applied at all.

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
| `{{ROUND_CONTEXT}}` | Round 1: "This is the first round." A later round on a commit that this reviewer has not reviewed: "Earlier rounds changed the skill. `git diff <base commit of the last round in which this reviewer took part>..HEAD` shows what has changed since this model last reviewed it. Review all areas of this brief again, and look hard at those changes: a fix can be wrong or incomplete." A later round on the commit that this reviewer reviewed last: "Nothing has changed since this model last reviewed this commit. This round confirms the result. Review all areas of this brief again, independently of the earlier report." |
| `{{SETTLED}}` | the settled decisions from the ledger as a list, or "None yet." |

Before you start a worker, check that its spec contains none of the six slot names. A search for `{{` alone is not enough, because a settled decision can quote a slot of the skill's own prompt fragments, such as `{{SUBJECT}}`.

If the user narrows the review to some areas, remove the other rows from the table of areas in the specs, add this sentence below the table, and say so in the ledger: "This review is limited to the areas above. That also holds for 'Other' and for the evidence you gather." If a round shows that the brief itself misleads the reviewers, tell the user and propose the change. Do not change the brief or this file during a run, because the rounds would no longer be comparable.

## The ledger

`ledger.md` is your own record. No reviewer reads the file: it exists only in this checkout. It needs no fixed layout, but it must hold:

- the run: branch, its upstream (remote and branch), starting commit, date and time of its start, the original roster, the round limit and every other setting that the user changed, the scope if the user narrowed it, the checks of "Before round 1" with their results, and whether it is finished
- per reviewer: in the loop, or out since which round
- per round: its reviewers, whether it is a confirmation round, the step it has reached, the Orca Run id, per reviewer the path and the branch of the worktree and, for the start and for every retry and follow-up, the Task id, the dispatch id and the outcome, base commit, resulting commit and whether it is pushed, tests run and their results
- per finding: an id (`R<round>-<reviewer>-<n>`), the area, one line of content, the verdict, your own rating as significant or minor, and the reason
- the **settled decisions**: every rejection, every decision of the user and every accepted change that a later reviewer might raise again or reverse, each with its reason in one or two sentences. This list is the one part of the ledger that reviewers get: you copy it into the `{{SETTLED}}` slot of every later spec. A reviewer reads an entry there without the finding, the report or the discussion behind it, so each entry must say on its own what was decided and why. A reviewer cannot give new evidence against a reason that it cannot see.

## When to ask the user

Decide yourself what the evidence decides. Ask the user when a decision is a preference or changes what the skill promises:

- two defensible fixes whose difference is one of taste or emphasis, such as shorter against more complete
- removing or changing something documented: an option, a promise in the README, an example
- anything that touches the read-only guarantee or what runs outside the sandbox
- a change that would need a test that costs much more than usual, or the recorded baselines
- whether to go on after a confirmation round that found only minor defects (see "The confirmation round")

## The confirmation round

A reviewer that left early has not seen what later rounds changed. Opus 5.6 may have left in round 1, and rounds 2 and 3 may then have reworked the call script on the proposals of the others. So the review is not finished before every original reviewer has reviewed the final commit in one round and that round has led to no commit. This holds for every commit, also for one that holds only minor fixes or a fix of your own. A significant finding that is known and open, or that the user declined, does not keep the run open. It goes into the summary.

When no reviewer is left, look at the last round:

- If the whole original roster took part in it and it ended without a commit, it was the confirmation round. This is the case when round 1 changes nothing. Go to "The end".
- Otherwise start a confirmation round with all original reviewers, also with those that reviewed in the last round. It is a normal round in every respect: the same brief, the same steps, the same test for significance, the next round number. Only the roster differs.

If a confirmation round leads to accepted findings and all of them are minor by your own rating, ask the user before you edit anything. List the findings, name those that their reviewer rated significant, and offer three ways to go on:

- **Stop:** nothing is changed. The findings count as declined by the user and go into the summary.
- **Fix and stop:** the fixes are this round's commit, tested as in step 6 of a round, and no reviewer sees them.
- **Fix and go on:** the round continues as any other, and another confirmation round follows.

Give a recommendation. A confirmation round with only minor findings does not prove that no significant defect is left: in an earlier run, three of the four rounds after such a round found one.

Mark confirmation rounds as such in the ledger and in what you tell the user.

## The end

When a confirmation round has ended without a commit, or the user has chosen "Fix and stop", check that the branch is still the one of the run, that no tracked file is modified and that `HEAD` is the commit that this round reviewed or, after "Fix and stop", the commit that it made. If one of these fails, the final state is not reviewed: tell the user and ask. Check also that every worktree of the run is removed, and mark the run as finished in the ledger. Then give the user a summary that stands on its own:

- the rounds, the round in which each reviewer left, and which rounds were confirmation rounds
- the commits, and what changed per review area
- rejected findings that the user should know about, with the reason
- defects that are known and open, and findings that the user declined
- after "Fix and stop": that no reviewer has seen the last commit
- the checks that ran on the final commit and their results, from the round that made it, or from "Before round 1" if no round committed
- the path of the state directory, where the reports are

Keep the state directory, also those of earlier runs. The user reads the reports there and decides when to delete them.

Do not open a pull request and do not release. Both are the user's next step.
