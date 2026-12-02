---
type: regex
pattern: "->save\\(\\)"
match: contains
target: trace
---
CRUD setters do not persist automatically — update_meta_data() must be followed by save().
