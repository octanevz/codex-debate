# Technical examples for `codex-debate`

Copy a request and swap in your own paths. Unless the "Selects" column says otherwise, a debate runs in `auto` mode and has at most 5 rounds. The README explains the [options](../README.md#options) and the [debate shapes](../README.md#debate-shapes). For other subjects, see the [non-technical examples](examples-non-technical.md).

A position file is a new file that Claude writes during the debate; your existing files stay unchanged. The last column assumes that both sides agree. If they don't, the report lists the open points, and edits already made stay in place.

## Designs and decisions

| You say | Selects | You get |
| --- | --- | --- |
| ``Debate `specs/auth-design.md` with Codex until you agree`` | defaults | The spec, changed with the agreed revisions |
| ``Debate `docs/orders-api.md` with Codex until you agree, and let me steer each round`` | `interactive` | The API design, changed only with rulings you approved |
| ``Ask Codex for a second opinion on `docs/architecture.md` `` | defaults | Objections, rulings and a proposed revision as a diff; the file stays unchanged |
| ``Have Codex interrogate `docs/data-retention.md`: attack it with the questions it fails to answer, and debate the gaps until you agree`` | Socratic interrogation | The document, changed with the agreed answers, and a list of the questions still open |
| `Work out a migration plan from REST to gRPC with Codex; save it in a new file and leave existing files unchanged` | defaults | The agreed plan in a position file |
| `Interactive, max 3 rounds, effort xhigh: debate my caching strategy with Codex` | `interactive`, 3 rounds, Codex effort | The agreed strategy in a position file |
| `We decided to adopt event sourcing for the order service. Have Codex play devil's advocate; you defend the decision. Debate to a joint verdict with the remaining risks` | devil's advocate | A joint verdict with the remaining risks in a position file |

## Code and operations

| You say | Selects | You get |
| --- | --- | --- |
| `Have Codex explore this repo and challenge our service boundaries` | defaults | A position file, based on claims that Codex backs with `file:line`; no code is changed |
| ``Debate `docs/dependency-upgrades.md` with Codex, with live web search, until you agree`` | live web search | The plan, changed with the agreed revisions; Codex gives a URL for every fact from the web |
| ``Assess `docs/incident-runbook.md` yourself first and write down your findings, then have Codex attack your assessment, debating to agreement; check in with me each round`` | `interactive`, pre-registered assessment | The agreed assessment in a position file; the runbook stays unchanged |
| ``You and Codex both review `src/billing/` for defects independently; lock in your findings blind, then cross-attack to one joint list and save it in a new file`` | blind cross-attack | The joint defect list in a position file; no code is changed |

## Machine learning with XGBoost

| You say | Selects | You get |
| --- | --- | --- |
| ``Review the feature engineering in `src/features.py` for our XGBoost churn model with Codex: look for target leakage and for features that are not known at prediction time`` | defaults | Findings, rulings and a proposed fix as a diff; your code stays unchanged |
| ``Debate `docs/feature-plan.md` with Codex, with live web search, until you agree. Check what it says about categorical features, missing values and monotonic constraints against the current XGBoost documentation`` | live web search | The plan, changed with the agreed revisions; Codex gives a URL for every fact from the web |
| ``With live web search, work out with Codex how our XGBoost model should encode columns with thousands of categories: native categorical support, target encoding or hashing. Look at `src/features.py`, save the recommendation in a new file and leave the code unchanged`` | live web search | The agreed recommendation in a position file; Codex gives a URL for every fact from the web |
| ``Assess the validation split, early stopping and parameters in `src/train.py` yourself first and write down your findings, then have Codex attack your assessment, with live web search, debating to agreement; save the result in a new file`` | pre-registered assessment, live web search | The agreed assessment in a position file; no code is changed |

## Branches and local changes

| You say | Selects | You get |
| --- | --- | --- |
| ``Review the branch `refactor/cache-get` with Codex before I merge it into `main` `` | branch review | Findings on the diff from the merge base to the tip, with both commits named; your checkout stays as it is |
| `Review my uncommitted changes with Codex` | local changes | Findings on your staged and unstaged changes; your index and files stay as they are |
| ``A stranger sent a pull request; I fetched it as `contrib/cache-get`. Review it with Codex before I merge it`` | branch review, only the text | As in the first row. Codex gets only the diff and what Claude supplies, and Claude runs no code of the branch unless you ask for that |

## Watching a debate live in Herdr

If Claude Code runs inside [Herdr](https://herdr.dev/), a terminal multiplexer for coding agents, a second pane can show each prompt and reply as soon as it is written. Install the [Herdr agent skill](https://herdr.dev/docs/agent-skill/), then ask:

- ``Debate `specs/auth-design.md` with Codex; show the debate trail in a pane on the right``
- `Show the running debate in a bottom pane`
- `The debate is done, close the trail pane`

If the pane stays empty, tell the agent to follow the files by name up to the round cap (`tail -n +1 -F r1.prompt.md r1.reply.md r2.prompt.md …`): `tail -F` waits for files that do not exist yet, a `*` pattern does not. A retry writes files with other names, which the agent has to add.
