---
name: woocommerce
description: Invoke before writing WooCommerce code - orders (HPOS), products, checkout, hooks, extensions, cart. Any code touching wc_get_order, WC_Product, or WooCommerce templates.
---

## WooCommerce Development

For HPOS (High-Performance Order Storage) details, see [hpos.md](hpos.md).

### Golden rules

- **Use CRUD objects, never raw post/meta access.** Orders and products are not "posts with meta" anymore (HPOS): `wc_get_order( $id )`, `wc_get_product( $id )`, `$order->get_total()`, `$order->update_meta_data( 'key', $v ); $order->save()`. Never `get_post_meta( $order_id, ... )` for orders.
- Getters/setters over properties: `$product->get_price()`, `$order->get_billing_email()`.
- After any `set_*`/`update_meta_data`, call `->save()` — CRUD objects don't persist automatically.
- Money: WooCommerce stores decimals as strings; use `wc_format_decimal()`, `wc_price()` for display, never float arithmetic on totals without rounding via `wc_round_tax_total`/`round( ..., wc_get_price_decimals() )`.

### Declaring compatibility (every extension)

```php
add_action( 'before_woocommerce_init', function () {
	if ( class_exists( \Automattic\WooCommerce\Utilities\FeaturesUtil::class ) ) {
		\Automattic\WooCommerce\Utilities\FeaturesUtil::declare_compatibility( 'custom_order_tables', __FILE__, true );
		\Automattic\WooCommerce\Utilities\FeaturesUtil::declare_compatibility( 'cart_checkout_blocks', __FILE__, true );
	}
} );
```

Also guard bootstrap: only hook WooCommerce integrations after checking `class_exists( 'WooCommerce' )` on `plugins_loaded` (or use `woocommerce_loaded`).

### Key hooks

```php
// Order lifecycle
add_action( 'woocommerce_new_order', $cb, 10, 2 );                    // order created (any source)
add_action( 'woocommerce_order_status_changed', $cb, 10, 4 );          // $order_id, $from, $to, $order
add_action( 'woocommerce_order_status_completed', $cb, 10, 2 );
add_action( 'woocommerce_checkout_order_processed', $cb, 10, 3 );      // classic checkout
add_action( 'woocommerce_store_api_checkout_order_processed', $cb );   // block checkout (Store API)

// Pricing / cart
add_filter( 'woocommerce_product_get_price', $cb, 10, 2 );
add_action( 'woocommerce_cart_calculate_fees', $cb );                  // add fees/discounts
add_filter( 'woocommerce_add_to_cart_validation', $cb, 10, 3 );
// block cart quantity changes: woocommerce_store_api_cart_item_quantity_validation (WC 11.2+, return WP_Error);
// woocommerce_update_cart_validation is shortcode-cart only

// Product data tabs / fields (admin)
add_filter( 'woocommerce_product_data_tabs', $cb );
add_action( 'woocommerce_product_options_general_product_data', $cb );
add_action( 'woocommerce_admin_process_product_object', $cb );         // save via $product->update_meta_data()
```

Classic checkout hooks (`woocommerce_checkout_*`) do **not** fire for the block-based checkout — block checkout goes through the Store API; use `woocommerce_store_api_*` equivalents and test both.

### Querying

```php
$orders = wc_get_orders( [
	'status'   => [ 'processing', 'completed' ],
	'limit'    => 50,
	'date_created' => '>' . strtotime( '-30 days' ),
	'meta_key' => '_myplugin_flag',           // needs HPOS-compatible meta queries
] );
$products = wc_get_products( [ 'status' => 'publish', 'type' => 'variable', 'limit' => -1 ] );
```

Never `WP_Query`/`get_posts` with `post_type => 'shop_order'` — breaks under HPOS.

### Templates

- Override order: theme `woocommerce/` dir → plugin default. In your own plugin render via `wc_get_template( 'myfile.php', $args, '', MYPLUGIN_PATH . 'templates/' )`.
- Prefer hooks over template overrides — overridden templates break on WooCommerce updates (version header check in `templates/`).
- Product/archive markup: heavy use of `woocommerce_before_*` / `woocommerce_after_*` action slots — inject there.

### Settings & integrations

- Extension settings: `WC_Integration` class or a tab via `woocommerce_settings_tabs_array` + `WC_Admin_Settings::output_fields()` with a declarative fields array.
- Payment gateways extend `WC_Payment_Gateway`; shipping methods extend `WC_Shipping_Method` (support both legacy zones API and block checkout).
- Background jobs: **Action Scheduler** (`as_schedule_single_action`, `as_enqueue_async_action`) — ships with WooCommerce, use it instead of WP-Cron.

### Sessions, cart, customer

- `WC()->cart`, `WC()->session`, `WC()->customer` — only available on frontend after `woocommerce_init`; guard with `did_action( 'woocommerce_init' )` and null checks in admin/REST/CLI contexts.

### WooCommerce 11.x notes (verify against the installed version; current stable 11.3.x as of Dec 2026)

- WC 11.0 requires WP 7.0; ships Action Scheduler 4.0; the Product Editor Beta and `@woocommerce/product-editor` are removed — don't build on them. Product object caching is on by default for new stores: always mutate through CRUD + `save()` so caches invalidate.
- New hooks: `woocommerce_validate_phone`, `woocommerce_format_phone_number`. The shipping-class taxonomy is private; the shop page's queried object is a `WP_Post`.
- WC 11.1: Store API checkout accepts `expected_total` and answers 409 `woocommerce_rest_checkout_total_mismatch` on drift — custom checkout JS must handle it. Blocks are no longer registered on cron/AJAX/REST requests (`woocommerce_should_register_blocks` filter) — don't assume block registration in those contexts.
- WC 11.2: Additional Checkout Fields API gains a `date` type (min/max). `wc_get_orders()`/`wc_get_products()` date strings are read in the **store timezone**. `set_minimum_amount()` on coupons throws when above the max — set both in one `set_props()`. Product reorder hooks `woocommerce_after_single_product_ordering`/`woocommerce_after_product_ordering` are deprecated (use `woocommerce_product_ordering_process_reindexed_products` / `_moved_products`). `set_object_terms` no longer fires on no-op product saves — hook `woocommerce_update_product`. Store API rate limiting answers 429.
- WC 11.3: WooCommerce's own MCP endpoint and bundled Abilities/MCP packages are removed — expose abilities through core's Abilities API + the MCP Adapter plugin. Refund REST validates `line_items` amounts (400/422). Legacy Reports menu hidden on new installs; qualify `payment_method` in `woocommerce_analytics_clauses_*` filters.
- WC 11.3.1 (security): credentialed cross-origin Store API requests work only from origins in `allowed_http_origins`; headless cart-token clients should send `credentials: 'omit'`.
- WC 11.4 (Dec 2026): `woocommerce_default_payment_method` filter; order webhooks skip `checkout-draft` orders.
- **WC 11.6 (planned Feb 2027) requires PHP 8.1.**

### Logging

```php
wc_get_logger()->info( 'message', [ 'source' => 'my-plugin' ] );  // viewable in WooCommerce → Status → Logs
```
