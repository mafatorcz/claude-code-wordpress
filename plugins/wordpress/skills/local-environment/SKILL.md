---
name: local-environment
description: Invoke when setting up or using a local WordPress development environment, running WP-CLI commands, or configuring wp-env for a plugin/theme project.
---

## Local WordPress Environment

Preferred tool: **wp-env** (`@wordpress/env`) — official, Docker-based, zero config for plugin/theme development. Requires Docker Desktop (or OrbStack) running.

### Setup

```shell
# In the plugin/theme directory:
npm -D i @wordpress/env         # or: npm i -g @wordpress/env
npx wp-env start                # http://localhost:8888, admin: admin / password
npx wp-env stop
npx wp-env destroy              # remove containers + data
```

The current directory is auto-mounted as a plugin or theme (detected from headers). Customize via `.wp-env.json`:

```json
{
	"core": null,
	"phpVersion": "8.3",
	"plugins": [ ".", "https://downloads.wordpress.org/plugin/woocommerce.latest-stable.zip" ],
	"config": { "WP_DEBUG": true, "WP_DEBUG_LOG": true, "SCRIPT_DEBUG": true },
	"env": {
		"tests": { "port": 8889 }
	}
}
```

- Two instances run: dev (`:8888`) and tests (`:8889`, used by e2e/PHPUnit).
- `npx wp-env run cli wp <command>` runs WP-CLI inside the container.
- `npx wp-env run tests-cli wp <command>` targets the tests instance.

### WP-CLI essentials

```shell
wp plugin list / activate <slug> / deactivate <slug>
wp theme list / activate <slug>
wp post list --post_type=page
wp option get siteurl / update blogname "Name"
wp user create dev dev@example.com --role=administrator --user_pass=dev
wp rewrite flush
wp cron event list / run <hook>
wp db export backup.sql / import backup.sql
wp search-replace 'https://old.test' 'https://new.test' --report-changed-only  # serialized-data safe
wp transient delete --all
wp scaffold plugin-tests my-plugin      # PHPUnit test scaffold
wp eval 'var_dump( wp_get_environment_type() );'
wp shell                                 # interactive PHP with WP loaded
```

- With wp-env, prefix everything: `npx wp-env run cli wp ...`.
- `wp search-replace` (not raw SQL) for URL migrations — it handles PHP-serialized values.

### Debugging config (development only)

```php
define( 'WP_DEBUG', true );
define( 'WP_DEBUG_LOG', true );      // wp-content/debug.log
define( 'WP_DEBUG_DISPLAY', false );
define( 'SCRIPT_DEBUG', true );      // unminified core JS/CSS
define( 'SAVEQUERIES', true );       // query log in $wpdb->queries (slow, dev only)
define( 'WP_ENVIRONMENT_TYPE', 'development' );
```

WP 7.2+: when `WP_ENVIRONMENT_TYPE` is `local` and `WP_DEBUG` is undefined, `WP_DEBUG` defaults to `true` — define it explicitly if a local site must mimic production. wp-env 12 needs Node ≥ 22.13.

Install **Query Monitor** plugin in dev (`wp plugin install query-monitor --activate`) — hooks, queries, HTTP calls, capability checks per request.

### Testing

- PHP: `wp-env` + `@wordpress/env` run PHPUnit via `npx wp-env run tests-cli --env-cwd=wp-content/plugins/my-plugin ./vendor/bin/phpunit` (WP test suite: `WP_UnitTestCase`).
- JS/blocks: `@wordpress/scripts` → `npm run test:unit` (Vitest, wp-scripts ≥ 36), e2e via Playwright (`@wordpress/e2e-test-utils-playwright`).
- Coding standards: `composer require --dev wp-coding-standards/wpcs dealerdirect/phpcodesniffer-composer-installer`, then `vendor/bin/phpcs --standard=WordPress src/`. For WooCommerce also `woocommerce/woocommerce-sniffs`.
