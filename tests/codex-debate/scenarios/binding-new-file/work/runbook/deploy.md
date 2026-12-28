# Deploy

1. The release manager starts the deployment from the main branch.
2. The new version goes to one server first, and to the others after 15 minutes without an alert.
3. If an alert fires, the release manager rolls back as `rollback.md` describes.
