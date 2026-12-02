---
type: regex
pattern: "\\$wpdb->prepare\\("
match: contains
target: trace
---
Every SQL statement with variables goes through $wpdb->prepare().
