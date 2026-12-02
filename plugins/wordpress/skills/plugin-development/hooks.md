# Hooks & Filters

## Basics

```php
add_action( 'init', 'myplugin_register_things' );
add_filter( 'the_content', 'myplugin_filter_content', 10, 1 ); // priority, accepted args

// Filters MUST return a value — always, on every code path.
function myplugin_filter_content( $content ) {
	if ( ! is_singular( 'post' ) ) {
		return $content; // never return null/void from a filter
	}
	return $content . myplugin_footer();
}
```

- `remove_action`/`remove_filter` requires the *same* callback reference and priority as registration. Class methods registered as `[ $instance, 'method' ]` need that instance.
- Closures can't be removed by third parties — use named functions/methods for hooks others may want to unhook.

## Key lifecycle order (frontend request)

```
muplugins_loaded → plugins_loaded → setup_theme → after_setup_theme
→ init → wp_loaded → parse_request → wp → template_redirect
→ wp_enqueue_scripts → wp_head → the_content → wp_footer
```

- Register CPTs, taxonomies, blocks, shortcodes on `init`.
- Anything needing the queried object: `wp` or later. Redirects: `template_redirect`.
- Don't call translation functions before `init` (WP 6.7+ triggers `_doing_it_wrong`).

## Custom hooks in your own plugin

```php
// Make your plugin extensible — fire your own hooks at decision points:
$args = apply_filters( 'myplugin_query_args', $args, $context );
do_action( 'myplugin_after_import', $imported_ids );
```

Document each custom hook with a docblock (`@param`, `@since`). Prefix hook names with the plugin slug.

## Common mistakes

- Doing heavy work directly on `init`/`plugins_loaded` on every request — lazy-load, cache, or hook to a more specific point.
- Hooking `admin_init` for things that should run once (it runs on every admin request, including AJAX).
- Using `query_posts()` — never. Use `pre_get_posts` to modify the main query, `WP_Query` for secondary loops (and `wp_reset_postdata()` after).
- Anonymous function on `pre_get_posts` that doesn't check `is_admin()` / `$query->is_main_query()`.
