# Claude Code – WordPress plugin

*Česky: [README.cs.md](README.cs.md)*

A Claude Code plugin for senior-level, largely **agentic** development of WordPress and WooCommerce plugins — including Gutenberg blocks, Elementor and Bricks extensions, with basic theme coverage. The repo is its own marketplace: install it from this folder or from git; the guard hook works in every project, the WordPress-specific checks switch on in WordPress projects.

What makes it suitable for autonomous work is not the knowledge alone but the **enforcement around it**: a guard hook that blocks destructive commands, a lint hook on every PHP edit, a stop hook against debug leftovers, a `verify.sh` gate with a machine-readable READY / NOT READY verdict, handoff notes that survive sessions, and evals that check the skills actually fire.

> **The guard hook is a tripwire, not a sandbox.** It pattern-matches commands to stop common destructive mistakes; a determined or creative command can get past it. Keep Claude Code's own permission settings as your real boundary. Found a bypass? See [SECURITY.md](SECURITY.md).

Deferred ideas: [ROADMAP.md](ROADMAP.md). Maintainer handoff: [STATUS.md](STATUS.md). Contributing: [CONTRIBUTING.md](CONTRIBUTING.md). Security: [SECURITY.md](SECURITY.md). Changes: [CHANGELOG.md](CHANGELOG.md).

## Skills

| Skill | Triggers when |
|---|---|
| `wordpress:new-plugin` | Starting a new plugin — full scaffold (bootstrap, composer, phpcs/phpstan, wp-env, tests, CI, CLAUDE.md, handoff notes) so every gate works from the first commit |
| `wordpress:feature` | Any non-trivial feature — conducts plan → implement → tests → review → security → verify with hard gates between stages |
| `wordpress:plugin-development` | Plugin code — hooks, CPTs, REST API, structure, i18n |
| `wordpress:security` | Sanitization, escaping, nonces, `$wpdb->prepare()`, capabilities |
| `wordpress:security-audit` | Auditing a finished plugin/theme — entry-point inventory, vulnerability catalog, static tooling |
| `wordpress:gutenberg-blocks` | Custom blocks — block.json, edit/save, @wordpress/scripts, Interactivity API, WP 7.x notes |
| `wordpress:woocommerce` | WooCommerce — CRUD objects, HPOS, hooks, templates, Action Scheduler, WC 11.x notes |
| `wordpress:elementor` | Elementor — widgets, controls, JS handlers, dynamic tags, Pro Forms actions/fields (forms.md) |
| `wordpress:bricks` | Bricks — custom elements, nestable, form actions and validation, dynamic data tags, query loops |
| `wordpress:javascript` | JavaScript — @wordpress/scripts, vanilla vs jQuery interop (WC/Elementor), apiFetch, JS i18n, Vitest |
| `wordpress:php-standards` | Modern PHP 8.3+, typing, PHPStan, WPCS, Composer tooling |
| `wordpress:performance` | N+1 queries, cache layers, autoloaded options, asset loading |
| `wordpress:seo-analytics-a11y` | Frontend markup — structured data, Core Web Vitals, WCAG 2.2/EAA, GA4 dataLayer, consent mode |
| `wordpress:testing` | PHPUnit — unit (Brain Monkey) and integration (WP_UnitTestCase), wp-env, Playwright e2e |
| `wordpress:theme-basics` | Theme basics — block themes, theme.json, child themes |
| `wordpress:local-environment` | wp-env, WP-CLI, debug configuration |

## Agents

| Agent | Role |
|---|---|
| `wp-use-case-validator` | Go/no-go on the business case BEFORE development (read-only) |
| `wp-architect` | Implementation plan for a feature — structured plan, writes no code (read-only) |
| `wp-builder-extension-dev` | Implements Elementor/Bricks extensions — widgets, elements, form actions, verified in a browser |
| `wp-test-engineer` | Writes and runs PHPUnit tests after implementation |
| `wp-code-reviewer` | Quality review — bugs, N+1, HPOS compatibility, conventions (read-only) |
| `wp-security-reviewer` | Security review of a **diff** before merge — SQLi, XSS, CSRF, authorization, IDOR (read-only) |
| `wp-security-auditor` | Audit of a **whole** finished plugin/theme — entry-point inventory, static tools, prioritized findings (read-only) |
| `wp-security-remediator` | Fixes **confirmed** findings (from auditor or reviewer) — minimal fix, one at a time, verified; never weakens a check |
| `wp-compat-auditor` | Compatibility with new WP/WooCommerce/PHP/Elementor/Bricks versions, plugin maintenance |
| `wp-release-manager` | Release prep — versions across files, changelog, readme.txt, verify gate + e2e smoke, distribution ZIP, tag |
| `wp-deployer` | Staging → production deploy — strategy per hosting, staging smoke gate, DB migrations, rollback plan, post-deploy checks; production only with explicit confirmation |
| `wp-i18n-translator` | i18n audit, .pot/.po/.mo via WP-CLI, translations for the project's target languages |
| `wp-docs-writer` | Documentation from code — README, hooks/REST reference, docblocks, user guide |

Quick code search is covered by the built-in **Explore** agent.

## Hooks (enforced, not requested)

| Event | Script | What it does |
|---|---|---|
| `SessionStart` (startup/resume/clear/compact/fork) | `hooks/session-start.sh` | Prints the project's `.claude/handoff.md` into context (silent when there is none) |
| `PreToolUse` on `Bash` | `hooks/guard-bash.sh` | Blocks destructive/irreversible commands: `rm -rf` outside the project, `rsync --delete` on `wp-content`, `wp db reset/import`, WP-CLI on `@production`, `git push --force`, `git reset --hard`, `svn commit`… (also through `git -C`, `wp --path=`, `+refspec`; `wp db …` inside `wp-env run` is allowed). The agent is told to hand the command to you. A tripwire, not a sandbox: quoted text that merely mentions a blocked command can trip it. Disable per session with `CLAUDE_WP_GUARD=off` in *your* environment |
| `PostToolUse` on `Edit`/`Write` | `hooks/lint-php.sh` | `php -l`, then `phpcs` and `phpstan` on the edited file when the project has the config + binary. Errors come back as blocking. Runs the project's `vendor/bin` tools only when composer installed them (a `vendor/bin` file committed to git is skipped); `CLAUDE_WP_LINT_PROJECT_BINS=off` disables them |
| `Stop` | `hooks/stop-check.sh` | In WordPress projects only: refuses to end the turn while lines you added contain `var_dump`, `print_r` (not `print_r( …, true )`), `console.log`, `debugger`… — reported as `file:line`; end a deliberate line with `debug-ok` (`CLAUDE_WP_STOP_CHECK=off` disables) |

Hooks need `bash`, plus `jq` or `python3` for JSON parsing.

## Verify gate

`wp-verify [--base <ref>] [--no-tests]` (the plugin's `bin/` command, on PATH while the plugin is enabled; same as `bash ${CLAUDE_PLUGIN_ROOT}/scripts/verify.sh`) finds the project root from the current directory and runs every gate the project has wired — `composer lint/analyse/test`, `npm run lint:js/build/test:unit`, a debug-leftover scan of the diff, a CLAUDE.md placeholder check — and prints a PASS/FAIL/SKIP table ending in `RESULT: READY` or `RESULT: NOT READY` (exit 0/1). A run where no composer/npm gate passed is NOT READY — an empty table proves nothing. The `feature` skill, `new-plugin` scaffold and `wp-release-manager` use it as their stop condition.

## Evals

`plugins/wordpress/evals/` holds cases for `claude plugin eval` (early access): REST authorization and sanitization, HPOS-safe order meta, `$wpdb->prepare`, Elementor output escaping, feature-workflow triggering, scope triage for trivial fixes, and the guard hook blocking a force push. CI validates their structure on every push and runs them when the account has access and `ANTHROPIC_API_KEY` is configured.

```shell
claude plugin eval ./plugins/wordpress --runs 1 --threshold 0.8
```

## MCP

Bundled, pinned:

- **Context7** (`@upstash/context7-mcp`) — current library docs (WooCommerce, WP packages, Elementor…) for the versions actually installed. Needs Node/npx.
- **Playwright** (`@playwright/mcp`) — drives a real browser: runtime verification of widgets, forms and checkout against wp-env. First run: `npx playwright install chromium`.

If you want a leaner context, drop `playwright` from `plugins/wordpress/.mcp.json` and keep e2e in CI.

## Templates

Live in `plugins/wordpress/templates/` (available after installation); `wordpress:new-plugin` copies and fills them. Manual use:

- `project-CLAUDE.md` → project `CLAUDE.md`: workflow rules, definition of done (verify.sh), runtime verification, hard security rules, handoff and hook etiquette.
- `github-workflows-ci.yml` → `.github/workflows/ci.yml`: phpcs/phpstan matrix (PHP 8.3–8.5, 8.6 informational), unit tests, integration tests in wp-env (WP floor + 7.1 + 7.2 branches), JS lint+build+Vitest, Playwright e2e smoke.
- `project-handoff.md` → `.claude/handoff.md`: session-to-session notes the SessionStart hook injects.

## Installation

```shell
claude plugin marketplace add mafatorcz/claude-code-wordpress
claude plugin install wordpress@claude-code-wordpress
```

Or from a local clone (for hacking on the plugin):

```shell
git clone https://github.com/mafatorcz/claude-code-wordpress.git
claude plugin marketplace add ./claude-code-wordpress
claude plugin install wordpress@claude-code-wordpress
```

Recommended extras:

```shell
npm i -g intelephense
claude plugin install php-lsp@claude-plugins-official
npx playwright install chromium   # Playwright MCP / e2e
```

## Updating

```shell
claude plugin marketplace update claude-code-wordpress
claude plugin update wordpress@claude-code-wordpress
```

Contributors: see [CONTRIBUTING.md](CONTRIBUTING.md) (version bump + changelog entry with every change).

## Repo maintenance

- `.github/workflows/ci.yml` — CI for this repo: JSON manifests, skill/agent frontmatter, eval structure, shellcheck + table-driven tests of every hook and `verify.sh`, YAML validation of templates, optional eval run.
- `.claude/skills/refresh-knowledge/` — monthly freshness audit of the knowledge base (WP/WC/PHP/Elementor/Bricks versions and changelogs). `knowledge-refresh-reminder.yml` opens a GitHub issue on the 1st of each month.
- `tests/` — hook and script tests (`bash tests/hooks/guard-bash.test.sh` etc.).

## Layout

```
.claude-plugin/marketplace.json      # marketplace definition
.github/workflows/                   # repo CI + monthly knowledge-refresh reminder
.claude/skills/refresh-knowledge/    # repo-local skill: knowledge freshness audit
tests/                               # hook + script tests
plugins/wordpress/
  .claude-plugin/plugin.json         # plugin manifest
  .mcp.json                          # Context7 + Playwright MCP servers (pinned)
  skills/<name>/SKILL.md             # skills (+ supplementary .md)
  agents/<name>.md                   # subagents
  hooks/hooks.json + *.sh            # SessionStart, PreToolUse guard, PostToolUse lint, Stop check
  bin/wp-verify                      # verify gate on PATH
  scripts/verify.sh + lib.sh         # definition-of-done gate + shared hook helpers
  evals/<case>/                      # claude plugin eval cases
  templates/                         # project CLAUDE.md, CI, handoff templates
```

## License

MIT — see [LICENSE](LICENSE).

This is an independent community project. It is not affiliated with or endorsed by the WordPress Foundation, Automattic, WooCommerce, Elementor, Bricks or Anthropic. WordPress, WooCommerce, Elementor and Bricks are trademarks of their respective owners.
