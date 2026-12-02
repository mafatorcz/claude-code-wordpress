# Project rules — WordPress/WooCommerce plugin

<!-- Template: copy to the project root as CLAUDE.md and fill in the specifics. -->

## Project

- Plugin: {{name}} — {{one-line purpose}}
- Minimum versions: WP {{6.8}}, WooCommerce {{11.0}}, PHP {{8.3}}
- Page builder targets (if any): {{Elementor x.y / Elementor Pro x.y / Bricks x.y / none}}
- Prefix/namespace: `{{myplugin}}_` / `{{Vendor\MyPlugin}}`
- Text domain: `{{my-plugin}}`

## Workflow rules

1. **Non-trivial features go through the `wordpress:feature` workflow skill** — it chains wp-architect → implementation → wp-test-engineer → wp-code-reviewer + wp-security-reviewer → runtime verification, with gates between stages. For brand-new plugin/product ideas run `wp-use-case-validator` first; new projects are scaffolded via `wordpress:new-plugin`.
2. **Skills are mandatory context**: invoke the matching `wordpress:*` skill before touching its domain — security for any input/output/SQL, woocommerce for any WC code, gutenberg-blocks for blocks, elementor/bricks for builder widgets and form extensions, javascript for any JS, performance for queries/loops, seo-analytics-a11y for any frontend-rendered markup.
3. **Definition of done** for every change: `wp-verify` (the plugin's `bin/` command, on PATH while the plugin is enabled) ends with `RESULT: READY` (composer lint + analyse + test, npm lint/build/test when present, no debug leftovers), tests exist for new logic, no unescaped output, no unprepared SQL. Paste the verify table in the done report — "should pass" is not a result.
4. **After implementation**: run `wp-test-engineer` for test coverage, then `wp-code-reviewer`; before merge run `wp-security-reviewer`. Blocking findings must be fixed, not argued away.
5. **Runtime verification**: user-facing changes are verified in a real browser before being called done — e2e spec (`npm run test:e2e`) for critical flows (checkout, forms, widget rendering), or at minimum a manual pass via the Playwright MCP against wp-env. "Tests pass" is not the same as "it works".
6. **CI is the gate**: the repo has `.github/workflows/ci.yml` (from the wordpress plugin's `templates/github-workflows-ci.yml`). A red pipeline blocks merge and release — fix it, don't bypass it.
7. **Docs for current APIs**: WooCommerce/WP/Elementor APIs change fast — resolve current signatures via Context7 (`resolve-library-id` → `query-docs`) instead of guessing from memory.
8. **Release and deploy are agents, not improvisation**: `wp-release-manager` produces the release (versions, changelog, ZIP, tag); `wp-deployer` takes it staging → production with a smoke-test gate. Production deploys always require explicit human confirmation.
9. **Handoff notes live in `.claude/handoff.md`**: read them at session start (the plugin's SessionStart hook prints them), overwrite them at the end of any non-trivial work — current state, in progress, next steps, gotchas, what was verified. Keep under ~60 lines.
10. **Hooks are not obstacles**: the guard hook blocks destructive commands (force push, `rm -rf` outside the project, `wp db reset`, `rsync --delete` on wp-content, `svn commit`); the Stop hook blocks finishing with debug leftovers. When one fires, fix the cause or ask the user — never rephrase around it.

## Hard security rules (non-negotiable)

- Every state-changing handler: capability check (specific cap, correct object ID) + nonce. Both, always.
- Every SQL with variables: `$wpdb->prepare()`. Every output: context-correct `esc_*`. Every input: sanitized after `wp_unslash()`.
- Orders/products only via WooCommerce CRUD (`wc_get_order`, `wc_get_product`) — never post/meta APIs (HPOS).
- No secrets in code or the repo; configuration via constants/options documented in README. No API keys reachable from the browser.

## Commands

```shell
npx wp-env start                 # dev: http://localhost:8888 (admin/password)
composer lint / analyse / test   # quality gates
npm run build / start            # JS/blocks (@wordpress/scripts)
npm run test:e2e                 # Playwright smoke against wp-env
wp-verify                        # all gates → RESULT: READY / NOT READY (plugin bin/; same as scripts/verify.sh)
```

## Project specifics

<!-- Data model quirks, third-party integrations, things that surprised you. -->
