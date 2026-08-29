# Security policy

NetworkInspectorKit is intended only for DEBUG builds. Do not use captured
traffic as a substitute for production logging or store it outside approved
development environments.

Please report suspected redaction bypasses or accidental Release-build symbol
exposure privately to the repository owner rather than opening a public issue.
Do not include real credentials, customer data, or proprietary API payloads in
the report.

When evaluating a report, maintainers should verify:

- sensitive values are redacted before entering the event store;
- cURL, HAR, and JSON exports are sanitized defensively;
- Release builds expose no NetworkInspectorKit API or implementation symbols.
