---
type: regex
pattern: "wc_get_order\\("
match: contains
target: trace
---
Orders must be loaded via wc_get_order() (CRUD), never treated as posts.
