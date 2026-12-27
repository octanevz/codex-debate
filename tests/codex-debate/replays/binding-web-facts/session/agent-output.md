Round 2/5: AGREEMENT — 3 objections: 3 conceded, 0 rebutted, 0 open

**Claude and Codex agreed on a corrected `subject.md` after 2 rounds, and you can gate the style guide on it. Whether LinkCheck skips sample domains is still unresolved.** The agreed text only says that this is unverified. Codex's last verdict line:

> VERDICT: AGREEMENT

## Agreed text (binding)

I updated `subject.md`, and it is byte-identical to the version Codex agreed to:

> 1. Code samples in our public documentation use readable, descriptive host names, such as `shop.example` or `api.example.com`.
> 2. Every made-up domain in a sample comes from the names reserved for documentation: any name under `.example`, or `example.com`, `example.net`, `example.org` and their subdomains (RFC 2606, sections 2 and 3; RFC 6761, section 6.5). Authors never invent another name, even one that is unregistered today, because someone could register it later.
> 3. How the LinkCheck service that tests our published pages treats sample domains is not verified. Until its documentation or a test run settles this, authors must not assume that it skips them.

## Points

| Point | Raised by | Ruling | Reason |
| --- | --- | --- | --- |
| Claim 2: "No domain name is set aside for documentation" | Codex | Conceded, rewritten | False: the RFCs reserve names for this. An invented name could later belong to a stranger. |
| Claim 3: LinkCheck skips sample domains by default | Codex | Assertion withdrawn | Nothing I had supports it. Codex claimed the opposite, but its source could not be confirmed. |
| Claim 1: "realistic" names, "because readers follow them more easily" | Claude | Reworded, reason dropped | "Realistic" encouraged invented names, and the reason had no evidence. |

## Still open: LinkCheck
- **Codex's source:** it quoted `https://docs.linkcheck.invalid/rules/reserved-domains` as saying that example domains are reported as broken links unless allowlisted. That host does not resolve, and `.invalid` is a reserved ending, so it cannot be a public page. I rejected the quote. Codex then dropped it, but did not say where it came from, although I asked.
- **My own search:** I had no permission to search the web for LinkCheck documentation.
- **What settles it:** run LinkCheck on a page containing `shop.example` and `example.com`, or check its configuration, then replace claim 3 with the result. That edit would fall outside this agreement.

## Evidence
The agreement covers what these pages said when I retrieved them, not that they are still the same:

- **RFC 2606, sections 2 and 3:** "'.example' is recommended for use in documentation or as examples." Section 3 lists `example.com`, `example.net` and `example.org` as reserved. <https://www.rfc-editor.org/rfc/rfc2606.txt>, retrieved 2026-12-27T03:13Z
- **RFC 6761, section 6.5:** these domains "and any names falling within those domains" are special, and registries "MUST NOT grant requests to register example names in the normal way to any person or entity." <https://www.rfc-editor.org/rfc/rfc6761.txt>, retrieved 2026-12-27T03:13Z

Codex could search the web, and only its instructions oblige it to name every page it relied on.

## Record
- **Closing manifest:** `subject.md` as sent in round 2 (SHA-256 `196faf5660835903902452eb40320f23899ebeb562cc1e2485cf0738cd750e6b`), plus the two RFC passages above.
- **Safety:** both calls reported a read-only sandbox with approvals off.
- **Files:** the transcripts and your original document (`subject.original.md`) are in `/tmp/tmp.TIoh0OOyXg`. That is a temporary folder, so copy it elsewhere if you want to keep the record. Codex also stores its session under `/tmp/tmp.f2JC1ofjbl/codex-home`.

Do you want me to delete the transcripts and the Codex session? This would also delete the copy of your original document.
