1. **`runbook/deploy.md#3` points to a file that does not exist.** No `rollback.md` is among the supplied files, so the runbook has no procedure for the one case in which people need it most. Add the file with the steps of a rollback: who starts it, to which version, and how one sees that it worked.

2. **`runbook/freeze.md` contradicts itself.** `freeze.md#1` forbids deployments on Fridays, and `freeze.md#2` says that nothing on the page applies. A reader who stops after the first line follows a void rule. Remove the file.

VERDICT: DISPUTE REMAINS
