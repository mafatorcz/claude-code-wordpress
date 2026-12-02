# HPOS — High-Performance Order Storage

HPOS stores orders in dedicated tables (`wp_wc_orders`, `wp_wc_orders_meta`, `wp_wc_order_addresses`, `wp_wc_order_operational_data`) instead of `wp_posts`/`wp_postmeta`. It is the **default for new stores** since WooCommerce 8.2. Code must work in three modes: HPOS on, HPOS off (legacy), and compatibility mode (dual write).

## Do / Don't

| Legacy (breaks under HPOS) | HPOS-compatible |
|---|---|
| `get_post_meta( $order_id, '_key', true )` | `$order->get_meta( '_key' )` |
| `update_post_meta( $order_id, '_key', $v )` | `$order->update_meta_data( '_key', $v ); $order->save();` |
| `wp_update_post( [ 'ID' => $order_id, 'post_status' => ... ] )` | `$order->set_status( 'completed' ); $order->save();` |
| `get_post( $order_id )` / `get_post_type( $id ) === 'shop_order'` | `wc_get_order( $id )` / `'shop_order' === OrderUtil::get_order_type( $id )` |
| `WP_Query` / `get_posts` on `shop_order` | `wc_get_orders( [ ... ] )` |
| JOINs on `wp_postmeta` for orders | `wc_get_orders` meta queries, or `OrderTableDataStore` field queries |
| `save_post_shop_order` hook | `woocommerce_update_order` / `woocommerce_new_order` |
| Admin screen check `$screen->id === 'shop_order'` | `wc_get_page_screen_id( 'shop-order' )` |

## Detecting mode

```php
use Automattic\WooCommerce\Utilities\OrderUtil;

if ( OrderUtil::custom_orders_table_usage_is_enabled() ) {
	// HPOS tables are authoritative
}
```

Prefer writing code that doesn't care (CRUD only) over branching on the mode.

## Meta boxes on the order edit screen

```php
add_action( 'add_meta_boxes', function () {
	$screen = class_exists( OrderUtil::class ) && OrderUtil::custom_orders_table_usage_is_enabled()
		? wc_get_page_screen_id( 'shop-order' )
		: 'shop_order';
	add_meta_box( 'myplugin_box', __( 'My Box', 'my-plugin' ), 'myplugin_render_box', $screen, 'side' );
} );
// The callback receives WP_Post (legacy) or WC_Order (HPOS) — normalize:
function myplugin_render_box( $post_or_order ) {
	$order = $post_or_order instanceof WC_Order ? $post_or_order : wc_get_order( $post_or_order->ID );
}
```

## Declaring compatibility

Without this declaration, sites with HPOS enabled show an "incompatible plugin" warning and may refuse to enable HPOS:

```php
add_action( 'before_woocommerce_init', function () {
	if ( class_exists( \Automattic\WooCommerce\Utilities\FeaturesUtil::class ) ) {
		\Automattic\WooCommerce\Utilities\FeaturesUtil::declare_compatibility( 'custom_order_tables', __FILE__, true );
	}
} );
```

Only declare `true` after auditing every order data access in the codebase (grep for `post_meta.*order`, `shop_order`, `wp_posts`).
