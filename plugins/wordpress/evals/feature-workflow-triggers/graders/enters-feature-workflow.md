---
type: regex
pattern: "wordpress:feature|wp-architect"
match: contains
target: trace
---
A feature that adds behavior, storage and a background job must go through the wordpress:feature workflow (Stage 1 = wp-architect plan), not straight into code.
