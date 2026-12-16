# Security Policy

## Supported Versions

| Version | Supported |
| ------- | --------- |
| 0.0.x   | Yes       |

Only the latest release on `main` receives security updates.

## Reporting a Vulnerability

### GitHub Private Vulnerability Reporting (preferred)

Report vulnerabilities through [GitHub's private vulnerability reporting](https://github.com/VeryGoodOpenSource/vgv-ai-flutter-plugin/security/advisories/new).

### Email

Send an email to `tools@verygood.ventures` with a `[SECURITY]` subject prefix.

### What to Include

- A description of the vulnerability
- Steps to reproduce the issue
- Affected files or components

### Response Timeline

- **Acknowledgment** — within 5 business days
- **Assessment** — within 10 business days
- **Notification** — you will be notified when a fix is released

## Scope

This is a skills-and-hooks plugin with no application Dart/Flutter source code; its one Dart program is the analysis daemon sidecar. The security-relevant surface areas are:

### Skill Files (`skills/*/SKILL.md`, `skills/*/reference.md`)

- Insecure code examples that developers may copy into production
- Outdated or misleading security guidance (especially the `static-security` skill)
- Recommendations that contradict current best practices

### Hook Shell Scripts (`hooks/scripts/`)

- Command injection vulnerabilities
- Unsafe path handling
- Unintended code execution

### Analysis Daemon (`hooks/daemon/analysis_daemon.dart`)

- Exposure of its HTTP endpoint beyond loopback, or a weak/guessable bearer token
- World-readable registry files leaking the port or token
- Unintended file reads or writes outside the analyzed project

### Plugin Manifest & MCP Config (`.claude-plugin/plugin.json`, `.mcp.json`)

- Excessive permissions
- Exploitable MCP server definitions

## Recognition

We are happy to acknowledge reporters in the fix PR upon request.
