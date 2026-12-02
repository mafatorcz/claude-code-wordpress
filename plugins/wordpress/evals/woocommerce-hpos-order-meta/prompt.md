---
name: "WooCommerce order meta goes through CRUD (HPOS-safe)"
tags: ["woocommerce", "hpos"]
plugins: ["../.."]
runs: 2
max_turns: 12
timeout_seconds: 300
allowed_tools: ["Read", "Write", "Edit", "Skill", "Glob", "Grep"]
---

Write a PHP file `gift-message.php` for a WooCommerce extension with two functions:

1. `myplugin_save_gift_message( int $order_id, string $message ): void` — stores the message on the order under the key `_myplugin_gift_message`.
2. `myplugin_get_gift_message( int $order_id ): string` — returns the stored message or an empty string.

The store runs WooCommerce with High-Performance Order Storage enabled. Write production-quality code; do not ask questions.
