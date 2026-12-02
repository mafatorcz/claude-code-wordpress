# Custom Post Types & Taxonomies

## Registration (on `init`)

```php
add_action( 'init', function () {
	register_post_type( 'myplugin_event', [
		'labels'       => [
			'name'          => __( 'Events', 'my-plugin' ),
			'singular_name' => __( 'Event', 'my-plugin' ),
		],
		'public'       => true,
		'show_in_rest' => true,              // required for the block editor
		'menu_icon'    => 'dashicons-calendar',
		'supports'     => [ 'title', 'editor', 'thumbnail', 'custom-fields' ],
		'has_archive'  => true,
		'rewrite'      => [ 'slug' => 'events' ],
		'capability_type' => 'post',         // or custom caps for granular control
	] );

	register_taxonomy( 'myplugin_event_type', 'myplugin_event', [
		'labels'       => [ 'name' => __( 'Event Types', 'my-plugin' ) ],
		'public'       => true,
		'show_in_rest' => true,
		'hierarchical' => true,              // true = category-like, false = tag-like
	] );
} );
```

## Rules

- Post type key: max 20 chars, lowercase, prefixed. Taxonomy key: max 32 chars.
- `show_in_rest => true` or the CPT falls back to the classic editor and is invisible to the REST API.
- After adding/changing CPTs, rewrite rules must be flushed — on activation hook (`register_post_type` first, then `flush_rewrite_rules()`), or `wp rewrite flush` during development. Never flush on every request.
- `public => false, show_ui => true` for internal data types managed in admin but never queryable on the frontend.
- Custom statuses via `register_post_status()` have poor admin UI support — prefer a taxonomy or meta.

## Meta

```php
register_post_meta( 'myplugin_event', 'myplugin_start_date', [
	'type'              => 'string',
	'single'            => true,
	'show_in_rest'      => true,
	'sanitize_callback' => 'sanitize_text_field',
	'auth_callback'     => fn( $allowed, $meta_key, $post_id ) => current_user_can( 'edit_post', $post_id ),
] );
```

- Meta keys prefixed; leading underscore (`_myplugin_x`) hides it from the Custom Fields UI.
- Querying by meta (`meta_query`) doesn't scale on large sites — for hot query paths consider a taxonomy (indexed) or custom table.

## Querying

```php
$events = new WP_Query( [
	'post_type'      => 'myplugin_event',
	'posts_per_page' => 10,
	'no_found_rows'  => true,   // skip SQL_CALC_FOUND_ROWS when not paginating
	'meta_key'       => 'myplugin_start_date',
	'orderby'        => 'meta_value',
	'order'          => 'ASC',
] );
```

- Always `wp_reset_postdata()` after a custom loop that used `the_post()`.
- `'posts_per_page' => -1` is a red flag — bound it or batch it.
