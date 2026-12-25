# Non-technical examples for `codex-debate`

The subject of a debate does not have to be software: any document or question works, as long as getting it wrong is expensive enough to justify the time and cost.

How to read the columns: [Examples](../README.md#examples) in the README. The debate shapes named in the Mode column are described under [Debate shapes](../README.md#debate-shapes). For software subjects, see [Technical examples](examples-technical.md).

| You say | Mode | What you get |
| --- | --- | --- |
| ``Have Codex challenge the argument in `drafts/sunset-the-forum.md` `` | `auto` (default) | An opinion-only review: Codex's objections, Claude's rulings, and a proposed revision as a diff; your draft is not changed |
| `Debate my conference talk abstract with Codex, check in with me each round` | `interactive` (implied by "check in with me each round") | You steer every ruling before it is sent; no existing file is changed, the agreed abstract lands in a new position file |
| ``Debate `hiring/phone-screen-rubric.md` with Codex until you agree`` | `auto` (default) | The rubric file is changed: agreed revisions are applied to it round by round |
| `Discuss with Codex whether we should move the user conference online; only interrupt me if you two get stuck` | `deadlock` (implied) | Autonomous until the same point stays disputed two consecutive rounds with neither side moving, then you break the tie; the agreed recommendation lands in a new position file |
| ``Binding: debate `handbook/remote-work-policy.md` with Codex; HR will rely on the result`` | `auto`, binding (named) | The policy is pinned and versioned each round; the final report anchors the agreement to the exact agreed version and states where the record is kept |
| ``You and Codex both critique `drafts/keynote-outline.md` independently; lock in your findings blind, then cross-attack and debate to one joint list`` | `auto` (default mode), blind cross-attack | Both critiques are locked in before either is revealed, then merged through mutual attack; the joint critique lands in a new position file, and your draft is not changed |
| ``Have Codex interrogate `handbook/parental-leave-policy.md`: attack it with the questions it fails to answer and debate the gaps until you agree; check in with me each round`` | `interactive` (implied by "check in with me each round"), Socratic interrogation | You see each unanswered question and steer every answer before it is sent back; agreed answers are written into the policy round by round |
| `We decided to drop the print edition of the newsletter. Have Codex play devil's advocate and debate to a joint verdict` | `auto` (default), devil's advocate | Codex makes the strongest case for keeping print while Claude defends the decision; the joint verdict with residual risks named lands in a new position file |
| `Debate my fundraising letter with Codex until you agree, then get a fresh Codex session to attack what you agreed on` | `auto` (default), fresh-eyes verdict | Once the letter converges, a fresh session with no memory of the debate attacks the agreed version; what survives is the deliverable, and fresh objections still open are reported unresolved |
