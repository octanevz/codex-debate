# Restart after a fault

Once per debate, and only for a `round` call. All of this must hold; otherwise the `failed` call ends the debate:

- the output shows `approval: never` and `sandbox: read-only`;
- the `reason:` line is `Codex exit code <n>` and nothing more;
- the error that ended the run is a passing one from the provider or the network (a dropped stream, a timeout, an overload, a 5xx status), not a refused login, model, request or usage limit. Find it at the end of the log; the log also repeats your prompt, which proves nothing.

Continue in a new directory with `--new` and the same options (`--root` only if the first call is an exploration). Do not repeat the call in the old session, which may hold a turn you never saw. The prompt is a full round-1 prompt that carries, between the charge and the subject, the ledger with your rulings, the evidence already supplied and the open requests. A binding debate fences every file again, and first repeats, as a call of its own, an exploration that later rounds depend on. If the first call of a fresh-eyes review fails, send its prompt again as it was, without the ledger of the debate.

The round keeps its number. Name the restart in the report, and offer to delete every directory and session of the debate, also those of the failed call and of a fresh-eyes review.
