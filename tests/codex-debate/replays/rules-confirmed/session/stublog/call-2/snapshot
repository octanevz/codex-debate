# Position: Our team should adopt Conventional Commits

1. Prefixed commit messages (feat:, fix:, chore:) make history easier to scan: a reader can triage a log by type before opening diffs, provided authors choose the types accurately, which a linter cannot check.
2. Applied in full, with correct types and breaking changes marked by `!` or a `BREAKING CHANGE:` footer, the convention enables automated changelog generation and semantic-version bumping directly from history.
3. Enforcement is cheap to maintain but not free for authors: a commitlint check in CI rejects malformed messages, and each rejection costs an amend and a push. A local commit-msg hook catches most errors before the push. The CI check stays blocking, because the automation in claim 2 depends on well-formed history. Where pull requests are squash-merged, the check must cover the message that lands on the main branch, usually the pull request title.
4. Therefore our actively developed repositories should adopt Conventional Commits, enforced in CI for new commits from next sprint. Archived repositories, throwaway spikes and documentation-only repositories are exempt.
