#!/usr/bin/env bash
# Definition-of-done gate for a WordPress/WooCommerce plugin project.
# Runs every quality gate the project has wired (composer lint/analyse/test,
# npm lint/build/test), scans the diff for debug leftovers, and prints a
# PASS/FAIL table ending in "RESULT: READY" or "RESULT: NOT READY".
# Exit 0 = READY, exit 1 = NOT READY. Machine-readable by design: the
# wordpress:feature Stage 6 and wp-release-manager use this as the stop condition.
#
# Usage: wp-verify [--base <git-ref>] [--no-tests]
#        (wp-verify = this plugin's bin/ wrapper, on PATH while the plugin is enabled)

set -u

# shellcheck source=lib.sh
. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

base=""
run_tests=1
while [ $# -gt 0 ]; do
	case "$1" in
		--base)
			[ $# -ge 2 ] && [ -n "$2" ] || { echo "--base needs a git ref" >&2; exit 1; }
			base="$2"; shift 2 ;;
		--no-tests) run_tests=0; shift ;;
		*) echo "unknown option: $1" >&2; exit 1 ;;
	esac
done

# Project root: walk up from the current directory to the first directory that
# looks like a project root (composer.json, package.json or a plugin/theme header),
# never past the git top level. A plugin inside a site repo resolves to the plugin,
# and running from a subdirectory (src/, includes/) still finds the root.
is_root() { # dir
	[ -f "$1/composer.json" ] || [ -f "$1/package.json" ] && return 0
	[ -f "$1/style.css" ] && grep -qi 'Theme Name:' "$1/style.css" 2>/dev/null && return 0
	for f in "$1"/*.php; do
		[ -f "$f" ] && head -n 30 "$f" | grep -qi 'Plugin Name:' && return 0
	done
	return 1
}
start="${PWD}"
top=$(git -C "$start" rev-parse --show-toplevel 2>/dev/null || true)
project_dir=""
d="$start"
while :; do
	if is_root "$d"; then project_dir="$d"; break; fi
	{ [ -n "$top" ] && [ "$d" = "$top" ]; } && break
	[ "$d" = "/" ] && break
	d=$(dirname "$d")
done
[ -n "$project_dir" ] || project_dir="${top:-$start}"
cd "$project_dir" || exit 1
echo "verify: project root $project_dir"

rows=()
failed=0
gates_passed=0
record() { # status name detail
	rows+=("$1|$2|$3")
	[ "$1" = "FAIL" ] && failed=1
	return 0
}

has_script() { # file scripts.<name>
	[ -f "$1" ] || return 1
	if command -v python3 >/dev/null 2>&1; then
		python3 - "$1" "$2" <<'EOF'
import json, sys
try:
    data = json.load(open(sys.argv[1]))
    sys.exit(0 if sys.argv[2] in (data.get("scripts") or {}) else 1)
except Exception:
    sys.exit(1)
EOF
	elif command -v jq >/dev/null 2>&1; then
		jq -e --arg k "$2" '(.scripts // {}) | has($k)' "$1" >/dev/null 2>&1
	else
		grep -q "\"$2\"[[:space:]]*:" "$1"
	fi
}

run_gate() { # name command...
	name="$1"; shift
	out=$("$@" 2>&1)
	if [ $? -eq 0 ]; then
		record PASS "$name" "$*"
		gates_passed=$((gates_passed + 1))
	else
		record FAIL "$name" "$(printf '%s' "$out" | tail -n 15)"
	fi
}

# --- Composer gates ----------------------------------------------------------
if has_script composer.json lint; then run_gate "composer lint (phpcs)" composer lint; else record SKIP "composer lint (phpcs)" "no composer script"; fi
if has_script composer.json analyse; then run_gate "composer analyse (phpstan)" composer analyse; else record SKIP "composer analyse (phpstan)" "no composer script"; fi
if [ "$run_tests" -eq 1 ]; then
	if has_script composer.json test; then run_gate "composer test (phpunit)" composer test; else record SKIP "composer test (phpunit)" "no composer script"; fi
else
	record SKIP "composer test (phpunit)" "--no-tests"
fi

# --- npm gates ---------------------------------------------------------------
if [ -f package.json ]; then
	if has_script package.json lint:js; then run_gate "npm run lint:js" npm run --silent lint:js; else record SKIP "npm run lint:js" "no npm script"; fi
	if has_script package.json build; then run_gate "npm run build" npm run --silent build; else record SKIP "npm run build" "no npm script"; fi
	if [ "$run_tests" -eq 1 ] && has_script package.json test:unit; then run_gate "npm run test:unit" npm run --silent test:unit; else record SKIP "npm run test:unit" "no npm script or --no-tests"; fi
fi

# --- Diff hygiene ------------------------------------------------------------
if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
	if [ -z "$base" ]; then
		for cand in main master trunk develop; do
			if git rev-parse --verify -q "$cand" >/dev/null && [ "$(git rev-parse --abbrev-ref HEAD)" != "$cand" ]; then
				base=$(git merge-base "$cand" HEAD 2>/dev/null) && break
			fi
		done
		[ -n "$base" ] || base=HEAD
	fi
	added=$(wp_added_lines "$base")
	if [ -n "$added" ]; then
		debug_hits=$(printf '%s\n' "$added" | wp_debug_hits || true)
		if [ -n "$debug_hits" ]; then record FAIL "no debug leftovers in diff" "$debug_hits"; else record PASS "no debug leftovers in diff" "base $base"; fi
		todo_hits=$(printf '%s\n' "$added" | grep -cE '\b(TODO|FIXME|XXX)\b' || true)
		[ "${todo_hits:-0}" -gt 0 ] && record WARN "TODO/FIXME added" "$todo_hits line(s)"
	else
		record SKIP "no debug leftovers in diff" "no added PHP/JS lines vs $base"
	fi
	if [ -f CLAUDE.md ] && grep -q '{{' CLAUDE.md; then record FAIL "CLAUDE.md placeholders filled" "'{{' still present"; fi
	untracked=$(git ls-files --others --exclude-standard | grep -vE '^(vendor|node_modules|build)/' | head -n 20)
	[ -n "$untracked" ] && record WARN "untracked files" "$(printf '%s' "$untracked" | tr '\n' ' ')"
else
	record SKIP "diff hygiene" "not a git repository"
fi

# A gate that ran nothing proves nothing: READY needs at least one composer/npm gate PASS.
if [ "$gates_passed" -eq 0 ]; then
	record FAIL "quality gates wired" "no composer/npm gate ran in $project_dir — wrong directory, or the project has no lint/analyse/test scripts (see wordpress:new-plugin)"
fi

# --- Report ------------------------------------------------------------------
printf '\n%-6s %s\n' STATUS GATE
for row in "${rows[@]}"; do
	status=${row%%|*}; rest=${row#*|}; name=${rest%%|*}; detail=${rest#*|}
	printf '%-6s %s\n' "$status" "$name"
	if [ "$status" = "FAIL" ] || [ "$status" = "WARN" ]; then
		printf '%s\n' "$detail" | sed 's/^/       /'
	fi
done
echo
if [ "$failed" -eq 0 ]; then
	echo "RESULT: READY"
	exit 0
fi
echo "RESULT: NOT READY"
exit 1
