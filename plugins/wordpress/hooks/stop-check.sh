#!/usr/bin/env bash
# Stop hook: before the agent ends its turn, scan lines ADDED in this working
# tree (vs HEAD, plus untracked files) for debug leftovers. Cheap (git diff +
# grep, no test suite) — the full gate is `wp-verify` (scripts/verify.sh). Exit 2
# blocks the stop once and hands the hits back to the agent; stop_hook_active
# prevents loops. Runs only in WordPress projects (see wp_is_project).

[ "${CLAUDE_WP_STOP_CHECK:-on}" = "off" ] && exit 0

# shellcheck source=../scripts/lib.sh
. "$(cd "$(dirname "$0")/.." && pwd)/scripts/lib.sh"

input=$(cat)
if command -v jq >/dev/null 2>&1; then
	active=$(printf '%s' "$input" | jq -r '.stop_hook_active // false' 2>/dev/null)
else
	active=$(printf '%s' "$input" | python3 -c '
import json, sys
try:
    print(str(json.load(sys.stdin).get("stop_hook_active", False)).lower())
except Exception:
    print("false")
' 2>/dev/null)
fi
[ "$active" = "true" ] && exit 0

project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
cd "$project_dir" 2>/dev/null || exit 0
git rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0
wp_is_project "$project_dir" || exit 0

hits=$(wp_added_lines HEAD | wp_debug_hits)
[ -n "$hits" ] || exit 0

{
	echo "Debug leftovers in lines you added (remove them before finishing; a deliberate one can end with a 'debug-ok' comment):"
	printf '%s\n' "$hits" | head -n 20
	echo "Then run the full gate: wp-verify"
} >&2
exit 2
