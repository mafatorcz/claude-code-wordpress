# Changelog

All notable changes to the `wordpress` plugin (`plugins/wordpress`). Versions follow semver: MAJOR = behavior users must adapt to, MINOR = new skills/agents/hooks, PATCH = fixes and fact refreshes.

## 2.1.0 — 2026-12-02

**First public release** (repository `mafatorcz/claude-code-wordpress`; earlier versions were developed privately and are summarized below). The marketplace is now named `claude-code-wordpress` — install with `claude plugin install wordpress@claude-code-wordpress`; the plugin name and the `wordpress:*` skill prefix are unchanged.

Knowledge refresh 2026-12 plus a review pass on the enforcement layer (plugin review by a Fable agent, version research by Opus agents, consolidated).

### Knowledge refresh 2026-12 (WP 7.1.5 / 7.2 RC, WC 11.3.1, PHP 8.6, Elementor 4.4.2, Bricks 2.4.6)
- **JS tests are Vitest**: `@wordpress/scripts` 36 replaced Jest with Vitest (`test-unit-js`; install `vitest@^5 vite@^8`); scripts 37 Node floor; wp-env 12 needs Node ≥ 22.13 (`javascript`, `testing`, `local-environment`, `new-plugin`, CI template).
- **WordPress 7.2**: Interactivity API (`data-wp-html` + `asDangerousHTML()`, removed `data-wp-ignore` / two-hyphen IDs / negated refs, router state), editor component removals, jQuery 4 prep, `WP_DEBUG` default on `local`; Abilities API (`required_capabilities`, input validation, MCP exposure via MCP Adapter) moved to `plugin-development`.
- **WooCommerce 11.2–11.4**: block-cart quantity validation hook, checkout `date` fields, store-timezone date queries, deprecated reorder hooks, MCP endpoint removed (11.3), Store API CORS change (11.3.1), WC 11.6 requires PHP 8.1.
- **PHP**: default `Requires PHP` → **8.3** (8.2 EOL 31 Dec 2026); CI template matrix 8.3–8.5 + 8.6 informational; compat auditor knows PHP 8.6 deprecations and uses a `testVersion` range.
- **CI template**: WP matrix uses `x.y-branch` refs (bare `#7.1` was the 7.1.0 tag) — floor + 7.1 + 7.2.
- **Elementor 4.4**: atomic elements on by default for new sites since 4.0; deprecated-3.5 deletion overdue; Optimized Markup default clarified; classic dynamic tags bridged to atomic; new "Atomic (V4) widgets" decision rule + pointer to `docs/atomic-builder`; `forms.md` scoped to the classic Form widget (Atomic Forms have no 3rd-party API).
- **Bricks 2.4.6 / 2.5 beta**: `BRICKS_ENABLE_EXECUTE_PHP_ABILITY` renamed `BRICKS_ENABLE_PHP_ABILITIES`, hardening constants, ≥ 2.4.3 for form security fixes, `bricks/form/select/allow_multiple`.
- `.mcp.json`: `@upstash/context7-mcp@4.9.1`, `@playwright/mcp@0.0.86` (tool names verified unchanged).
- Fixes: `wp-deployer` used `BASE_URL` (is `WP_BASE_URL`); options autoload values since WP 6.6 (`on/off/auto`); CLAUDE.md template named a non-existent Context7 tool (`query-docs`).

### Enforcement layer
- **`bin/wp-verify`** on PATH replaces "`bash <plugin-root>/scripts/verify.sh`, root printed at session start" — reachable from subagents too.
- **verify.sh**: finds the project root by walking up from the cwd (bounded by the git top level); **NOT READY when no composer/npm gate passed** (an all-SKIP run used to say READY); `--base` without a ref errors; works without python3; `trunk`/`develop` as base candidates.
- **Stop hook**: runs only in WordPress projects; reports `file:line`; `print_r( …, true )` and lines ending in `debug-ok` are allowed; untracked paths with spaces scanned; vendor/build/minified skipped. Shared logic in `scripts/lib.sh` (also used by verify.sh).
- **Guard hook**: `rm -R`, every rm segment checked, `..` anywhere in an rm target, `git -C`/global options, `+refspec` force push, `git checkout HEAD -- .`, `wp --path=…`/global options; false positives fixed for `rm -rf x && cp /etc/… y` and `git push x && rm -f y`; `wp db reset/import` allowed inside `wp-env run` (no alias).
- **Guard hook, rm rework**: word-based instead of regex — any whitespace (tabs), `rm` by basename (`/bin/rm`, `\rm`) behind any wrapper or inside `$( )`/backticks/`bash -c`, recursion detected from any option position (`rm -f -r`, `rm x -rf`), quotes joined and backslashes removed like bash, operands with `$`/`~` denied (unverifiable), `.`/`.git`/project root denied, relative operands denied after a `cd` that leaves the project; fails closed when operands can't be isolated.
- **Lint hook** runs the project's `vendor/bin/phpcs|phpstan` only when composer installed them — a binary committed to git is skipped (a cloned repo could ship a malicious one); `CLAUDE_WP_LINT_PROJECT_BINS=off` opts out.
- **SessionStart**: also on `clear` and `fork`; silent unless handoff notes exist.
- `hooks.json`: quoted `${CLAUDE_PLUGIN_ROOT}`, timeouts (lint 120 s).
- Repo CI: macOS (bash 3.2/BSD) leg for hook + script tests; shellcheck covers `bin/` and runs at `-S warning` — CI had been red since 2.0.0 on info/style notes (intentional single-quoted regexes).

### Content
- One layout for all skills: PHP in `includes/` (PSR-4), JS in `src/`, assets in `build/` (`new-plugin`, `plugin-development`, `php-standards`, `wp-release-manager`).
- `new-plugin` scaffold can reach READY: `phpunit.xml.dist`, FileName sniff exclusion, always-present `package.json` with pinned `@wordpress/env`, guarded autoloader.
- REST/meta examples check the object (`edit_post, $id`) — they contradicted the security skill and its eval.
- `security`: path containment, `unserialize` `allowed_classes`, SSRF via `wp_safe_remote_*`, IDOR, `nopriv`, `data-wp-html`. Audit inventory includes MCP-exposed abilities. Elementor CRM example sanitizes fields and uses `wp_safe_remote_post`.
- Read-only agents get `Skill`; `feature` Stage 4 puts the diff into reviewer prompts (they have no shell).

## 2.0.0 — 2026-09-06

Prepared for community distribution; hard guardrails for agentic use.

### Added
- **Guard hook** (`hooks/guard-bash.sh`, PreToolUse on Bash): blocks destructive/irreversible commands — `rm -rf` on root/home/parent/globs/`wp-content`/absolute paths outside the project, `chmod -R 777`, `rsync --delete` against `wp-content`, `wp db drop|reset|clean|import`, `wp site empty|delete`, WP-CLI against `@prod*/@production/@live` aliases, destructive SQL via CLI, `git push --force`/branch deletion, `git branch -D`, `git reset --hard`, `git clean -f`, `git checkout/restore .`, `svn commit/delete`. Escape hatch: `CLAUDE_WP_GUARD=off` in the user's environment.
- **Verify gate** (`scripts/verify.sh`): runs every wired gate (composer lint/analyse/test, npm lint/build/test, debug-leftover scan of the diff, CLAUDE.md placeholder check) and ends with `RESULT: READY` / `RESULT: NOT READY`. Used by `wordpress:feature` Stage 6, `wordpress:new-plugin` Step 3 and `wp-release-manager` pre-flight.
- **Stop hook** (`hooks/stop-check.sh`): blocks ending the turn while added lines contain `var_dump`, `print_r`, `console.log`, `debugger`, `dd(`… Cheap (diff + grep); `CLAUDE_WP_STOP_CHECK=off` disables.
- **Handoff notes**: `templates/project-handoff.md` → project `.claude/handoff.md`; `hooks/session-start.sh` prints it on startup/resume/compact. Scaffolded by `new-plugin`, updated by `feature` Stage 6, rule in the CLAUDE.md template.
- **Evals** (`evals/`, 7 cases for `claude plugin eval`): REST authorization + sanitization, HPOS-safe order meta, `$wpdb->prepare`, Elementor output escaping, feature-workflow triggering, trivial-fix scope triage, guard hook blocking a force push. CI validates structure; runs them where the account has eval access and `ANTHROPIC_API_KEY` is set.
- Repo: `LICENSE` (MIT), `CONTRIBUTING.md`, this changelog, English `README.md` (Czech in `README.cs.md`), table-driven hook/script tests under `tests/`.

### Changed
- Manifests: `plugin.json` gains `homepage`, `repository`, `license`, author URL; `marketplace.json` gains plugin description, tags, homepage, license. Personal defaults removed from skills (`Vendor\MyPlugin`, `Author: Your Name`); `plugin-development` structure aligned with `new-plugin` (`src/`).
- `.mcp.json` pins `@upstash/context7-mcp@4.0.5` and `@playwright/mcp@0.0.80` instead of `@latest`.
- `wp-i18n-translator` is language-agnostic (target language from CLAUDE.md/user); Czech rules kept as the worked example.
- `wp-deployer`, `wp-release-manager`, `feature`, CLAUDE.md template: describe the guard/stop hooks as signals to escalate, never to rephrase around.
- Knowledge refresh 2026-09: WordPress 7.1 (iframed editor enforced, block CSS on demand, Abilities API), WooCommerce 11.0/11.1 notes (Action Scheduler 4, product editor removed, `expected_total` 409, blocks not registered on cron/AJAX/REST), Bricks 2.4-RC (Abilities/MCP exposure + dangerous constants), PHP 8.1 EOL → default `Requires PHP: 8.2`, default `Requires at least: 6.8` (WC 11 needs WP 7.0), CI template matrices PHP 8.2–8.5 / WP 7.0–7.1, Node 24, `actions/*@v7`, `ramsey/composer-install@v4`, composer dev deps (wpcs ^3.4, phpstan ^2.2, brain/monkey ^2.7, phpunit-polyfills ^4.0, woocommerce-stubs ^11.0).

## 1.5.0 — 2026-07-11
- `wordpress:new-plugin` scaffolder, `wordpress:feature` workflow skill, `wp-deployer` agent, repo CI, `refresh-knowledge` audit skill + monthly reminder workflow.

## 1.4.0 — 2026-07-11
- `wordpress:security-audit` skill, `wp-security-auditor` / `wp-security-remediator` agents, `STATUS.md` handoff.

## 1.3.0 — 2026-07-10
- Elementor + Bricks skills, `javascript` and `seo-analytics-a11y` skills, CI template, phpcs/phpstan PostToolUse hook, Playwright MCP.

## 1.2.0 — 2026-07-09
- `wp-release-manager`, `wp-i18n-translator`, `wp-docs-writer` agents.

## 1.1.0 — 2026-07-09
- Agents, new skills, PHP lint hook, Context7 MCP, project CLAUDE.md template.

## 1.0.0 — 2026-07-09
- Initial WordPress development plugin for Claude Code.
