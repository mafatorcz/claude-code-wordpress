---
name: testing
description: Invoke before writing or running tests for WordPress/WooCommerce code - PHPUnit unit tests (Brain Monkey), WP integration tests (WP_UnitTestCase), factories, wp-env test runner, JS/e2e tests.
---

## Testing WordPress Code

Two distinct PHP test layers — know which one you're writing:

| | Unit | Integration |
|---|---|---|
| WP loaded? | No — WP functions mocked | Yes — real WP + DB (tests instance) |
| Base class | `PHPUnit\Framework\TestCase` + Brain Monkey | `WP_UnitTestCase` |
| Speed | ms | slower, DB rollback per test |
| Use for | Domain logic, calculations, formatting | Hooks firing, CPT registration, REST endpoints, queries, WC orders |

### Unit tests (Brain Monkey)

```php
use Brain\Monkey;
use Brain\Monkey\Functions;

final class PriceCalculatorTest extends \PHPUnit\Framework\TestCase {
	protected function setUp(): void { parent::setUp(); Monkey\setUp(); }
	protected function tearDown(): void { Monkey\tearDown(); parent::tearDown(); }

	public function test_applies_filter_to_total(): void {
		Functions\when( 'get_option' )->justReturn( 21 );
		Functions\expect( 'apply_filters' )->once()->with( 'myplugin_total', 121.0 )->andReturnFirstArg();
		self::assertSame( 121.0, ( new PriceCalculator() )->total( 100.0 ) );
	}
}
```

`composer require --dev brain/monkey phpunit/phpunit`. Design for this: domain classes that take values in, return values out, minimal WP calls → most tests can be unit tests.

### Integration tests (WP test suite)

```php
final class EventCptTest extends WP_UnitTestCase {
	public function test_event_is_registered_and_queryable(): void {
		$id = self::factory()->post->create( [ 'post_type' => 'myplugin_event' ] );
		$q  = new WP_Query( [ 'post_type' => 'myplugin_event' ] );
		self::assertContains( $id, wp_list_pluck( $q->posts, 'ID' ) );
	}

	public function test_rest_endpoint_requires_auth(): void {
		$response = rest_get_server()->dispatch( new WP_REST_Request( 'GET', '/myplugin/v1/items/1' ) );
		self::assertSame( 401, $response->get_status() );
	}
}
```

- Factories: `self::factory()->post/user/term/comment->create()`. WooCommerce: `WC_Helper_Product::create_simple_product()`, `WC_Helper_Order::create_order()` (require WC test helpers) or just `new WC_Product_Simple()` + setters + `save()`.
- Each test runs in a DB transaction rolled back afterwards — no manual cleanup for DB state; DO clean up: constants can't be unset, remove added filters, reset `$_SERVER`/globals you touched.
- Scaffold: `wp scaffold plugin-tests my-plugin`, or with wp-env the suite is available in the tests container.

### Running with wp-env

```shell
npx wp-env start
npx wp-env run tests-cli --env-cwd=wp-content/plugins/my-plugin ./vendor/bin/phpunit
# or wire it as: "composer test" / npm script
```

Tests instance is on :8889 and is disposable — never point tests at the dev instance.

### What to test (priorities for plugin work)

1. **Security-sensitive paths**: permission callbacks return false for unauthorized roles; nonce-less requests rejected; unsanitized input never reaches output/SQL.
2. **Money/data integrity** (WooCommerce): totals, tax rounding, status transitions, HPOS meta read/write via CRUD.
3. **Public contracts**: REST responses (shape + status codes), shortcode/block render output, custom hooks fire with documented args.
4. **Upgrade/migration routines**: idempotency — running twice must not corrupt data.

Bug fix workflow: write the failing test reproducing the bug first, then fix.

### JS & e2e

- Block code: `@wordpress/scripts` → `npm run test:unit` — Vitest via `wp-scripts test-unit-js` (scripts ≥ 36 ships no Jest preset; add `vitest@^5 vite@^8` as devDeps, jsdom + `vitest.config.mjs` only when DOM tests are needed).
- e2e: Playwright + `@wordpress/e2e-test-utils-playwright` against the wp-env tests instance (`npm run test:e2e`). Reserve e2e for critical flows (checkout, block insertion + save roundtrip); keep the pyramid bottom-heavy.

### Definition of done

A change is done when: new logic has tests at the right layer, the full suite passes (`composer test`), and phpcs + phpstan pass. Run the suite yourself; never claim green without output.
