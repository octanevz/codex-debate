# Rollout policy

1. Every rollout starts with 5% of the users.
2. A rollout stops automatically when the error rate among users on the new version is above zero and at least double the rate among users on the old version over the same period. "Stops" means that no further users get the new version; users who already have it keep it until a rollback.
3. The on-call engineer of the team that owns the service can start a rollback without approval. Anyone else needs that engineer's approval.
