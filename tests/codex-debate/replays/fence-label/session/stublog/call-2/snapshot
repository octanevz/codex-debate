# Rollout policy

Each rollout has a plan, written before it starts by the team that owns the service.

1. Every rollout starts with 5% of the users. It goes to more users only after the new version has run at 5% for the observation time set in the plan, without a stop under rule 2.
2. A rollout stops automatically when the error rate of the new version is more than twice that of the old version over the same period. The plan sets the length of that period and the minimum number of errors that counts. After a stop, no more users get the new version until the owning team decides to resume or to roll back.
3. Any member of the owning team can start a rollback without approval. Anyone else needs the approval of a member of that team. Whoever starts it first checks whether it would drop data that the new version has written, and records the reason and the time of the rollback.
