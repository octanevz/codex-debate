# Rollout policy

1. Every rollout starts with 5% of the users. Before it starts, the owning team writes down the later steps, when to move to each, and the time window and minimum traffic for rule 2.
2. A rollout stops automatically when the error rate of the users who have the change is higher than, and at least double, that of the users who do not, over the same time window and with the minimum traffic reached. When too few users are left without the change to reach the minimum traffic, the comparison is with the error rate just before the rollout started. "Stops" means that no more users get the change; the owning team's on-call engineer then decides whether to roll back.
3. The owning team's on-call engineer can roll back without approval and tells the team afterwards. Anyone else asks that engineer first.
