---
name: feature
description: Invoke when implementing a non-trivial WordPress/WooCommerce feature or starting one from a user request - orchestrates the full development chain (plan via wp-architect, implement with mandatory skills, tests via wp-test-engineer, code + security review, fix findings, runtime verification) with hard gates between stages.
---

## Feature Development Workflow

This is the conductor for the agent chain: **plan → implement → test → review → security → verify**. Knowledge lives in the `wordpress:*` skills; roles live in the `wp-*` agents; this skill exists so the chain actually runs in order with gates, instead of depending on goodwill.

**Scope triage first.** A trivial change (typo, one-line fix, config tweak) does NOT need this pipeline — fix it directly, let the PostToolUse hook check it, done. Everything that adds behavior, touches data storage, handles input, or spans files goes through the stages below. A brand-new plugin/product idea gets `wp-use-case-validator` (go/no-go) before anything else; a brand-new project gets scaffolded via `wordpress:new-plugin` first.

### Stage 1 — Plan (wp-architect)

Launch the `wp-architect` agent with the feature request plus relevant context (CLAUDE.md constraints, min versions). It returns the structured plan: decisions, data model, files, hooks, security checklist, implementation order, test plan.

**Gate:** read the plan critically before executing. If it contains an open question whose answer changes the design (not just naming), resolve it with the user; otherwise summarize the plan to the user in 3-5 lines and proceed. Do not silently deviate from the plan later — if implementation reveals the plan was wrong, say so and adjust explicitly.

### Stage 2 — Implement (main agent)

Implement in the plan's order, one step at a time, each step leaving the codebase working.

- **Invoke the matching skills before touching their domain** — `wordpress:security` for any input/output/SQL, `wordpress:woocommerce` for any WC code, `wordpress:gutenberg-blocks` / `wordpress:elementor` / `wordpress:bricks` for blocks/builders (builder widgets/form actions may go to the `wp-builder-extension-dev` agent instead), `wordpress:javascript` for JS, `wordpress:performance` for queries and loops, `wordpress:seo-analytics-a11y` for frontend markup.
- The PostToolUse hook (php -l + phpcs + phpstan) must stay green on every edit — fix violations immediately, never restructure work to dodge the hook.
- Uncertain about a current API signature? Context7 / official docs, not memory.

**Gate:** `wp-verify --no-tests` prints `RESULT: READY` (lint + analyse + JS build + no debug leftovers). Paste the table, not a paraphrase.

### Stage 3 — Tests (wp-test-engineer)

Launch `wp-test-engineer` with: what was implemented, the plan's test plan, which paths are pure logic (unit / Brain Monkey) vs WP-integration (WP_UnitTestCase). It writes the tests AND runs the suite.

**Gate:** suite green, and the plan's named test cases exist. Tests that were never run don't count; a report without real runner output is a failed gate.

### Stage 4 — Review (both, in parallel)

Launch `wp-code-reviewer` and `wp-security-reviewer` **concurrently** (single message, two Agent calls), each over the diff of this feature. Reviewers are read-only and have no shell, so **put the change into their prompt**: the base ref, the output of `git diff --name-only <base>...`, and the diff itself (`git diff <base>...`); for a large diff send the file list plus the hunks' line ranges and tell them to Read those files.

**Gate:** every blocking finding gets fixed — by you for quality findings, or hand confirmed security findings to `wp-security-remediator` (it fixes one at a time with verification). Then re-run the affected reviewer on the new diff. Findings are fixed or explicitly accepted by the user — never argued away. Loop until clean.

### Stage 5 — Runtime verification

"Tests pass" is not "it works". Exercise the actual feature against wp-env: e2e spec (`npm run test:e2e`) for critical flows — checkout (classic AND block for WC), form submission, widget render — or at minimum drive it manually via the Playwright MCP and state exactly what was exercised. For admin-only features, verify the admin flow; for frontend markup, check the rendered page (and consult `wordpress:seo-analytics-a11y` gates).

### Stage 6 — Verify gate + done report

1. Run the full gate: `wp-verify` (this plugin's `bin/` command, on PATH while the plugin is enabled; it finds the project root itself). It runs every wired check (composer lint/analyse/test, npm lint/build/test, debug-leftover scan, CLAUDE.md placeholders) and ends with `RESULT: READY` or `RESULT: NOT READY`. NOT READY = the feature is not done, whatever the diff looks like; fix and re-run.
2. Update the project's handoff notes `.claude/handoff.md` (template: `templates/project-handoff.md`): current state, what's in progress, next steps, decisions/gotchas, what was and wasn't verified. Overwrite — it's a snapshot, not a log. The SessionStart hook feeds it into the next session.
3. Report to the user, honestly: what was built (vs the plan, including deviations), the verify.sh table verbatim, review outcomes, what was verified at runtime and how, anything consciously left out.

### Failure handling

- An agent returns garbage or fails → re-launch once with a sharper prompt; if it fails again, do that stage yourself and note it.
- A gate keeps failing after 2-3 fix attempts → stop looping, report the blocker and the options. Burning the budget on a loop is worse than asking.
- Never skip a stage because the session is long — stages exist because each catches what the previous one can't see. If context is getting long, finish the current stage, update `.claude/handoff.md`, then `/compact` at the stage boundary — not mid-implementation.
- The guard hook blocks destructive commands (`git push --force`, `rm -rf` outside the project, `wp db reset`, …). A block is a signal to ask the user, never to rephrase the command.
