# Non-technical examples for `codex-debate`

Copy a request and swap in your own paths. Unless the "Selects" column says otherwise, a debate runs in `auto` mode, is advisory, and has at most 5 rounds. The README explains the [modes and rigor levels](../README.md#options) and the [debate shapes](../README.md#debate-shapes). For software, see the [technical examples](examples-technical.md).

A position file is a new file that Claude writes during the debate; your existing files stay unchanged. The last column assumes that both sides agree. If they don't, the report lists the open points, and edits already made stay in place.

| You say | Selects | You get |
| --- | --- | --- |
| ``Debate `hiring/phone-screen-rubric.md` with Codex until you agree`` | defaults | The rubric, changed with the agreed revisions |
| ``Ask Codex for a second opinion on the argument in `drafts/sunset-the-forum.md` `` | defaults | Objections, rulings and a proposed revision as a diff; the draft stays unchanged |
| `Discuss with Codex whether we should move the user conference online; only interrupt me if you two get stuck` | `deadlock` | The agreed recommendation in a position file; ties come to you |
| ``Have Codex interrogate `handbook/parental-leave-policy.md`: attack it with the questions it fails to answer and debate the gaps until you agree; check in with me each round`` | `interactive`, Socratic interrogation | The policy, changed with the answers you approved, and a list of questions still open |
| `We decided to drop the print edition of the newsletter. Have Codex play devil's advocate and debate to a joint verdict with the remaining risks` | devil's advocate | A joint verdict with the remaining risks in a position file |
| ``Assess `drafts/grant-proposal.md` yourself first and write down your findings; then have Codex attack your assessment and fill any gaps, debating to agreement`` | pre-registered assessment | The agreed assessment in a position file; the proposal stays unchanged |
| ``You and Codex both critique `drafts/keynote-outline.md` independently; lock in your findings blind, then cross-attack and debate to one joint list`` | blind cross-attack | The joint critique in a position file; the outline stays unchanged |
| ``Debate `letters/fundraising.md` with Codex until you agree, then have a fresh Codex session attack the agreed result. Review its objections yourself and apply the fixes you accept`` | fresh-eyes verdict | The letter, changed with the agreed revisions and with the fixes Claude accepts after the fresh review |
| ``Debate `contracts/supplier-terms.md` with Codex until you agree. It is confidential: only the text, and without web search`` | only the text, no web search | The contract, changed with the agreed revisions. Codex gets this text and no other file of the folder; the text still goes to its model provider |
| ``Binding: debate `handbook/remote-work-policy.md` with Codex until you agree; HR will rely on the result`` | binding | The policy, changed with the agreed revisions, and an agreement on its exact final version |
