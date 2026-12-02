---
name: security
description: Invoke whenever WordPress code handles user input, database queries, output rendering, forms, file uploads, or capability checks. Covers sanitization, escaping, nonces, SQL injection prevention.
---

## WordPress Security

The three rules, in order, on every data path:

1. **Validate/sanitize on input** — as early as possible.
2. **Use `$wpdb->prepare()` for every SQL query with variables** — no exceptions.
3. **Escape on output** — at the last moment, in the template, even for "trusted" data.

### Sanitize input

```php
$title = sanitize_text_field( wp_unslash( $_POST['title'] ?? '' ) );
$email = sanitize_email( wp_unslash( $_POST['email'] ?? '' ) );
$id    = absint( $_GET['id'] ?? 0 );
$slug  = sanitize_key( $_POST['type'] ?? '' );
$html  = wp_kses_post( wp_unslash( $_POST['content'] ?? '' ) ); // allows post-safe HTML only
$url   = esc_url_raw( wp_unslash( $_POST['website'] ?? '' ) );  // for storage; esc_url() for output
```

- `$_POST`/`$_GET`/`$_COOKIE` values are slashed by WP — `wp_unslash()` before sanitizing.
- Whitelist over sanitize when values are enumerable: `in_array( $status, [ 'draft', 'publish' ], true )`.
- Never trust `$_SERVER['HTTP_*']` headers (spoofable), including `HTTP_X_FORWARDED_FOR`.

### Escape output

```php
echo esc_html( $title );                          // text content
echo esc_attr( $value );                          // inside HTML attributes
echo esc_url( $link );                            // href/src
echo wp_kses_post( $rich_content );               // allowed HTML subset
echo wp_json_encode( $data );                     // data for JS (inside <script>)
printf( '<a href="%s">%s</a>', esc_url( $url ), esc_html( $text ) );
```

- Escape *late* — in the echo/template line itself, so reviewers can verify at a glance.
- Translations are output too: `esc_html__( 'Text', 'my-plugin' )`, `esc_attr_e( ... )`.
- Never `echo $anything` unescaped, including data from your own DB (stored XSS).

### SQL

```php
global $wpdb;
$rows = $wpdb->get_results( $wpdb->prepare(
	"SELECT * FROM {$wpdb->prefix}myplugin_items WHERE status = %s AND user_id = %d LIMIT %d",
	$status, $user_id, $limit
) );
```

- Placeholders: `%s`, `%d`, `%f`, `%i` (identifiers, WP 6.2+). Table names via `$wpdb->prefix`, never interpolate user input into identifiers pre-6.2 without a whitelist.
- `IN (...)` lists: `implode( ',', array_fill( 0, count( $ids ), '%d' ) )` inside prepare.
- `LIKE`: `'%' . $wpdb->esc_like( $term ) . '%'` passed as a `%s` parameter.

### Nonces + capabilities (both, always)

A nonce proves *intent* (CSRF); a capability check proves *authorization*. One without the other is a vulnerability.

```php
// Form:
wp_nonce_field( 'myplugin_save_item', 'myplugin_nonce' );

// Handler:
if ( ! isset( $_POST['myplugin_nonce'] )
	|| ! wp_verify_nonce( sanitize_key( $_POST['myplugin_nonce'] ), 'myplugin_save_item' ) ) {
	wp_die( esc_html__( 'Invalid request.', 'my-plugin' ), 403 );
}
if ( ! current_user_can( 'edit_post', $post_id ) ) {
	wp_die( esc_html__( 'Insufficient permissions.', 'my-plugin' ), 403 );
}
```

- Action links: `wp_nonce_url()` + `check_admin_referer()`. AJAX: `check_ajax_referer()`. REST: `permission_callback` (cookie auth nonce is handled by core).
- Check *specific* capabilities (`edit_post` with ID, `manage_options`) — never role names, never `is_admin()` (that only means "admin screen", not "administrator").

### Files & uploads

- Uploads: `wp_handle_upload()` / `media_handle_upload()` — never move `$_FILES` manually. Validate type via `wp_check_filetype_and_ext()`.
- Never `include`/`require` a path containing user input. No `eval()`, no `extract()` on request data.
- Paths derived from input (download/export handlers): reject traversal with `validate_file( $name ) === 0`, then contain the resolved path — `$real = realpath( $base . $name ); if ( false === $real || ! str_starts_with( $real, realpath( $base ) . DIRECTORY_SEPARATOR ) ) { wp_die( '', 403 ); }`.
- Every PHP file starts with `defined( 'ABSPATH' ) || exit;`.

### Misc

- `wp_safe_redirect( $url ); exit;` — safe_ variant validates the host whitelist.
- Passwords/secrets: never in options unencrypted if avoidable; API keys via constants in `wp-config.php` when possible.
- User enumeration/timing: return identical errors for "user not found" vs "wrong password" style flows.
- `unserialize()` on untrusted data — never (PHP object injection); use JSON. If legacy data forces it: `unserialize( $data, [ 'allowed_classes' => false ] )`. Beware `maybe_unserialize` on data an attacker can write.
- Outbound HTTP to a URL a user/editor can influence (webhooks, CRM endpoints, image fetchers): `wp_safe_remote_get/post()` — they reject private/loopback hosts (SSRF). Add an explicit host allowlist when the set of targets is known; `wp_remote_*` only for hard-coded URLs.
- Ownership (IDOR): an object ID from the request must be checked against the current user — `current_user_can( 'edit_post', $id )`, or for custom data `(int) $row->user_id === get_current_user_id()` — never just "is logged in".
- `wp_ajax_nopriv_*` handlers are reachable by anyone: nonce does not authenticate (anonymous nonces are shared), so rate-limit and validate as if hostile.
- Interactivity API `data-wp-html` (WP 7.2+) inserts raw HTML: values wrapped in `asDangerousHTML()` / `wp_interactivity_as_dangerous_html()` must already be escaped or `wp_kses_post()`-filtered — treat it like `innerHTML`.
