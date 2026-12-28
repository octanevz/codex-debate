# The question before the debate (`confirm-rules`)

The script found settings that need the user's decision. Codex did not run. What each line means:

- `rule:` a command rule of the user or the project that seems to forbid a command or ask first. It would not apply: Codex could run that command inside the read-only sandbox.
- `permissions:` a place that seems to set a permission profile. It would not apply either: Codex could read a file that the profile denies.
- `system rules:` a rule file of the system configuration, which the script cannot switch off. A rule in it that allows a command lets Codex run that command outside the sandbox.
- `managed:` something an administrator sets, or a feature that Codex itself reports as still on; its source may not be visible to you. Such a setting can win over the script, see below.

Read the listed rule files to confirm this; if one cannot be read, say that its content is unknown. Do not open Codex configuration files (`*.toml`): they can hold credentials, so the script shows no values. Give the file, and the line if the script names one, and leave it to the user to look up what you cannot judge.

Show the user what you found and what it means, say that what Codex reads goes to its model provider (normally OpenAI), and ask whether to continue, in every mode. Only after a yes, repeat the call with `--rules-confirmed`. The answer holds for the whole debate: pass the flag again on every later `--new` call. After a no, or if nobody can answer, stop and report.

## Settings of an administrator

- **A feature** can stay on and act outside the sandbox. `shell_tool`, `view_image` and subagents (`agents`) stay inside it, but with the first two Codex can read local files in a debate that is meant to show it only the text.
- **A web search mode** replaces the one of this debate, also in a binding debate, where only the prompt still forbids or limits a search; `requirements.toml` does so only if it does not allow the requested mode.
- **An effort** replaces the one the user asked for, while a model passed with `--model` stays.
- **An approval policy** other than `never` in `managed_config.toml` replaces the one of the script, and so does a `requirements.toml` that does not allow `never`: Codex could leave the sandbox in the first call, which then ends as `unsafe`, so no debate is possible; say so before the user decides.
- **A configuration server** can send requirements that do the same, and nobody sees them before the call.
- **Permission profiles.** If `requirements.toml` limits the profiles, and either leaves out the read-only one or `managed_config.toml` names another (`default_permissions`), Codex could write files in the first call, which also ends as `unsafe`; say so too. Without such a limit, a profile or a sandbox mode in `managed_config.toml` does not apply.
- **Managed networking** in `requirements.toml` lets Codex's commands reach the hosts it allows, also in a binding debate, and the Unix sockets it allows (on Linux only if it allows all of them), and so local services that can write files, such as Docker; the output still says `sandbox: read-only`.
