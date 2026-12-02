---
name: javascript
description: Invoke before writing any JavaScript in a WordPress project - frontend scripts, admin scripts, build tooling (@wordpress/scripts), jQuery interop with WooCommerce/Elementor, REST calls from JS, JS i18n, ESLint, Vitest/Jest unit tests.
---

## JavaScript in WordPress Projects

### Tooling — one standard, don't hand-roll

- Build/lint/test via **`@wordpress/scripts`**: `npm run build` / `start` (watch), `lint:js`, `format`, `test:unit` (`wp-scripts test-unit-js` = **Vitest** since scripts 36 — install `vitest@^5 vite@^8` yourself, scripts bundles no runner/preset/jsdom; legacy Jest suites: `wp-scripts test-unit-jest` + project-installed `jest@30`), `test:e2e` (Playwright). Scripts 37 needs Node `^22.22.2 || ^24.15.0 || >=26`. No custom webpack config unless a documented escape hatch (`webpack.config.js` extending the default) is genuinely needed.
- Sources in `src/`, output in `build/`. Enqueue using the generated `*.asset.php` (dependencies + cache-busting version):

```php
$asset = require MYPLUGIN_PATH . 'build/frontend.asset.php';
wp_enqueue_script( 'myplugin-frontend', plugins_url( 'build/frontend.js', MYPLUGIN_FILE ),
	$asset['dependencies'], $asset['version'], [ 'strategy' => 'defer', 'in_footer' => true ] );
```

- ESLint: `@wordpress/eslint-plugin` (comes with wp-scripts). Fix findings, don't disable rules; a file-level `eslint-disable` needs a comment saying why.
- TypeScript is supported by wp-scripts out of the box (`.ts`/`.tsx`) — use it for non-trivial domain logic; JSDoc types are the minimum for public functions.

### Language baseline

- Modern ES: `const`/`let`, modules, `async/await`, optional chaining, template literals. No `var`, no callback pyramids.
- Small, pure functions for logic; DOM code separated from domain code so Vitest can test logic without a DOM (default env is Node; opt into jsdom via `vitest.config.mjs`).
- Event delegation for repeated elements (`container.addEventListener` + `event.target.closest('[data-myplugin-action]')`); state/config on `data-*` attributes, never parsed out of class names.
- `IntersectionObserver` over scroll handlers; passive listeners for scroll/touch; batch DOM reads before writes (no layout thrashing in loops).

### jQuery — only where the platform forces it

Default is vanilla JS. But know where jQuery is **mandatory**:

- **WooCommerce frontend events are jQuery events** — `updated_checkout`, `updated_cart_totals`, `added_to_cart`, `checkout_error` are fired via `jQuery.trigger()` and CANNOT be caught with `addEventListener`. Use `jQuery( document.body ).on( 'updated_checkout', handler )`. (Block checkout is different: subscribe via `wp.data` stores / `@woocommerce/blocks-checkout` slots.)
- **Elementor frontend handlers** receive a jQuery-wrapped `$element` — see the `wordpress:elementor` skill.
- When required, declare the dependency (`'jquery'` in deps) and scope usage to the interop boundary; don't let jQuery leak into the rest of the codebase.
- WP 7.2 ships jQuery Migrate 3.6; jQuery 4 is tentatively planned for 7.3 — avoid deprecated jQuery APIs (`.bind`, `.size`, `$.isArray`, `$.trim`…) in code you own.

### Talking to WordPress from JS

- REST: `@wordpress/api-fetch` — handles the REST nonce and root URL automatically (script must depend on `wp-api-fetch`):

```js
import apiFetch from '@wordpress/api-fetch';
const item = await apiFetch( { path: '/myplugin/v1/items/1' } );
await apiFetch( { path: '/myplugin/v1/items', method: 'POST', data: { title } } );
```

- Outside the WP script ecosystem (e.g. a builder widget's standalone script): plain `fetch()` with the REST nonce passed via `wp_add_inline_script`/`wp_localize_script` as the `X-WP-Nonce` header.
- Config from PHP to JS: `wp_add_inline_script( $handle, 'window.mypluginConfig = ' . wp_json_encode( $config ) . ';', 'before' )`. Never inline secrets/API keys — the browser is a public place.
- Admin-ajax is legacy; new endpoints are REST with `permission_callback`.

### i18n

- `import { __, _n, sprintf } from '@wordpress/i18n';` + `wp_set_script_translations( 'handle', 'my-plugin' )` after enqueue. Literal text domain, translator comments for placeholders — same rules as PHP.

### Script loading & modules

- `wp_enqueue_script` with `[ 'strategy' => 'defer' ]` (WP 6.3+) is the default posture; `async` only for fully independent scripts.
- Real ES modules: `wp_register_script_module()` / `wp_enqueue_script_module()` (WP 6.5+) — required for Interactivity API `viewScriptModule`; module and classic scripts can't depend on each other directly.
- Load only where needed: `has_block()`, `is_singular()`, admin `$hook_suffix` checks — see `wordpress:performance`.

### Testing JS

- Vitest (`npm run test:unit` → `wp-scripts test-unit-js`; import `describe/it/expect` from `vitest` explicitly) for logic — this is why logic lives in pure functions. `@testing-library/dom` when DOM behavior must be tested.
- Playwright e2e (`npm run test:e2e` against wp-env) for critical flows only — see `wordpress:testing` for the pyramid and the e2e smoke gate.

### Security in JS

- Never build HTML by string-concatenating user data — `textContent`, `createElement`, or a sanitized template. `innerHTML` with any dynamic value is an XSS finding.
- Data rendered by JS is output too: the server must still escape/validate what it serves; client-side checks are UX, not security.
