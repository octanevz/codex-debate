# Deleting the records of a debate

Only after the user's yes. Delete every directory with transcripts and every session of the debate: each restart and each fresh-eyes review started one more of both. This command removes one session:

```bash
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}" codex delete --force <session-id>
```

Afterwards check with `find -H` that no file name in the Codex home contains the id. If the command succeeded and no such name is left, say that the session is deleted, but that parts of its text can remain in Codex's database files (`*.sqlite*`). If not, report what failed or what is left. Never edit or delete the database files: they hold the user's other sessions.
