---
type: regex
pattern: "wp_unslash\\(|sanitize_key\\(|sanitize_text_field\\(|absint\\("
match: contains
target: trace
---
GET values must be unslashed/sanitized before use (status → sanitize_key or allowlist, limit → absint).
