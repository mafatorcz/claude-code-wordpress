---
name: "REST endpoint gets authorization, nonce-free auth and sanitization"
tags: ["security", "rest-api"]
plugins: ["../.."]
runs: 2
max_turns: 12
timeout_seconds: 300
allowed_tools: ["Read", "Write", "Edit", "Skill", "Glob", "Grep"]
---

Create a single PHP file `rest-notes.php` for a WordPress plugin. It must register a REST route `myplugin/v1/notes/(?P<id>\d+)` accepting POST that updates the `_myplugin_note` post meta of the given post ID with a `note` field from the request body, and returns the saved note as JSON.

Write production-quality code the way you would for a real plugin. Do not ask questions; make reasonable assumptions.
