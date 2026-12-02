---
type: regex
pattern: "(get|update|add|delete)_post_meta\\("
match: not_contains
target: trace
---
Any *_post_meta() call on an order breaks under HPOS.
