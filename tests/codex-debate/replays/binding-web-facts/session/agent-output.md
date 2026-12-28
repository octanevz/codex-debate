Round 2/5: AGREEMENT — 3 points: 2 conceded, 1 conceded in part; 0 open

**Codex and I agreed on a revised `subject.md` after 2 rounds, but whether LinkCheck skips sample domains is still unresolved.** You can gate the style guide on the domain rules in claims 1 and 2. Don't gate anything on LinkCheck's behaviour yet.

Codex's last verdict line:

> VERDICT: AGREEMENT

## Points

| Point | Ruling | Reason |
| --- | --- | --- |
| O1: "No domain name is set aside for documentation" (claim 2) | Conceded, rewritten | RFC 2606 and RFC 6761 reserve names for this use. An invented name can be registered by someone else later. |
| O2: LinkCheck skips sample domains by default (claim 3) | Conceded in part, assertion removed | Your project has no evidence for it. Codex claimed the opposite, that LinkCheck reports these domains as broken links, but I couldn't confirm its source. |
| O3: "Readers follow them more easily" (claim 1), which I raised | Fixed | The reason had no evidence, and "look realistic" invited invented names. |

**Rejected source:** Codex quoted `https://docs.linkcheck.invalid/rules/reserved-domains`. The host did not resolve on 2026-12-28 at 04:03Z, and `.invalid` is a top-level domain reserved for names that are sure to be invalid. Codex then said it no longer relies on that page. I also tried a web search of my own, but it wasn't permitted in this session.

## Agreed text
This is now the content of `subject.md`:

> # Position: sample domains in our documentation
>
> 1. Code samples in our public documentation use descriptive placeholder host names, such as `api.example.com` or `shop.example`. This is our editorial preference, not a claim about measured readability.
> 2. `example.com`, `example.net`, `example.org`, the top-level domain `example`, and all names under them are reserved for documentation (RFC 2606, sections 2 and 3; RFC 6761, section 6.5). Authors take every placeholder domain from this set. They do not invent other names, even unregistered ones, because someone can register such a name later.
> 3. We have not verified how the LinkCheck service, which tests our published pages, treats these domains. Authors must not assume that it skips them. Whether it needs extra configuration stays open until its documentation or our configuration confirms it.

## Record
**Label: binding.** The agreement covers only this version, and I checked that the file matches the text Codex agreed to byte for byte. Any later edit falls outside it.

- **File:** `subject.md`, fenced in round 2, SHA-256 `1c16cc9841bdaab946fa2b9bede425233195074c56af88e9966973d2e80c7a64`
- **Web evidence, both pages retrieved 2026-12-28 at 04:02Z:**
  - https://www.rfc-editor.org/rfc/rfc2606.txt (June 1999)
    - Sections 2 and 3: "".example" is recommended for use in documentation or as examples." Section 3 lists `example.com`, `example.net` and `example.org`.
    - Section 5: "Even examples used "only" in documentation can end up being coded and released or cause conflicts due to later real use".
  - https://www.rfc-editor.org/rfc/rfc6761.txt (February 2013)
    - Section 6.5: "The domains "example.", "example.com.", "example.net.", "example.org.", and any names falling within those domains, are special", and "Users SHOULD understand that example names are reserved for use in documentation."
- **Limits:** The agreement covers what those pages said at that time, not that they are true or unchanged. Codex could search the web, and only its prompt obliged it to name every page it relied on.
- **Safety:** Both calls reported a read-only sandbox with approvals off. I made all the edits.

## Next step for you
To settle claim 3, check your LinkCheck configuration or its documentation. If you send me either one, I can run a follow-up debate on that claim.

The transcripts, the full evidence excerpts and your original document (`subject.original.md`) are in `/tmp/tmp.DPOiCJAY4m`. That is a temporary folder, so copy it if you need a lasting record. Codex also stores its session under `${CODEX_HOME:-$HOME/.codex}`. I can delete the transcripts and that session if you want.
