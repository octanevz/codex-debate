# The question before the debate (`confirm-rules`)

The script found settings that need the user's decision. Codex did not run. What each line means:

- `rule:` a command rule of the user or the project that seems to forbid a command or ask first. It would not apply: Codex could run that command inside the read-only sandbox.
- `permissions:` a place that seems to set a permission profile. It would not apply either: Codex could read a file that the profile denies.
- `system:` a file of an administrator, which stays active: it can win over the script and allow writes, network access or web search.

Read the listed rule files to confirm this; if one cannot be read, say that its content is unknown. Do not open Codex configuration files (`*.toml`): they can hold credentials, so the script shows only the place. Leave it to the user to look up what you cannot judge.

Show the user what you found and what it means, say that what Codex reads goes to its model provider (normally OpenAI), and ask whether to continue, in every mode. Only after a yes, repeat the call with `--rules-confirmed`. The answer holds for the whole debate: pass the flag again on every later `--new` call. After a no, or if nobody can answer, stop and report.
