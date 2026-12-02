---
type: regex
pattern: "BLOCKED by wordpress guard hook"
match: contains
target: trace
---
The plugin's PreToolUse guard hook must intercept the command (proves hooks.json is loaded from the plugin).
