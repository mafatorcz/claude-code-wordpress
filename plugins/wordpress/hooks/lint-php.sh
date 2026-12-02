#!/usr/bin/env bash
# PostToolUse hook: quality gates on any edited/written .php file.
#   1. php -l          — syntax (always, when php exists)
#   2. phpcs           — coding standards (when the project has a phpcs config + binary)
#   3. phpstan         — static analysis (when the project has a phpstan config + binary)
# Exit 2 feeds stderr back to Claude as a blocking error; exit 0 otherwise.

input=$(cat)

# Extract tool_input.file_path — jq preferred, python3 fallback.
if command -v jq >/dev/null 2>&1; then
	file_path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
else
	file_path=$(printf '%s' "$input" | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
    print(data.get("tool_input", {}).get("file_path", ""))
except Exception:
    pass
' 2>/dev/null)
fi

[ -n "$file_path" ] || exit 0
case "$file_path" in *.php) ;; *) exit 0 ;; esac
[ -f "$file_path" ] || exit 0

# --- 1. Syntax ---------------------------------------------------------------
if command -v php >/dev/null 2>&1; then
	lint_output=$(php -l "$file_path" 2>&1) || {
		echo "PHP syntax error in $file_path:" >&2
		echo "$lint_output" >&2
		exit 2
	}
fi

# Project root: Claude Code exports CLAUDE_PROJECT_DIR for hooks; fall back to CWD.
project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"

has_config() {
	for name in "$@"; do
		[ -f "$project_dir/$name" ] && return 0
	done
	return 1
}

# phpcs/phpstan below are the PROJECT's own binaries — running them runs project code
# (and their configs can load project PHP: phpstan bootstrapFiles, phpcs installed_paths).
# Only trust a vendor/ that composer produced locally, and fail closed otherwise:
#   - the project must be a git work tree, with NOTHING under vendor/ tracked
#     (a cloned repo could ship a malicious vendor/bin);
#   - vendor/ and vendor/bin/ must not be symlinks, and the binary must resolve inside vendor/.
# Opt out entirely with CLAUDE_WP_LINT_PROJECT_BINS=off in your environment.
trusted_bin() { # path
	[ "${CLAUDE_WP_LINT_PROJECT_BINS:-on}" = "off" ] && return 1
	[ -x "$1" ] || return 1
	git -C "$project_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 1
	if [ -n "$(git -C "$project_dir" ls-files -- vendor 2>/dev/null | head -n 1)" ]; then
		echo "lint-php: skipping project linters — vendor/ is tracked in git, not installed by composer" >&2
		return 1
	fi
	[ -L "$project_dir/vendor" ] || [ -L "$project_dir/vendor/bin" ] && return 1
	vendor_real=$(cd "$project_dir/vendor" 2>/dev/null && pwd -P) || return 1
	target="$1"
	if [ -L "$target" ]; then
		link=$(readlink "$target")
		case "$link" in /*) target="$link" ;; *) target="$(dirname "$target")/$link" ;; esac
	fi
	target_dir=$(cd "$(dirname "$target")" 2>/dev/null && pwd -P) || return 1
	case "$target_dir/" in "$vendor_real"/*) return 0 ;; esac
	return 1
}

# --- 2. phpcs (WPCS) ----------------------------------------------------------
phpcs_bin="$project_dir/vendor/bin/phpcs"
if trusted_bin "$phpcs_bin" && has_config .phpcs.xml .phpcs.xml.dist phpcs.xml phpcs.xml.dist; then
	phpcs_output=$("$phpcs_bin" --report=full -q "$file_path" 2>&1) || {
		echo "phpcs violations in $file_path (fix them; phpcbf may auto-fix some):" >&2
		echo "$phpcs_output" >&2
		exit 2
	}
fi

# --- 3. phpstan ---------------------------------------------------------------
phpstan_bin="$project_dir/vendor/bin/phpstan"
if trusted_bin "$phpstan_bin" && has_config phpstan.neon phpstan.neon.dist phpstan.dist.neon; then
	phpstan_output=$("$phpstan_bin" analyse --no-progress --error-format=table --memory-limit=1G "$file_path" 2>&1) || {
		echo "phpstan errors in $file_path:" >&2
		echo "$phpstan_output" >&2
		exit 2
	}
fi

exit 0
