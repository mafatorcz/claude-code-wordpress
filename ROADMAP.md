# Roadmap

Deferred but thought-through ideas. When their time comes, start here.

> Done and removed from here: **wp-deployer** (1.5.0), **guard hook**, **verify gate**, **stop hook**, **handoff notes**, **evals** (2.0.0 — see CHANGELOG.md).

## Smaller deferred ideas

From the 2.1.0 review, not yet done:

- **Guard hook: strip quoted strings and heredoc bodies before matching** (kills the commit-message false positive); emit `permissionDecision: "ask"` for the "human must confirm" class (prod alias, wp.org SVN publish, force push) instead of exit 2.
- **Agent `skills:` frontmatter** to preload skills into read-only agents (test the naming form `security` vs `wordpress:security` first); Context7 MCP tools in planner/reviewer tool lists.
- **Scaffold as real files** under `templates/scaffold/` + a CI job that instantiates it and runs composer install/lint/analyse/test + verify.sh; integration-test wiring (`tests/bootstrap.php`, two-suite phpunit.xml, `composer test:integration`, verify.sh runs it when wp-env is up).
- **Eval graders**: retarget content checks to `{source: file, path: …}`, `tool_order` for plan-before-code, `disallowed_tools`; new cases (scaffold, negative trigger on a non-WP prompt, stop hook, block-checkout hooks, i18n plurals, N+1); `--ablation with-without` in the CI summary.
- **WooCommerce** `checkout-blocks.md` (Store API ExtendSchema, additional checkout fields, payment-method block registration) and `payments.md`; **plugin-development** `data-storage.md` (dbDelta, versioned migrations, multisite activation) + Settings API / privacy exporters / WP-CLI.
- **Skill descriptions**: `when_to_use` with literal triggers, `paths:` for php-standards, de-overlap theme-basics vs seo-analytics-a11y.
- `verify.sh --release` (version consistency header/constant/readme, `wp plugin check`, e2e); `userConfig` in plugin.json for guard/stop switches; cheaper `model`/`effort` for docs/i18n/validator agents; lint-php.sh walking up to the nearest phpcs/phpstan config.

- **Full `composer test` in a Stop hook**: rejected — on large suites via wp-env it costs tens of seconds to minutes per stop. The cheap Stop hook (debug-leftover scan) exists; the full suite lives in `verify.sh` + CI + definition of done. Revisit only with per-project hook configuration.
- **ESLint per-file PostToolUse hook**: analogue of the PHP hook for `.js/.ts` via `wp-scripts lint-js`. Deferred because of Node startup latency (~2–3 s per edit); ESLint runs in `verify.sh` and CI.
- **Node-based hooks for Windows**: the hooks are bash + jq/python3. If Windows users show up, port the four scripts to Node (`node "${CLAUDE_PLUGIN_ROOT}/hooks/x.js"`) and keep the same table-driven tests.
- **Eval coverage**: once `claude plugin eval` is generally available, add cases for Bricks form actions, block checkout hooks, i18n plural forms, and a `wp-security-reviewer` true-positive/false-positive pair; wire `--ablation with-without` deltas into the CI summary.
- **Visual regression**: Playwright screenshots of key pages + comparison in CI (`toHaveScreenshot`). Makes sense once an e2e baseline is stable.
- **Lighthouse CI**: automatic Core Web Vitals check in CI against a wp-env instance (see `seo-analytics-a11y`).
- **PreCompact handoff nudge**: a hook that reminds the agent to update `.claude/handoff.md` before context is summarized — PreCompact stdout injection is now documented (10 k char cap), so this is unblocked.
