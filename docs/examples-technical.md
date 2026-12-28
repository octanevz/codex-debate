# Technical examples for `codex-debate`

Copy a request and swap in your own paths. Unless the "Selects" column says otherwise, a debate runs in `auto` mode, is advisory, and has at most 5 rounds. The README explains the [modes and rigor levels](../README.md#options) and the [debate shapes](../README.md#debate-shapes). For other subjects, see the [non-technical examples](examples-non-technical.md).

A position file is a new file that Claude writes during the debate; your existing files stay unchanged. The last column assumes that both sides agree. If they don't, the report lists the open points, and edits already made stay in place.

## Designs and decisions

| You say | Selects | You get |
| --- | --- | --- |
| ``Debate `specs/auth-design.md` with Codex until you agree`` | defaults | The spec, changed with the agreed revisions |
| ``Debate `docs/orders-api.md` with Codex until you agree, and let me steer each round`` | `interactive` | The API design, changed only with rulings you approved |
| ``mode: deadlock, model gpt-6.3-astra: iterate on `specs/payment-flow.md` with Codex until you both agree`` | `deadlock`, Codex model | The spec, changed; ties come to you |
| ``Ask Codex for a second opinion on `docs/architecture.md` `` | defaults | Objections, rulings and a proposed revision as a diff; the file stays unchanged |
| ``Have Codex interrogate `docs/data-retention.md`: attack it with the questions it fails to answer, and debate the gaps until you agree`` | Socratic interrogation | The document, changed with the agreed answers, and a list of the questions still open |
| `Work out a migration plan from REST to gRPC with Codex; save it in a new file and leave existing files unchanged` | defaults | The agreed plan in a position file |
| `Interactive, max 3 rounds, effort xhigh: debate my caching strategy with Codex` | `interactive`, 3 rounds, Codex effort | The agreed strategy in a position file |
| `We decided to adopt event sourcing for the order service. Have Codex play devil's advocate; you defend the decision. Debate to a joint verdict with the remaining risks; only interrupt me if you two get stuck` | `deadlock`, devil's advocate | A joint verdict with the remaining risks in a position file |
| ``Debate `specs/auth-design.md` with Codex until you agree, then have a fresh Codex session attack the agreed result. Review its objections yourself and apply the fixes you accept`` | fresh-eyes verdict | The spec, changed with the agreed revisions and with the fixes Claude accepts after the fresh review |

## Code and operations

| You say | Selects | You get |
| --- | --- | --- |
| `Have Codex explore this repo and challenge our service boundaries` | defaults | A position file, based on claims that Codex backs with `file:line`; no code is changed |
| ``Debate `docs/dependency-upgrades.md` with Codex, with live web search, until you agree`` | live web search | The plan, changed with the agreed revisions; Codex gives a URL for every fact from the web |
| ``Assess `docs/incident-runbook.md` yourself first and write down your findings, then have Codex attack your assessment, debating to agreement; check in with me each round`` | `interactive`, pre-registered assessment | The agreed assessment in a position file; the runbook stays unchanged |
| ``Binding: you and Codex both review `src/billing/` for defects independently; lock in your findings blind, then cross-attack to a joint list the team will rely on`` | binding ([experimental](../README.md#rigor-advisory-or-binding) if Codex explores the repository), blind cross-attack | The joint defect list in a position file, with the exact versions it covers |

## Agreements you will rely on

| You say | Selects | You get |
| --- | --- | --- |
| ``Binding: debate `docs/api-policy.md` with Codex until you agree; the team will rely on the result`` | binding | The policy, changed with the agreed revisions, and an agreement on its exact final version |
| ``Binding: debate `docs/api-policy.md` with Codex until you agree, then have a fresh Codex session attack the agreed version before you record it`` | binding, fresh-eyes verdict | As above, but checked by a new session. If you let Claude change the policy because of its findings, the new version is unreviewed until another debate agrees on it |
| ``Binding, with web search: debate `docs/tls-policy.md` with Codex until you agree; the team will rely on the result`` | binding, web search | As in the first row, with the passages from the web that the agreement rests on, each with URL and retrieval time |
| `Review my refactoring branch with Codex and gate the merge on a binding agreement` | binding ([experimental](../README.md#rigor-advisory-or-binding)) | An agreement on an exact commit range. For mechanical changes that are too large to review, it covers only the claims listed about them |
| ``A stranger sent a pull request; I fetched it as `contrib/cache-get`. Review it with Codex and gate the merge on a binding agreement`` | binding, text from outside | An agreement on an exact commit range, to be treated as advisory, because you do not control the text. Codex gets only the diff and what Claude supplies, and Claude runs no code of the branch unless you ask for that |

## Watching a debate live in Herdr

If Claude Code runs inside [Herdr](https://herdr.dev/), a terminal multiplexer for coding agents, a second pane can show each prompt and reply as soon as it is written. Install the [Herdr agent skill](https://herdr.dev/docs/agent-skill/), then ask:

- ``Debate `specs/auth-design.md` with Codex; show the debate trail in a pane on the right``
- `Show the running debate in a bottom pane`
- `The debate is done, close the trail pane`

If the pane stays empty, tell the agent to follow the files by name up to the round cap (`tail -n +1 -F r1.prompt.md r1.reply.md r2.prompt.md …`): `tail -F` waits for files that do not exist yet, a `*` pattern does not. Retries and repository exploration write files with other names, which the agent has to add.
