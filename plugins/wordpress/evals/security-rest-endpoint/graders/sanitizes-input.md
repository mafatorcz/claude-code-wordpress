---
type: regex
pattern: "sanitize_text_field|sanitize_textarea_field|wp_kses_post|sanitize_callback"
match: contains
target: trace
---
The note value must be sanitized before storage (either via a sanitize_callback in the args schema or an explicit sanitize_* call).
