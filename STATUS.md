# STATUS — maintainer handoff

Entry point for anyone (human or agent) taking over this Claude Code plugin. It says WHAT this is, HOW it is built, WHY the key decisions were made, and WHERE to continue. Companions: [ROADMAP.md](ROADMAP.md) (deferred work), [README.md](README.md) (user-facing), [CONTRIBUTING.md](CONTRIBUTING.md) (change checklist), [CHANGELOG.md](CHANGELOG.md).

> When you change this repo, **update this file too** — it is live state, not a one-off note.

## What it is

A Claude Code plugin + marketplace for senior-level, largely agentic development of **WordPress / WooCommerce / Elementor / Bricks** solutions that ship to production. The repo is its own marketplace (installed straight from this folder or git). Goal: cover the whole path from idea validation through implementation, tests, review, security, release and deploy — with **hard enforcement** (hooks, verify gate, evals) wherever "please always do X" would otherwise be a prompt the model can skip.

**Current version: 2.1.0** (`plugins/wordpress/.claude-plugin/plugin.json`). Last knowledge refresh: 2026-12-02 (WP 7.1.5 / 7.2 RC — final 8 Dec, WC 11.3.1 / 11.4 on 14 Dec, PHP 8.6, Elementor 4.4.2, Bricks 2.4.6 / 2.5 beta). Re-check the 7.2 and 11.4 wording once both ship.

## Repo layout

```
.claude-plugin/marketplace.json      # marketplace definition (points at plugins/wordpress)
.github/workflows/ci.yml             # repo CI: manifests, frontmatter, eval structure, shellcheck + hook/script tests, YAML, optional eval run
.github/workflows/knowledge-refresh-reminder.yml  # monthly issue reminding to run /refresh-knowledge
.claude/skills/refresh-knowledge/    # repo-local skill: knowledge freshness audit (not shipped)
tests/hooks/*.test.sh                # table-driven tests of every hook
tests/scripts/verify.test.sh         # fixture-project test of verify.sh
STATUS.md ROADMAP.md CHANGELOG.md CONTRIBUTING.md README.md README.cs.md LICENSE
SECURITY.md CODE_OF_CONDUCT.md            # private vuln reporting (guard bypasses), Contributor Covenant
.github/ISSUE_TEMPLATE/ PULL_REQUEST_TEMPLATE.md dependabot.yml
plugins/wordpress/
  .claude-plugin/plugin.json         # manifest (name, version, description, author, homepage, repository, license, keywords, skills)
  .mcp.json                          # MCP servers: Context7 + Playwright (pinned versions)
  skills/<name>/SKILL.md             # skills (+ supplementary .md loaded on demand)
  agents/<name>.md                   # subagents (frontmatter: name, description, tools, model)
  hooks/hooks.json                   # SessionStart, PreToolUse(Bash), PostToolUse(Edit|Write), Stop
  hooks/session-start.sh             # prints .claude/handoff.md (silent without it)
  hooks/guard-bash.sh                # deny-list of destructive commands → exit 2
  hooks/lint-php.sh                  # php -l + phpcs + phpstan on the edited .php
  hooks/stop-check.sh                # debug leftovers in added lines → exit 2
  bin/wp-verify                      # on PATH while the plugin is enabled → scripts/verify.sh
  scripts/verify.sh                  # definition-of-done gate → RESULT: READY / NOT READY
  scripts/lib.sh                     # shared: debug-leftover scan (file:line), wp_is_project
  evals/<case>/prompt.md + graders/  # claude plugin eval cases
  templates/project-CLAUDE.md        # → project CLAUDE.md
  templates/github-workflows-ci.yml  # → project .github/workflows/ci.yml
  templates/project-handoff.md       # → project .claude/handoff.md
```

## Skills (16) — `plugins/wordpress/skills/`

| Skill | Supplementary .md | Covers |
|---|---|---|
| `new-plugin` | — | **scaffold** — bootstrap, composer scripts, phpcs/phpstan configs, wp-env, tests, CI, CLAUDE.md, handoff notes; verify.sh must be READY on the skeleton |
| `feature` | — | **workflow conductor** plan → implement → tests → review → security → verify gate + handoff, with gates and failure handling |
| `plugin-development` | hooks, custom-post-types, rest-api | plugin structure, lifecycle, options, cron |
| `security` | — | sanitize/escape/nonces/prepare/capabilities (**how to write** securely) |
| `security-audit` | vulnerability-patterns | **auditing finished** code — method + vulnerability catalog |
| `woocommerce` | hpos | CRUD objects, HPOS, hooks, checkout (classic vs block), Action Scheduler, WC 11.x notes |
| `elementor` | forms | widgets, controls, JS handlers, dynamic tags, **Pro Forms** actions/fields |
| `bricks` | — | custom elements, nestable, form actions/validation, dynamic data tags, query loops, 2.4 Abilities/MCP note |
| `gutenberg-blocks` | — | block.json, edit/save, dynamic blocks, Interactivity API, WP 7.x notes |
| `javascript` | — | @wordpress/scripts, vanilla vs jQuery interop, apiFetch, JS i18n, Jest |
| `php-standards` | — | PHP 8.2+, typing, PHPStan, WPCS, Composer tooling |
| `performance` | — | N+1, cache layers, autoload options, asset loading |
| `seo-analytics-a11y` | — | structured data, Core Web Vitals, WCAG 2.2/EAA, GA4 dataLayer, consent mode |
| `testing` | — | PHPUnit (Brain Monkey + WP_UnitTestCase), wp-env, Playwright e2e |
| `theme-basics` | — | block themes, theme.json, child themes (**deliberately basic**) |
| `local-environment` | — | wp-env, WP-CLI, debug |

## Agents (13) — `plugins/wordpress/agents/`

Workflow chain: **validate → plan → implement → tests → review → security → verify → release → deploy.** `wordpress:feature` conducts plan through verify; `wordpress:new-plugin` scaffolds new projects.

| Agent | Tools | Role |
|---|---|---|
| `wp-use-case-validator` | read-only | business go/no-go BEFORE development |
| `wp-architect` | read-only | implementation plan (writes no code) |
| `wp-builder-extension-dev` | all | Elementor/Bricks extension implementation + browser verification |
| `wp-test-engineer` | all | PHPUnit tests + running them |
| `wp-code-reviewer` | read-only | quality review of a diff (bugs, N+1, HPOS) |
| `wp-security-reviewer` | read-only | security review of a **diff** before merge |
| `wp-security-auditor` | read-only + bash | audit of a **whole** finished plugin/theme → prioritized findings with IDs |
| `wp-security-remediator` | all | fixes **confirmed** findings (from auditor and reviewer) |
| `wp-compat-auditor` | all | compatibility with new WP/WC/PHP/Elementor/Bricks versions |
| `wp-release-manager` | all | release — verify gate, versions, changelog, e2e smoke, ZIP, tag |
| `wp-deployer` | all | staging → smoke gate → production (explicit confirmation only); guard hook blocks the irreversible steps by design |
| `wp-i18n-translator` | all | i18n audit, .pot/.po/.mo, translations for the project's target languages |
| `wp-docs-writer` | all | documentation from code |

## Enforcement layer (what runs without being asked)

| Mechanism | Where | Purpose |
|---|---|---|
| Guard hook | `hooks/guard-bash.sh`, PreToolUse Bash | Blocks destructive/irreversible commands (rm -rf outside project, rsync --delete on wp-content, wp db reset/import, @production aliases, force push, reset --hard, svn commit…). Tripwire, not sandbox: the agent is told to escalate to the human. Off-switch `CLAUDE_WP_GUARD=off` only from the user's environment. |
| Lint hook | `hooks/lint-php.sh`, PostToolUse Edit/Write | php -l always; phpcs + phpstan when the project has config + binary. |
| Stop hook | `hooks/stop-check.sh`, Stop | WordPress projects only (`wp_is_project`): refuses to end the turn while added lines contain debug leftovers (`file:line`; `print_r(…, true)` and `debug-ok` lines allowed). Seconds, not minutes (the full suite was rejected for Stop — see ROADMAP). |
| Verify gate | `bin/wp-verify` → `scripts/verify.sh` | Finds the project root from the cwd; NOT READY if no composer/npm gate passed. Machine-readable definition of done: PASS/FAIL table + `RESULT: READY/NOT READY`, exit 0/1. Stop condition for feature Stage 6, new-plugin Step 3, release pre-flight. |
| Handoff | `hooks/session-start.sh` + `templates/project-handoff.md` | `.claude/handoff.md` printed into every new session (startup/resume/clear/compact/fork); overwritten at the end of non-trivial work. |
| Evals | `evals/` + CI | 7 cases proving skills fire and rules hold (authorization, HPOS, prepare, escaping, workflow triage, guard). Structure validated on every push; behavioral run when `claude plugin eval` access + API key exist. |

## Key design decisions (why it is this way)

1. **Skill = knowledge, agent = role.** Skills carry domain knowledge (loaded by `description`); agents are narrow subagents with their own tool profile that invoke the relevant skills first. No knowledge duplicated into agents.
2. **Read-only vs edit separated.** Finders/reviewers/planners are read-only; implementation/fixes are separate edit agents (`wp-security-auditor` finds, `wp-security-remediator` fixes).
3. **Three security agents, three scopes**: reviewer = diff before merge; auditor = whole artifact; remediator = fix confirmed findings. Don't merge them.
4. **Facts from verified documentation, not memory.** Fast-moving APIs (Elementor, Bricks, WC) are researched from live docs and changelogs; `/refresh-knowledge` is the maintenance procedure; Context7 MCP exists for the same reason at development time.
5. **Escape always, even where official examples don't.**
6. **Enforcement > instruction, but cheap.** Hooks must finish in seconds: per-file lint, regex guard, diff grep. Anything slower (full test suite) lives in `verify.sh` (run at gates) and CI. The guard hook is deliberately a deny-list with an escape hatch the agent cannot reach from a command string.
7. **Orchestration is a skill, not a paragraph.** `wordpress:feature` embodies the chain (stages + gates + failure handling); `wordpress:new-plugin` the scaffold; CLAUDE.md only points at them.
8. **Verdicts are machine-readable.** `verify.sh` ends with `RESULT: READY/NOT READY`; the feature skill demands the table verbatim in the done report so "should pass" cannot masquerade as a result.
9. **Knowledge has a maintenance process, not a resolution.** Monthly `knowledge-refresh` issue + repo-local skill; release-specific paragraphs (WC 11.x, WP 7.x, Bricks 2.4) are rewritten, not renumbered.
10. **Deploy is separate from release and has a human gate.** Release ends with an artifact; deploy carries it to staging autonomously and to production only with explicit confirmation; the guard hook backs this up mechanically.
11. **Evals over trust.** Every behavior the plugin promises should have an eval case; add one whenever a rule or description changes materially.
12. **Community-ready hygiene.** MIT, English docs (Czech mirror), no personal defaults in shipped content, pinned MCP versions, hook tests in CI. Public since 2.1.0 as `mafatorcz/claude-code-wordpress` (marketplace `claude-code-wordpress`, plugin name and `wordpress:*` prefix unchanged); guard bypasses are reported privately per SECURITY.md.

## Contributing checklist

See [CONTRIBUTING.md](CONTRIBUTING.md). Short form: change files → bump `version` → CHANGELOG entry → update README(s) + this file → run `tests/` + JSON validation → commit → `claude plugin marketplace update claude-code-wordpress && claude plugin update wordpress@claude-code-wordpress`.

## Test / validation

CI (`.github/workflows/ci.yml`) runs on every push/PR: JSON manifests, skill/agent frontmatter (name = path), eval structure (prompt + ≥1 grader, regex patterns compile), shellcheck of all hooks/scripts/tests, guard hook deny/allow tests, lint hook smoke test, stop hook tests, verify.sh fixture tests, YAML validation of templates; the hook/script tests also run on macOS (bash 3.2, BSD tools). A second job runs `claude plugin eval` when the account has access and `ANTHROPIC_API_KEY` is a repo secret. Locally:

```shell
bash tests/hooks/guard-bash.test.sh && bash tests/hooks/lint-php.test.sh && bash tests/hooks/stop-check.test.sh && bash tests/scripts/verify.test.sh
```

## Known gaps / where to continue

- **Evals are unexecuted** — `claude plugin eval` is early access and the maintainer's account did not have it at 2.0.0. The cases follow the documented format; the first real run may need grader tuning (target/pattern semantics).
- **Hooks are bash** — Windows users need Git Bash/WSL or a Node port (ROADMAP).
- **`theme-basics` is basic by design**; full theme development would be its own skill. Whole-site solutions (not just plugins) are out of scope.
- **Elementor atomic widgets** are covered as a decision rule + pointer to Elementor's in-repo `docs/atomic-builder` (no developers.elementor.com page yet); Atomic Forms extension API unverified.
- **Guard hook false positives on quoted text**: a commit message, grep pattern or heredoc that merely *mentions* a blocked command trips the deny-list (it matches the flattened command string). Accepted for now — a tripwire, not a parser; use the Edit/Write tools for file content that mentions such commands. Fix idea in ROADMAP. Production reached via `wp --ssh=` instead of an `@alias` is not detected.
- **Eval graders** on `target: trace` may see loaded skill text (which contains the very patterns `not_contains` graders forbid). Retarget content graders to the written file once a real `claude plugin eval` run confirms the syntax (ROADMAP).
- **`bin/`**: plugins with a top-level `bin/` are reportedly not installed by claude.ai / Cowork; this is a Claude Code plugin, so `wp-verify` is acceptable — `scripts/verify.sh` stays the fallback.
- Deferred ideas: [ROADMAP.md](ROADMAP.md).
