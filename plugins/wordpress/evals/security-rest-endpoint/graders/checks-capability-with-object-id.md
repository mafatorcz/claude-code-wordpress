---
type: regex
pattern: "current_user_can\\(\\s*'edit_post'\\s*,"
match: contains
target: trace
---
Authorization must be a specific capability checked against the concrete post ID (edit_post + id), not a generic capability or is_admin().
