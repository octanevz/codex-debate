# Restart after a fault

Once per debate, and only for a `round` call whose `reason:` line is `Codex exit code <n>` and nothing more. The error that ended the run must be a passing one from the provider or the network (a dropped stream, a timeout, an overload, a 5xx status), not a refused login, model, request or usage limit; otherwise the `failed` call ends the debate. Find the error at the end of the log; the log also repeats your prompt, which proves nothing.

Continue in a new directory with `--new` and the same options. Do not repeat the call in the old session, which may hold a turn you never saw. The prompt is a full round-1 prompt that carries, between the charge and the subject, the ledger with your rulings, the evidence already supplied and the open requests.

The round keeps its number. Name the restart in the report, and offer to delete every directory and session of the debate, also those of the failed call.
