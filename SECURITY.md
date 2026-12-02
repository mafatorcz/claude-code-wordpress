# Security policy

## What this project is (and is not)

This plugin shapes how Claude Code works on WordPress projects. Three parts have a security role:

- **Guard hook** (`plugins/wordpress/hooks/guard-bash.sh`): a deny-list that stops common destructive or irreversible shell commands. It is a **tripwire, not a sandbox**: it pattern-matches the command text and does not parse shell grammar, so it cannot catch every possible command. Claude Code's permission settings stay your real security boundary.
- **Lint hook** (`hooks/lint-php.sh`): runs the project's own `vendor/bin/phpcs` and `phpstan` after edits — that is project code. It skips binaries committed to git (only composer-installed ones run); set `CLAUDE_WP_LINT_PROJECT_BINS=off` when working in a repository you don't trust. `wp-verify` likewise runs the project's composer/npm scripts — run it only in projects you trust.
- **Security guidance** (`skills/security`, `skills/security-audit`, the security agents): advice the model follows when it writes and reviews WordPress code.

## Reporting a vulnerability

Report these privately through **GitHub → Security → Report a vulnerability** (private vulnerability reporting) on this repository, not in a public issue:

- a **guard-hook bypass**: a command that does what a deny rule is meant to stop, but is not blocked;
- **guidance that produces insecure code**: a skill or agent instruction that would lead to an exploitable pattern (missing authorization, unescaped output, unprepared SQL, …);
- anything in the hooks or scripts that could run unintended commands or leak data.

Please include the exact command or prompt, what happened and what you expected, and your Claude Code version.

Response targets (best effort, volunteer-maintained): acknowledgement within 7 days and a fix or documented decision within 30 days. Fixes ship as a new plugin version, with a CHANGELOG entry that credits you unless you prefer not to be named.

## Not in scope

- False positives (a harmless command blocked): open a normal issue.
- Vulnerabilities in WordPress, WooCommerce, Elementor, Bricks or Claude Code: report them to their own projects.

## Supported versions

Only the latest released version gets fixes. Update with `claude plugin update wordpress@claude-code-wordpress`.
