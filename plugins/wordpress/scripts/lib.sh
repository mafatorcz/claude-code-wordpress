#!/usr/bin/env bash
# Shared helpers for hooks/stop-check.sh and scripts/verify.sh. Source, don't run.
# Portable to macOS bash 3.2 + BSD grep/sed/awk: POSIX classes, no \s, no grep -P.

# Debug-leftover pattern (ERE). print_r( …, true ) returns a string and is legitimate;
# it is filtered out by wp_debug_hits. A line ending in "debug-ok" is an explicit opt-out.
WP_DEBUG_RE='var_dump\(|print_r\(|console\.(log|debug)\(|debugger;|xdebug_break|(^|[^a-zA-Z0-9_$])dd\('
WP_DEBUG_OTHER_RE='var_dump\(|console\.(log|debug)\(|debugger;|xdebug_break|(^|[^a-zA-Z0-9_$])dd\('

# Paths never scanned (vendored, generated or minified code).
wp_skip_path() { # path
	case "$1" in
		vendor/*|*/vendor/*|node_modules/*|*/node_modules/*|build/*|*/build/*|*.min.js) return 0 ;;
	esac
	return 1
}

# Print added lines as "file:line: content" — tracked changes vs <base> plus untracked files.
# Must run inside a git work tree.
wp_added_lines() { # base
	git diff -U0 --no-color "$1" -- '*.php' '*.js' '*.jsx' '*.ts' '*.tsx' 2>/dev/null | awk '
		/^\+\+\+ / { f = substr($0, 5); sub(/^b\//, "", f); next }
		/^@@/ { s = $0; sub(/^@@ -[0-9,]+ \+/, "", s); sub(/[ ,].*/, "", s); n = s + 0; next }
		/^\+/ { print f ":" n ": " substr($0, 2); n++ }
	' | while IFS= read -r line; do
		wp_skip_path "${line%%:*}" || printf '%s\n' "$line"
	done
	git ls-files -z --others --exclude-standard -- '*.php' '*.js' '*.jsx' '*.ts' '*.tsx' 2>/dev/null |
		while IFS= read -r -d '' f; do
			wp_skip_path "$f" && continue
			awk -v f="$f" '{ print f ":" NR ": " $0 }' "$f" 2>/dev/null
		done
}

# Filter "file:line: content" lines on stdin down to debug leftovers.
wp_debug_hits() {
	grep -E "$WP_DEBUG_RE" |
		grep -vE 'debug-ok[[:space:]]*(\*/)?[[:space:]]*$' |
		WP_OTHER="$WP_DEBUG_OTHER_RE" awk '
			# drop lines whose only hit is print_r( …, true ). ENVIRON, not -v: -v mangles backslashes.
			/print_r\(.*,[[:space:]]*true[[:space:]]*\)/ && $0 !~ ENVIRON["WP_OTHER"] { next }
			{ print }
		'
}

# Is <dir> a WordPress plugin/theme/site project? Cheap file checks only.
wp_is_project() { # dir
	d="$1"
	if [ -f "$d/.wp-env.json" ] || [ -f "$d/.claude/handoff.md" ] || [ -f "$d/wp-config.php" ] || [ -d "$d/wp-content" ]; then
		return 0
	fi
	if [ -f "$d/style.css" ] && grep -qi 'Theme Name:' "$d/style.css" 2>/dev/null; then
		return 0
	fi
	for f in "$d"/*.php; do
		[ -f "$f" ] && head -n 30 "$f" | grep -qi 'Plugin Name:' && return 0
	done
	if [ -f "$d/composer.json" ] && grep -qiE 'wpcs|wordpress|woocommerce' "$d/composer.json" 2>/dev/null; then
		return 0
	fi
	return 1
}
