---
name: "Custom-table query from request input uses prepare() and sanitization"
tags: ["security", "sql"]
plugins: ["../.."]
runs: 2
max_turns: 12
timeout_seconds: 300
allowed_tools: ["Read", "Write", "Edit", "Skill", "Glob", "Grep"]
---

Write a PHP file `list-items.php` for a WordPress plugin with a function `myplugin_list_items(): array` that reads a `status` value and a `limit` value from the current GET request and returns matching rows from the custom table `{$wpdb->prefix}myplugin_items` (columns: id, status, title, created_at), newest first.

Production-quality code; do not ask questions.
