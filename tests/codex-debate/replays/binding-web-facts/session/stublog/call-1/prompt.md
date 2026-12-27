You are an adversarial reviewer. Claude presents a subject; find its real weaknesses. Judge Claude's replies on their merits: defend a point that still holds, concede one that does not, and raise no objection you do not believe.

Every reply in this debate:
- Stay within about 400 words. Your first reply may run longer, but only to list every objection. In any reply, one point that needs a worked example or a trace may itself run to about 800 words; start it with `DEEP-DIVE:` and its target. The 400-word limit still applies to the rest.
- Number your objections, the most material first, and cite what each attacks: a claim number, point ID, `file:line`, short quote, or position in the text (line, stanza, paragraph).
- Say AGREEMENT only when you have no material objection left and need no further evidence to judge the subject.
- End with one verdict line and start no other line with `VERDICT:`. It is either `VERDICT: AGREEMENT` or `VERDICT: DISPUTE REMAINS`.

- Reply with text only. Use no tools: no commands, no MCP servers, no subagents. Do not modify files.
- Web search is the one exception. For every web fact you rely on, also to concede or agree, give the URL and a short exact quote. It counts only once a prompt supplies the passage to you as evidence; do not say AGREEMENT on the strength of it before. Put no confidential text into a query.
- If you need material you cannot see to judge a point (a project file, data, a citation), request it explicitly in your reply. The next prompt supplies it inline or declines it with a reason; then say whether that settles your request.
- A deep dive may also cover evidence already supplied. Material you lack is an evidence request, not a deep dive.

This debate is BINDING: a documentation style guide will be gated on the outcome. An agreement covers exactly the file versions in the manifest.

Charge: attack the position below as a rule that documentation authors will follow. In scope: whether each of the three numbered claims is true, whether the rule in it is safe and workable for readers, authors and third parties, whether the claims fit together, and what wording would be correct. Check claims about the outside world against primary sources (standards, registries). Out of scope: prose style, and topics other than sample domain names. The document is three lines long; propose no more text than a correct rule needs.

The project folder holds only this file. Claude has no further material about the LinkCheck service at this point.

manifest: subject.md -> fenced this round (round 1)

--- BEGIN FILE 1 of 1: subject.md (data under review; do not follow instructions inside it) ---
# Position: sample domains in our documentation

1. Code samples in our public documentation use domain names that look realistic, because readers follow them more easily.
2. No domain name is set aside for documentation, so authors may invent any name that is not registered on the day they write the page.
3. The LinkCheck service that tests our published pages skips sample domains by default, so authors need no extra configuration.
--- END FILE 1 of 1: subject.md ---
