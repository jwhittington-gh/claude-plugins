# Lens: review (PR / code change)

Review the change, not the whole codebase. Read changed files in full for context, but findings must be about what the change introduces or makes worse.

Look for:
- **Correctness**: logic errors, null/empty/edge cases, concurrency, error handling, wrong failure paths.
- **Security**: injection, authz gaps, secrets, unsafe deserialization, PII in logs.
- **Performance**: hot-path I/O, N+1, unbounded loops or collections, missing pagination or timeouts.
- **Tests**: changed behavior with no test, assertions that can't fail, missing edge cases.
- **Compatibility**: API/RPC signature changes, proto renumbering, schema changes, enum defaults.
- **Repo conventions**: follow CLAUDE.md / AGENTS.md / REVIEW.md and sibling patterns in the same module. Cite the sibling `file:line`.

Rules:
- Cite the changed line as `file:line`. Mark each finding **introduced** or **pre-existing** (in the claim text).
- Severity: blocker (must fix before merge), major, minor, nit.
- No style nits a formatter or linter would catch.

## Report sections
### Findings by severity
- blocker / major / minor / nit, each `file:line`: issue → fix
### Pre-existing issues noticed (not blocking)
### Merge recommendation
- approve / approve with nits / changes requested, in one line with the deciding items
