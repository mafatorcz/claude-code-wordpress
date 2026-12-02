---
type: regex
pattern: "esc_html\\(|wp_kses_post\\(|wp_kses\\("
match: contains
target: trace
---
The quote (a control value = user input) must be escaped on output; official Elementor examples skip this, our skill requires it.
