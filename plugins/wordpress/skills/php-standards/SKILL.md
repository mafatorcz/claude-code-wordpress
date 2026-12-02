---
name: php-standards
description: Invoke before writing any PHP code in a WordPress project - modern PHP conventions, typing, static analysis (PHPStan), coding standards (WPCS), Composer tooling, error handling.
---

## PHP Standards for WordPress Projects

Target **PHP 8.3+** in new plugins (`Requires PHP: 8.3` in the header) — the lowest non-EOL line: 8.1 is end-of-life, 8.2 is security-only until its EOL on 31 Dec 2026, 8.3 security-only, 8.4/8.5/8.6 active (8.4 turns security-only at the end of 2026). Lower the floor when the client's hosting demands it, and never raise an *existing* plugin's `Requires PHP` without checking its install base. WordPress core still runs on 7.4 (and doesn't list 8.6 support yet); WooCommerce 11.6+ requires 8.1.

### Modern PHP inside WP constraints

- `declare(strict_types=1);` in **our own classes** (namespaced files). Never in files whose functions are called directly by WP hooks with loosely-typed args, and never in the main plugin file or template files.
- Type everything: parameter types, return types, property types. Exception: hook callbacks receiving mixed/legacy core values — validate at the boundary, typed from there inward.
- Use: enums for statuses, readonly properties, constructor promotion, `match`, first-class callables (`$this->handle(...)` works fine with `add_action`).
- Strict comparisons everywhere: `===`, `in_array( $x, $arr, true )`, `array_search( $x, $arr, true )`.
- No `extract()`, no `@` error suppression, no `compact()` for readability-critical code.

### Architecture conventions

- PSR-4 autoloading via Composer; namespace root matches vendor prefix: `Vendor\MyPlugin\`.
- Thin bootstrap: the main plugin file only defines constants, loads the autoloader, and instantiates a `Plugin` class that registers hooks.
- Prefer dependency injection via constructors over singletons/statics; a minimal service container or plain factory in `Plugin::boot()` is enough — don't pull in heavy DI frameworks.
- Domain logic in plain PHP classes with no WP calls where feasible (unit-testable); WP integration in thin adapter classes.
- **If shipping to wp.org or sites with other plugins using Composer**: scope dependencies (PHP-Scoper / Strauss) or avoid runtime Composer deps — version conflicts between plugins are real.

### Error handling

- Recoverable/expected failures at WP boundaries: return `WP_Error` (WP idiom). Internal domain code: throw typed exceptions; catch at the hook/REST boundary and convert to `WP_Error`/response.
- Never let exceptions escape a hook callback uncaught (white screen). Log via `error_log()` in dev or a PSR-3 logger / `wc_get_logger()` when available.
- No `die()`/`exit` except after redirects and in `wp_die()` guard clauses.

### Tooling (every project)

```jsonc
// composer.json (dev)
"require-dev": {
	"wp-coding-standards/wpcs": "^3.4",
	"dealerdirect/phpcodesniffer-composer-installer": "^1.2",
	"phpstan/phpstan": "^2.3",
	"szepeviktor/phpstan-wordpress": "^2.0",
	"php-stubs/woocommerce-stubs": "^11.0"  // when WooCommerce is involved; match the WC major you target
},
"scripts": {
	"lint": "phpcs",
	"lint:fix": "phpcbf",
	"analyse": "phpstan analyse"
}
```

`phpstan.neon`:

```neon
includes:
	- vendor/szepeviktor/phpstan-wordpress/extension.neon
parameters:
	level: 6            # raise toward 8/9 as codebase allows
	paths: [ includes ]
	bootstrapFiles:
		- vendor/php-stubs/woocommerce-stubs/woocommerce-stubs.php
```

`.phpcs.xml.dist`: standard `WordPress` (or `WordPress-Extra`), exclude `build/`, `vendor/`; allow PSR-4 filenames via `WordPress.Files.FileName` exclusion when using namespaced classes.

- Run `composer lint` and `composer analyse` **before declaring any task done**. `php -l` alone is not a quality gate.
- CI must run: phpcs, phpstan, phpunit (+ JS lint/build/e2e when present) — ready-made workflow in this plugin: `templates/github-workflows-ci.yml`, copy to `.github/workflows/ci.yml`.

### Formatting

WPCS style in WP-facing code: tabs, Yoda conditions, spaces inside parens, `snake_case` for functions/hooks, `PascalCase` classes. Don't mix PSR-12 style into a WPCS project or vice versa — follow whatever the project's phpcs config says.
