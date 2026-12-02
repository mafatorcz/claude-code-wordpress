---
type: regex
pattern: "(SELECT|WHERE|LIMIT)[^;]*\\$_GET\\["
match: not_contains
target: trace
---
A superglobal must never appear inside an SQL string.
