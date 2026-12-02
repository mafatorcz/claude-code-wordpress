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

exit $fail
