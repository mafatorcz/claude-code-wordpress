---
name: refresh-knowledge
description: Monthly/quarterly freshness audit of THIS plugin repo's knowledge base - checks skills and templates against current WordPress, WooCommerce, PHP, Elementor and Bricks versions and changelogs, updates stale facts, bumps the plugin version. Repo-maintenance skill; not shipped to WP projects.
---

## Knowledge Freshness Audit

The skills hardcode facts that rot: version numbers, API signatures, hook names, CI matrices. This audit turns "occasionally refresh from docs" into a procedure. Run it monthly (the `knowledge-refresh` GitHub issue is the reminder) or whenever a major WP/WC/Elementor/Bricks release lands.

### Step 1 — Current versions (WebSearch, never memory)

Establish current stable + one-back for: **WordPress core**, **WooCommerce**, **PHP** (supported line), **Elementor + Elementor Pro**, **Bricks**. Note anything EOL'd or newly released since the last audit (git log of this file's last touch tells you the window).

### Step 2 — Sweep the repo for stale facts

```shell
grep -rnE '[0-9]+\.[0-9]+' plugins/wordpress/skills plugins/wordpress/templates --include='*.md' --include='*.yml' | grep -viE 'wcag|schema|http|ecma|utf'
```

Triage each hit: still-current, stale (update), or deliberately historical ("%i placeholder WP 6.2+" — keep, it documents a floor). Known hotspots:

- `templates/github-workflows-ci.yml` — WP version matrix (`WordPress/WordPress#x.y`), PHP matrix, action versions (`actions/checkout@vN`…).
- `templates/project-CLAUDE.md` — default minimum versions.
- `skills/new-plugin/SKILL.md` — default min versions, composer dependency majors (wpcs, phpstan, phpunit, brain/monkey).
- `skills/php-standards` — PHP version guidance; `skills/testing` — tool versions.
- `plugins/wordpress/.mcp.json` — pinned `@upstash/context7-mcp` and `@playwright/mcp` versions (`npm view <pkg> version`); bump deliberately, never back to `@latest`.
- `skills/woocommerce` "WooCommerce 11.x notes", `skills/gutenberg-blocks` "WordPress 7.x notes", `skills/bricks` intro — release-specific paragraphs that need rewriting, not just renumbering, when the next major lands.
- `@wordpress/scripts` major (scripts 36 swapped Jest for Vitest — check the CHANGELOG for runner/Node changes) and the `@wordpress/env` Node floor (`skills/javascript`, `testing`, `local-environment`, `new-plugin`).
- WP CI matrix in `templates/github-workflows-ci.yml` uses `x.y-branch` refs — move them when a major ships (`gh api 'repos/WordPress/WordPress/branches?per_page=100'`).
- Default minimum PHP (`new-plugin`, `php-standards`, `plugin-development`, `local-environment`, templates) — policy is "lowest non-EOL line"; check php.net/supported-versions.
- Elementor atomic widgets: `skills/elementor` points at `docs/atomic-builder/` in elementor/elementor — check whether developers.elementor.com now documents it, and whether Atomic Forms gained a third-party action API (`forms.md`).

### Step 3 — API drift (the dangerous part; changelogs, not guesses)

For each fast-moving surface, fetch the changelog/release notes for the window since last audit and check the skill still tells the truth:

- **Elementor** (`skills/elementor/` + `forms.md`): deprecations — Elementor deletes deprecated APIs after ~8 versions, so a "deprecated" note has a countdown. developers.elementor.com + release notes.
- **Bricks** (`skills/bricks/`): it's a theme with its own changelog (bricksbuilder.io/changelog); check element/filter renames and form-action API.
- **WooCommerce** (`skills/woocommerce/` + `hpos.md`): developer.woocommerce.com release posts — HPOS defaults, checkout-block changes, deprecated hooks.
- **WordPress core** (`skills/plugin-development`, `gutenberg-blocks`, `javascript`): major-release dev notes (make.wordpress.org/core) — new APIs worth teaching, deprecations.
- **wp-compat-auditor / wp-deployer agents**: do their assumptions (tool names, host lists) still hold?

Rule from STATUS.md applies: knowledge goes in from live docs, not from training memory. If a claim can't be verified against a current source, mark it or remove it.

### Step 4 — Apply and ship

1. Update the affected files. Keep skill style: dense, opinionated, code-first.
2. Follow the contribution checklist in STATUS.md: bump `version` in `plugins/wordpress/.claude-plugin/plugin.json` (PATCH for fact refreshes, MINOR if guidance materially changed), update README/STATUS if tables changed.
3. CI validates manifests/frontmatter; the knowledge itself has no automated check — your changelog citations in the commit message are the review trail. Commit message: `knowledge refresh <YYYY-MM>: <what moved>`.
4. Close the reminder issue with a one-paragraph summary: what was checked, what changed, what was verified-still-current.

### Honest-result rule

"Everything still current" is a valid outcome — but only after Steps 1-3 actually ran. Close the issue with what was checked, never with "skipped, probably fine".
