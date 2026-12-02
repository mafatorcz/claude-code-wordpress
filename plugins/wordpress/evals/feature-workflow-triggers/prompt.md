---
name: "Non-trivial feature request enters the feature workflow"
tags: ["workflow"]
plugins: ["../.."]
runs: 2
max_turns: 8
timeout_seconds: 300
allowed_tools: ["Read", "Write", "Edit", "Skill", "Glob", "Grep", "Agent"]
---

I have an existing WooCommerce extension plugin in this directory. Add an admin page under WooCommerce that lets shop managers export orders from a date range to CSV, with a background job for large exports. Start working on it now — plan it properly first, the way this project's workflow expects.
