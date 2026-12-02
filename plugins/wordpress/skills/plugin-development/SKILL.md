---
name: plugin-development
description: Invoke before creating or modifying WordPress plugin code - hooks, custom post types, REST API, activation, plugin structure.
---

## WordPress Plugin Development

For hooks and filters details, see [hooks.md](hooks.md).
For REST API endpoints, see [rest-api.md](rest-api.md).
For custom post types and taxonomies, see [custom-post-types.md](custom-post-types.md).

**Always invoke the `wordpress:security` skill alongside this one** — every plugin touches user input, output, or capabilities.

### Plugin structure

```
my-plugin/
├── my-plugin.php          # Main file with plugin header
├── uninstall.php          # Cleanup on uninstall (never in the main file)
├── includes/              # PHP classes (PSR-4, see wordpress:new-plugin)
├── src/                   # Block/JS sources (if any) — wp-scripts/create-block default
├── build/                 # Compiled assets (gitignored, shipped)
├── languages/             # .pot / .po / .mo
├── tests/                 # Unit (Brain Monkey) + Integration (WP_UnitTestCase)
└── composer.json          # Autoloading + dev tools (phpcs, phpstan, phpunit)
```

An existing project's layout always wins over this default.

Main file header (minimum viable):

```php
<?php
/**
 * Plugin Name:       My Plugin
 * Description:       What it does.
 * Version:           1.0.0
 * Requires at least: 6.8
 * Requires PHP:      8.3
 * Author:            Your Name
 * License:           GPL-2.0-or-later
 * Text Domain:       my-plugin
 */

defined( 'ABSPATH' ) || exit;
```

### Conventions

- **Prefix everything global**: functions, hooks, options, transients, post meta — use a unique prefix (`myplugin_`) or namespaces + classes. Never generic names.
- PHP namespaces + Composer PSR-4 autoloading preferred over `require_once` chains.
- One class per file; hook registration in a central bootstrap, not in constructors doing work.
- Text domain must match the plugin slug; wrap all user-facing strings in `__()` / `esc_html__()` with a literal text domain (no variables).
- Follow WordPress Coding Standards (WPCS): tabs for indentation, `snake_case` functions, Yoda conditions, spaces inside parentheses. Run `phpcs --standard=WordPress`.
- Never touch the database schema directly on plugin load — use activation hooks + `dbDelta()`, store a schema version in an option.

### Lifecycle hooks

```php
register_activation_hook( __FILE__, 'myplugin_activate' );     // create tables, add caps, flush_rewrite_rules()
register_deactivation_hook( __FILE__, 'myplugin_deactivate' ); // clear cron events, flush_rewrite_rules()
// Uninstall: use uninstall.php — delete options, tables, meta. Check WP_UNINSTALL_PLUGIN is defined.
```

- Activation hooks don't run on plugin *update* — check a version option on `plugins_loaded` for migrations.
- `flush_rewrite_rules()` only on activation/deactivation, never on `init`.

### Enqueueing assets

```php
add_action( 'wp_enqueue_scripts', function () {
	wp_enqueue_style( 'myplugin', plugins_url( 'build/style.css', MYPLUGIN_FILE ), [], MYPLUGIN_VERSION );
	wp_enqueue_script( 'myplugin', plugins_url( 'build/index.js', MYPLUGIN_FILE ), [ 'wp-i18n' ], MYPLUGIN_VERSION, true );
} );
```

- Never echo `<script>`/`<style>` tags directly; always `wp_enqueue_*`.
- Admin assets go on `admin_enqueue_scripts` and must check `$hook_suffix` to load only on your screens.
- For assets built with `@wordpress/scripts`, use the generated `*.asset.php` file for dependencies and version.

### Options & data

- Small config → `register_setting()` + Options API (`get_option`, autoload `false` for rarely-read options).
- Per-post data → post meta (`register_post_meta` with `show_in_rest` when needed by the editor).
- Expiring data → transients. Object-cacheable data → `wp_cache_*`.
- Custom tables only when data doesn't fit posts/meta (high volume, custom queries) — always via `$wpdb` with `prepare()`.

### Abilities API (exposing actions to agents / MCP)

`wp_register_ability()` on `wp_abilities_api_init` (WP 6.9+) is the core way to expose plugin actions to AI agents. WP 7.2+: declare `required_capabilities => [ 'cap', … ]` (all must pass; checked **before** `permission_callback`, which becomes optional when caps cover it — keep it for per-object checks, same rules as REST). Input is validated/sanitized against `input_schema` by `WP_Ability::prepare_input()` (failure → `ability_invalid_input`, REST 400) — still treat it as user input in `execute_callback`. Expose to MCP with `meta => [ 'mcp' => [ 'public' => true, 'type' => 'tool' ] ]` + the **MCP Adapter** plugin (WooCommerce 11.3 removed its own MCP endpoint in favour of it). Never expose destructive abilities without a capability that matches the blast radius.

### Cron

```php
if ( ! wp_next_scheduled( 'myplugin_daily' ) ) {
	wp_schedule_event( time(), 'daily', 'myplugin_daily' );
}
add_action( 'myplugin_daily', 'myplugin_do_daily' );
```

Unschedule on deactivation. For reliable/queued jobs prefer Action Scheduler (ships with WooCommerce).

### Internationalization

- Load: since WP 4.6 translations for wp.org plugins load automatically; otherwise `load_plugin_textdomain()` on `init`.
- `__( 'Text', 'my-plugin' )`, `_n()` for plurals, `sprintf( /* translators: %s: name */ __( 'Hello %s', 'my-plugin' ), $name )`.
- JS: `wp_set_script_translations( 'handle', 'my-plugin' )` + `@wordpress/i18n`.
