# Deleting the records of a debate

Only after the user's yes. Delete every directory with transcripts and every session of the debate: a restart started one more of both. This command removes one session:

```bash
(cd / && CODEX_HOME="${CODEX_HOME:-$HOME/.codex}" codex delete --force <session-id>)
```

It runs from the root folder, because a broken Codex setting in the user's folder would stop it.

Afterwards check with `find -H` that no file name in the Codex home contains the id. If the command succeeded and no such name is left, say that the session is deleted, but that parts of its text can remain in Codex's database files (`*.sqlite*`), and that Claude Code's own record of this session, which can contain the prompts and replies, stays. If not, report what failed or what is left. Never edit or delete the database files: they hold the user's other sessions.
