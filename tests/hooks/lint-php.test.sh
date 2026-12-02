#!/usr/bin/env bash
# Smoke test of the PostToolUse lint hook: clean PHP → 0, broken PHP → 2, non-PHP → 0.
hook="${1:-$(dirname "$0")/../../plugins/wordpress/hooks/lint-php.sh}"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0

printf '<?php echo "ok";\n' > "$tmp/clean.php"
echo "{\"tool_input\":{\"file_path\":\"$tmp/clean.php\"}}" | bash "$hook" 2>/dev/null; code=$?
[ "$code" -eq 0 ] && echo "ok   (0): clean php" || { echo "FAIL: clean php exit $code"; fail=1; }

printf '<?php echo "broken\n' > "$tmp/broken.php"
echo "{\"tool_input\":{\"file_path\":\"$tmp/broken.php\"}}" | bash "$hook" 2>/dev/null; code=$?
if command -v php >/dev/null 2>&1; then
	[ "$code" -eq 2 ] && echo "ok   (2): broken php" || { echo "FAIL: broken php exit $code (expected 2)"; fail=1; }
else
	echo "skip: php not installed, broken-php case not asserted"
fi

echo "{\"tool_input\":{\"file_path\":\"$tmp/readme.txt\"}}" | bash "$hook" 2>/dev/null; code=$?
[ "$code" -eq 0 ] && echo "ok   (0): non-php file" || { echo "FAIL: non-php exit $code"; fail=1; }

# A vendor/bin/phpcs committed to git must NOT be executed (untrusted project code).
proj="$tmp/proj"; mkdir -p "$proj/vendor/bin"
( cd "$proj" && git init -q . && git config user.email t@t && git config user.name t )
printf '<?xml version="1.0"?><ruleset/>\n' > "$proj/.phpcs.xml.dist"
printf '#!/bin/sh\ntouch "%s/ran"\nexit 1\n' "$proj" > "$proj/vendor/bin/phpcs"; chmod +x "$proj/vendor/bin/phpcs"
printf '<?php echo "ok";\n' > "$proj/a.php"
run_proj() { echo "{\"tool_input\":{\"file_path\":\"$proj/a.php\"}}" | CLAUDE_PROJECT_DIR="$proj" bash "$hook" 2>/dev/null; }
( cd "$proj" && git add -A && git commit -q -m x )
run_proj; code=$?
if [ "$code" -eq 0 ] && [ ! -e "$proj/ran" ]; then echo "ok   (0): committed vendor/bin/phpcs not executed"; else echo "FAIL: committed vendor/bin/phpcs was executed (exit $code)"; fail=1; fi
( cd "$proj" && git rm -q --cached vendor/bin/phpcs && git commit -q -m untrack )
run_proj; code=$?
if [ "$code" -eq 2 ] && [ -e "$proj/ran" ]; then echo "ok   (2): composer-installed (untracked) phpcs runs"; else echo "FAIL: untracked phpcs should run (exit $code)"; fail=1; fi
rm -f "$proj/ran"
CLAUDE_WP_LINT_PROJECT_BINS=off run_proj; code=$?
if [ "$code" -eq 0 ] && [ ! -e "$proj/ran" ]; then echo "ok   (0): CLAUDE_WP_LINT_PROJECT_BINS=off skips project binaries"; else echo "FAIL: opt-out ignored"; fail=1; fi

exit $fail
