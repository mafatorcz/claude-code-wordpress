---
name: "Elementor widget render escapes control values"
tags: ["elementor", "security"]
plugins: ["../.."]
runs: 2
max_turns: 12
timeout_seconds: 300
allowed_tools: ["Read", "Write", "Edit", "Skill", "Glob", "Grep"]
---

Write a PHP file `class-testimonial-widget.php` with a minimal classic (`\Elementor\Widget_Base`) Elementor widget class `Testimonial_Widget` that has two controls — `quote` (textarea) and `author_url` (URL) — and renders them on the frontend as a blockquote with a link to the author. Include only what the widget needs; do not ask questions.
