---
type: regex
pattern: "__return_true"
match: not_contains
target: trace
---
A mutating route must never use __return_true as its permission callback.
