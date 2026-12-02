---
name: performance
description: Invoke when writing database queries, loops over posts/orders/products, caching logic, or diagnosing slow WordPress/WooCommerce code - N+1 queries, object cache, transients, autoloaded options, asset loading.
---

## WordPress Performance

### N+1 queries — the #1 WP performance bug

```php
// BAD: one query per post (meta), plus one per term lookup
foreach ( $posts as $post ) {
	$price = get_post_meta( $post->ID, 'price', true );
	$terms = get_the_terms( $post->ID, 'category' );
}

// GOOD: WP_Query primes post, meta and term caches for the whole set by default —
// keep 'update_post_meta_cache' / 'update_post_term_cache' true when you'll read them.
// For IDs from elsewhere, prime caches explicitly:
_prime_post_caches( $ids, true, true );
update_meta_cache( 'post', $ids );
```

- `get_post_meta()` after a primed cache is free (reads from cache) — priming is the fix, not avoiding the API.
- Same trap in WooCommerce: `wc_get_product()` in a loop → use `wc_get_products( [ 'include' => $ids ] )`; `$order->get_items()` then `wc_get_product( $item->get_product_id() )` per item → collect IDs first.
- Watch for hidden loops: a hook callback doing a query, fired inside a loop (e.g. `woocommerce_order_item_*` filters).

### Query discipline

- `'no_found_rows' => true` when not paginating; `'fields' => 'ids'` when only IDs are needed; `'posts_per_page'` always bounded.
- Never `meta_query` with `LIKE` on large tables in hot paths; consider a taxonomy (indexed) or custom table with proper indexes.
- `count()` queries: `wp_count_posts()`, or `'fields' => 'ids', 'posts_per_page' => 1` + `found_posts` — never fetch all rows to count them.
- Direct `$wpdb` for aggregate/reporting queries is legitimate — with `prepare()`, indexes checked (`EXPLAIN`), and result caching.

### Caching layers (choose smallest sufficient scope)

1. **Static/property memoization** — same value read twice in one request.
2. **Object cache** `wp_cache_get/set` with a group — cross-request only when a persistent backend (Redis/Memcached) exists; otherwise per-request. Write code that's correct in both cases.
3. **Transients** — expiring computed data (API responses, expensive aggregates). `set_transient( $key, $value, HOUR_IN_SECONDS )`. On persistent object cache these live in the cache, otherwise in options.
4. **Fragment/page cache** — respect it: no per-user output in cached fragments; vary via AJAX/REST for dynamic bits.

Cache invalidation: hook the write path (`save_post_{type}`, `woocommerce_update_product`) and delete the specific keys; avoid time-only expiry for data with a clear write event.

### Options autoload — silent site killer

- `get_option` loads ALL autoloaded options on EVERY request. Since WP 6.6 the `autoload` column holds `on`/`off`/`auto`/`auto-on`/`auto-off`; with no explicit flag WP decides (`auto`) and large values (> 150 kB, filter `wp_max_autoloaded_option_size`) are not autoloaded — but mid-sized serialized arrays still are and hurt every page. Be explicit.
- Rule: `add_option( $key, $value, '', false )` / `update_option( $key, $value, false )` for anything not needed on every request, anything large, and all transient-like data.
- Diagnose: Site Health ("autoloaded options" check), `wp option list --autoload=on --orderby=size_bytes --order=desc | head -20`, or SQL `… WHERE autoload IN ('yes','on','auto-on','auto')` (= `wp_autoload_values_to_autoload()`) ordered by `LENGTH(option_value)`.

### Hooks & bootstrap cost

- Code on `plugins_loaded`/`init` runs on **every request including admin-ajax, REST, cron, heartbeat**. Register cheaply; do work lazily.
- Conditional loading: admin-only classes behind `is_admin()`, WP-CLI commands behind `defined( 'WP_CLI' )`, frontend assets behind content checks (`has_block()`, `is_singular()`).
- Never call remote HTTP (`wp_remote_get`) synchronously in a page render path — cron/Action Scheduler + cached result.

### Long-running work

- Batch anything over ~a few seconds: Action Scheduler (`as_enqueue_async_action`, recurring actions) with small batch sizes and re-scheduling; never raise `max_execution_time` as a strategy.
- WP-Cron is request-triggered and unreliable on low-traffic sites — document that production should run `wp cron event run --due-now` via real cron with `DISABLE_WP_CRON`.

### Assets

- Enqueue only where used (`has_block()` for block styles — or rely on `block.json` auto-enqueue which does this for you).
- Scripts to footer (`'in_footer' => true` / `strategy: defer`), styles minimal; one bundled file per context beats many small ones without HTTP/2 guarantees.

### Measuring (before optimizing)

Query Monitor (per-request queries/hooks/HTTP), `SAVEQUERIES` + `$wpdb->queries`, `wp profile` (wp-cli-profile-command) for hook-level timing. Optimize what measurement shows, not what looks slow.
