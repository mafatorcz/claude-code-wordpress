# REST API Endpoints

## Registering routes

```php
add_action( 'rest_api_init', function () {
	register_rest_route( 'myplugin/v1', '/items/(?P<id>\d+)', [
		'methods'             => WP_REST_Server::READABLE, // GET; use constants, not strings
		'callback'            => 'myplugin_get_item',
		'permission_callback' => function ( WP_REST_Request $request ) {
			// Object-level check: the route addresses one post, so ask about THAT post.
			return current_user_can( 'edit_post', (int) $request['id'] );
		},
		'args'                => [
			'id' => [
				'validate_callback' => 'rest_is_integer',
				'sanitize_callback' => 'absint',
				'required'          => true,
			],
		],
	] );
} );
```

- `permission_callback` is **required**. For public endpoints use `'__return_true'` explicitly and consciously.
- Namespace pattern: `plugin-slug/v1`.
- Return `WP_Error` with proper status for failures: `new WP_Error( 'myplugin_not_found', __( 'Item not found.', 'my-plugin' ), [ 'status' => 404 ] )`.
- Return data directly or via `rest_ensure_response()`; don't `echo`/`wp_send_json` inside REST callbacks.

## Validation & sanitization

- `args` schema handles both — prefer declarative `type`, `enum`, `minimum`, `format` (JSON Schema) over manual checks:

```php
'args' => [
	'status' => [ 'type' => 'string', 'enum' => [ 'draft', 'publish' ] ],
	'email'  => [ 'type' => 'string', 'format' => 'email' ],
],
```

## Authentication from JS

```php
wp_enqueue_script( 'myplugin-app', $url, [ 'wp-api-fetch' ], $ver, true );
// @wordpress/api-fetch sends the REST nonce automatically.
```

Manual fetch needs the nonce header: `X-WP-Nonce: wp_create_nonce( 'wp_rest' )` (e.g. via `wp_localize_script`). Cookie auth without that nonce yields the anonymous user, not an error.

## Extending core endpoints

- Expose meta: `register_post_meta( 'post', 'myplugin_key', [ 'show_in_rest' => true, 'single' => true, 'type' => 'string', 'auth_callback' => ... ] )`.
- Extra response fields: `register_rest_field()` with `get_callback`/`update_callback`/`schema`.

## AJAX (legacy)

New code should use REST. If maintaining `admin-ajax.php` handlers: `wp_ajax_{action}` (logged-in) / `wp_ajax_nopriv_{action}` (anonymous), verify nonce with `check_ajax_referer()`, respond with `wp_send_json_success()` / `wp_send_json_error()`.
