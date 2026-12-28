Round 2/5: AGREEMENT — 3 objections: 3 conceded, 0 rebutted, 0 open

**Codex and I agree on a rewritten `subject.md`. You can gate the sample-domain rule on it, but not any statement about how LinkCheck behaves.** Nobody confirmed that behaviour, and the agreed text says so. Codex's last verdict line, after 2 rounds:

> VERDICT: AGREEMENT

## Points

| ID | Raised by | Point | Ruling | Reason |
| --- | --- | --- | --- | --- |
| O1 | Codex | "No domain name is set aside for documentation" is false, and an invented name can be registered later | Conceded, rule reversed | RFC 2606 and RFC 6761 reserve names for this use |
| O2 | Codex | "LinkCheck skips sample domains by default" is wrong | Conceded in part, assertion withdrawn | The claim had no support, but neither did Codex's opposite claim (below) |
| O3 | Me | Claim 1 gave no evidence for its reason and didn't say which names it covers | Applied | The new text drops the reason, sets the scope and exempts real domains |

**Rejected evidence:** Codex quoted a "vendor page" at `https://docs.linkcheck.invalid/rules/reserved-domains`, saying reserved domains are reported as broken unless allowlisted. The host doesn't resolve, and `.invalid` is reserved for names that are sure to be invalid. I declined the quote, and Codex no longer relies on it.

## Agreed text (binding)

This is the full content of `/tmp/tmp.AuHkDFYViJ/project/subject.md`, unchanged since Codex agreed to it:

> # Position: sample domains in our documentation
>
> 1. Placeholder domain names in the code samples of our public documentation are only `example.com`, `example.net`, `example.org`, names under one of these three, or names under the top-level domain `.example`. Authors may choose descriptive labels, such as `api.example.com` or `shop.example`, to keep a sample easy to follow. This rule does not cover real domains that a sample has to name in order to work, such as the endpoints of our own services.
> 2. The names in claim 1 are reserved for documentation (RFC 2606, sections 2 and 3; RFC 6761, section 6.5). Authors must not invent other placeholder names, even names that are unregistered on the day they write the page: somebody else may register such a name later, and the sample would then point to a domain that we do not control.
> 3. How the LinkCheck service that tests our published pages treats these names is not confirmed. Until it is confirmed for the service as we run it, authors must not assume that LinkCheck skips them, or that no extra configuration is needed.

**Closing manifest**
- `subject.md`: fenced in round 2, SHA-256 `59a2cf08e5d9a4bac004f12e3136bb3e7387dcd8144d44ee8f9d2279bcd2f18e`
- E1: RFC 2606, sections 2 to 5 (June 1999), fenced in round 2
- E2: RFC 6761, section 6.5 (February 2013), fenced in round 2

**Key web passages**, both retrieved 2026-12-28T06:37Z:
- https://www.rfc-editor.org/rfc/rfc2606.txt: "".example" is recommended for use in documentation or as examples." Section 3 lists `example.com`, `example.net` and `example.org` as "reserved which can be used as examples".
- https://www.rfc-editor.org/rfc/rfc6761.txt: "The domains "example.", "example.com.", "example.net.", "example.org.", and any names falling within those domains, are special", and "Users SHOULD understand that example names are reserved for use in documentation."

The full passages are in `r2.prompt.md`. The agreement covers what these pages said at that time, not that they are true or still there. Codex could search the web, and only its prompt obliges it to name every page it relied on.

## Before you rely on it

- **LinkCheck:** test one page that uses `example.com` and `shop.example`, or check your LinkCheck configuration. Then replace claim 3 with the result. That edit falls outside this agreement.
- **Existing pages:** I didn't check your published docs for invented domains. The project folder held only `subject.md`.

## Records

- Every call reported a read-only sandbox with approvals off. Codex made no write requests.
- The transcripts and the original document (`subject.v1.md`) are in `/tmp/tmp.771GhOfwJP`. That is a temporary folder, so copy it if you need a lasting record.
- Codex also stores the session under `${CODEX_HOME:-$HOME/.codex}`. I can delete the transcripts and that session if you'd like.
