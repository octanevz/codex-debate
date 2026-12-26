# Settings of an administrator

What a `managed:` line on `confirm-rules` can mean. Explain to the user what applies before you ask whether to continue.

- **A feature or subagents (`agents`)** can stay on and act outside the sandbox.
- **A web search mode** replaces the one of this debate, also in a binding debate, where only the prompt still forbids a search; `requirements.toml` does so only if it does not allow the requested mode.
- **An effort** replaces the one the user asked for, while a model passed with `--model` stays.
- **An approval policy** other than `never` in `managed_config.toml` replaces the one of the script, and so does a `requirements.toml` that does not allow `never` or the read-only sandbox: Codex could leave the sandbox or write files in the first call, which then ends as `unsafe`, so no debate is possible; say so before the user decides.
- **A configuration server** can send requirements that do the same, and nobody sees them before the call.
- **A sandbox mode** in `managed_config.toml` does not apply, and a permission profile there (`default_permissions`) only where `requirements.toml` limits the profiles: it can then make the first call writable in the same way.
- **Managed networking** in `requirements.toml` lets Codex's commands reach the hosts it allows, also in a binding debate, and the Unix sockets it allows (on Linux only if it allows all of them), and so local services that can write files, such as Docker; the output still says `sandbox: read-only`.
