---
name: new-plugin
description: Invoke when starting a brand-new WordPress/WooCommerce plugin project - scaffolds the complete project skeleton (plugin bootstrap, composer with lint/analyse/test scripts, phpcs + phpstan configs, wp-env, test scaffolding, CI workflow, CLAUDE.md) so every quality gate works from the first commit.
---

## Scaffolding a New WordPress Plugin

Goal: after this skill runs, the project has **every file the quality gates depend on** — the PostToolUse hook finds phpcs/phpstan configs, `composer lint/analyse/test` work, CI is wired, CLAUDE.md defines the workflow. A project scaffolded any other way starts with the discipline turned off.

For a brand-new product idea, run the `wp-use-case-validator` agent BEFORE scaffolding (go/no-go). For the development workflow after scaffolding, see `wordpress:feature`.

### Step 0 — Parameters (ask only for what's missing)

Derive from the user's request; ask only if genuinely ambiguous: **plugin name** ("Order Sync for ACME"), **slug** (`order-sync-acme`), **PHP namespace** (`Acme\OrderSync`) + **prefix** (`osa_`), **text domain** (= slug), **min versions** (default: WP 6.8, PHP 8.3 — lowest non-EOL line: 8.1 is EOL, 8.2 EOL 31 Dec 2026; lower the floor only when the client's hosting requires it. If WooCommerce: WC 11.0, which itself requires WP 7.0; WC 11.6+ requires PHP 8.1), **needs**: WooCommerce? Gutenberg blocks/JS? Elementor/Bricks?

### Step 1 — Files (all of them, in this order)

```
<slug>/
  <slug>.php                    # main file: header + bootstrap
  uninstall.php                 # defined( 'WP_UNINSTALL_PLUGIN' ) || exit; cleanup
  readme.txt                    # wp.org header block + short description
  composer.json                 # autoload PSR-4 includes/, scripts below
  .phpcs.xml.dist  phpstan.neon.dist  phpunit.xml.dist  .wp-env.json
  .gitignore  .distignore
  includes/Plugin.php           # main class, hooks registered in register()
  tests/bootstrap-unit.php  tests/Unit/  tests/Integration/
  .github/workflows/ci.yml      # from the CI template
  CLAUDE.md                     # from the project template
  .claude/handoff.md            # from the handoff template (session-to-session notes)
  package.json                  # always: pinned @wordpress/env (CI runs npm ci); + @wordpress/scripts if JS/blocks
  src/                          # only if JS/blocks: JS sources (wp-scripts default) → build/
```

**Layout rule (one for all skills):** PHP classes in `includes/` (PSR-4), JS/block sources in `src/`, compiled assets in `build/`. An existing project's layout always wins over this default.

Main file header — every line matters for wp.org and auto-updates:

```php
<?php
/**
 * Plugin Name:       {{Name}}
 * Description:       {{One line.}}
 * Version:           0.1.0
 * Requires at least: 6.8
 * Requires PHP:      8.3
 * Author:            {{author}}
 * License:           GPL-2.0-or-later
 * Text Domain:       {{slug}}
 */

defined( 'ABSPATH' ) || exit;

define( '{{PREFIX}}_VERSION', '0.1.0' );
define( '{{PREFIX}}_FILE', __FILE__ );

// Guard: a git-based deploy without `composer install` must degrade to a notice, not a fatal.
if ( ! is_readable( __DIR__ . '/vendor/autoload.php' ) ) {
	add_action(
		'admin_notices',
		static function (): void {
			echo '<div class="notice notice-error"><p>' . esc_html__( '{{Name}}: dependencies missing — run composer install.', '{{slug}}' ) . '</p></div>';
		}
	);
	return;
}
require_once __DIR__ . '/vendor/autoload.php';
( new {{Namespace}}\Plugin() )->register();
```

If WooCommerce: add `Requires Plugins: woocommerce` to the header, declare HPOS + block-checkout compatibility on `before_woocommerce_init` (see `wordpress:woocommerce`), and guard bootstrap behind `class_exists( 'WooCommerce' )`.

composer.json — these exact script names are what CLAUDE.md, `verify.sh` and CI expect. PHPUnit stays on the 9.6 line deliberately: it is what the WordPress core test suite and Brain Monkey support; don't "upgrade" it to 12/13.

```json
{
	"require-dev": {
		"wp-coding-standards/wpcs": "^3.4",
		"phpstan/phpstan": "^2.3",
		"szepeviktor/phpstan-wordpress": "^2.0",
		"phpunit/phpunit": "^9.6",
		"brain/monkey": "^2.8",
		"yoast/phpunit-polyfills": "^4.0",
		"dealerdirect/phpcodesniffer-composer-installer": "^1.2"
	},
	"scripts": {
		"lint": "phpcs",
		"lint:fix": "phpcbf",
		"analyse": "phpstan analyse --memory-limit=1G",
		"test:unit": "phpunit --testsuite unit",
		"test": "@test:unit"
	},
	"autoload": { "psr-4": { "{{Namespace}}\\": "includes/" } },
	"autoload-dev": { "psr-4": { "{{Namespace}}\\Tests\\": "tests/" } },
	"config": { "allow-plugins": { "dealerdirect/phpcodesniffer-composer-installer": true } }
}
```

.phpcs.xml.dist — WPCS with the project's identity filled in:

```xml
<?xml version="1.0"?>
<ruleset name="{{slug}}">
	<file>.</file>
	<exclude-pattern>vendor/*</exclude-pattern>
	<exclude-pattern>node_modules/*</exclude-pattern>
	<exclude-pattern>build/*</exclude-pattern>
	<arg name="extensions" value="php"/>
	<arg value="ps"/>
	<config name="minimum_wp_version" value="6.8"/>
	<rule ref="WordPress-Extra">
		<exclude name="WordPress.Files.FileName"/><!-- PSR-4 class files (includes/Plugin.php), not class-*.php -->
	</rule>
	<rule ref="WordPress.NamingConventions.ValidFunctionName.MethodNameInvalid">
		<exclude-pattern>tests/*</exclude-pattern><!-- PHPUnit's setUp()/tearDown() -->
	</rule>
	<rule ref="WordPress.WP.I18n">
		<properties><property name="text_domain" type="array" value="{{slug}}"/></properties>
	</rule>
	<rule ref="WordPress.NamingConventions.PrefixAllGlobals">
		<properties><property name="prefixes" type="array" value="{{prefix}},{{Namespace}}"/></properties>
	</rule>
</ruleset>
```

phpstan.neon.dist:

```neon
includes:
	- vendor/szepeviktor/phpstan-wordpress/extension.neon
parameters:
	level: 6
	paths: [ {{slug}}.php, includes/, uninstall.php ]
```

.wp-env.json (add `"https://downloads.wordpress.org/plugin/woocommerce.latest-stable.zip"` to plugins if WC):

```json
{
	"core": null,
	"phpVersion": "8.3",
	"plugins": [ "." ],
	"config": { "WP_DEBUG": true, "WP_DEBUG_LOG": true, "SCRIPT_DEBUG": true }
}
```

phpunit.xml.dist — the `unit` suite is what `composer test:unit` runs; `integration` gets its own bootstrap when the first integration test is written:

```xml
<?xml version="1.0"?>
<phpunit bootstrap="tests/bootstrap-unit.php" colors="true" beStrictAboutOutputDuringTests="true">
	<testsuites>
		<testsuite name="unit"><directory suffix="Test.php">tests/Unit</directory></testsuite>
	</testsuites>
</phpunit>
```

package.json (always — the CI template's integration/e2e jobs run `npm ci` + wp-env): `{ "private": true, "scripts": { "env": "wp-env" }, "devDependencies": { "@wordpress/env": "^12.2.0" } }`; wp-env 12 needs Node ≥ 22.13. Commit the generated `package-lock.json`.

tests/bootstrap-unit.php: `require vendor/autoload.php`, Brain Monkey needs no WP. Add one real smoke test (e.g. `Plugin::register()` registers its hooks under Brain Monkey) — an empty test dir makes `composer test` a lie. Integration tests get wired when the first one is written (see `wordpress:testing`).

.gitignore: `/vendor/ /node_modules/ /build/ .wp-env.override.json *.zip`. `.distignore`: everything dev — `.git .github .claude tests src node_modules .wp-env.json phpunit.xml* .phpcs.xml* phpstan.neon* composer.lock package*.json CLAUDE.md`.

If JS/blocks: add to `package.json` `@wordpress/scripts` and scripts `build`, `start`, `lint:js`, `test:unit` (`wp-scripts test-unit-js`; devDeps `@wordpress/scripts vitest@^5 vite@^8`), `test:e2e` (`wp-scripts test-e2e`) (see `wordpress:javascript`; blocks: `wordpress:gutenberg-blocks`).

### Step 2 — Templates (copy, then fill)

All live in this plugin at [../../templates/](../../templates/):

1. `project-CLAUDE.md` → project `CLAUDE.md`. Replace every `{{placeholder}}` with the real values from Step 0 — a template with placeholders left in is worse than none (`verify.sh` fails on leftover `{{`).
2. `github-workflows-ci.yml` → `.github/workflows/ci.yml`. Adjust the PHP matrix to `Requires PHP`, the WP matrix to `Requires at least` + latest; delete the `js` job if no package.json; keep the e2e job.
3. `project-handoff.md` → `.claude/handoff.md`, filled with the scaffold state ("skeleton scaffolded, gates green, nothing implemented yet"). The SessionStart hook prints it into every new session.

### Step 3 — Verify the scaffold (must pass before calling it done)

```shell
composer install
npm install                                            # writes package-lock.json for CI's npm ci
wp-verify                                              # must end with RESULT: READY on the skeleton (plugin bin/, on PATH)
git init && git add -A                                 # initial commit only if the user asked
```

Then edit any PHP file and confirm the PostToolUse hook runs phpcs/phpstan on it — that is the whole point of scaffolding these configs. Report: files created, the verify table, and the one-liner to start developing (`npx wp-env start`).
