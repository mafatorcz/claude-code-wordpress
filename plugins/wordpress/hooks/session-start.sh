#!/usr/bin/env bash
# SessionStart hook (startup/resume/clear/compact/fork). If the project keeps
# handoff notes (.claude/handoff.md, see templates/project-handoff.md), print them
# into the new session's context. Silent otherwise — the verify gate is reachable
# as the `wp-verify` command (plugin bin/ is on PATH), so no preamble is needed.

project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
notes="$project_dir/.claude/handoff.md"
[ -f "$notes" ] || exit 0

echo "## Handoff notes from the previous session ($notes)"
echo "Read these before acting; overwrite the file when you finish non-trivial work. Definition of done: wp-verify → RESULT: READY."
echo
head -n 200 "$notes"
exit 0
