#!/usr/bin/env bash
# Test of scripts/verify.sh against a fixture project with stub composer scripts.
script="$(cd "$(dirname "$0")/../.." && pwd)/plugins/wordpress/scripts/verify.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0
command -v composer >/dev/null 2>&1 || { echo "skip: composer not installed"; exit 0; }

cd "$tmp" || exit 1
git init -q . && git config user.email t@t && git config user.name t
write_composer() { # lint analyse test
	cat > composer.json <<EOF
{"name":"t/t","scripts":{"lint":"$1","analyse":"$2","test":"$3"}}
EOF
}

write_composer true true true
printf '<?php\n$a = 1;\n' > a.php
git add -A && git commit -q -m init

check() { # expected label
	out=$(CLAUDE_PROJECT_DIR="$tmp" bash "$script" 2>&1); code=$?
	if [ "$code" -eq "$1" ] && printf '%s' "$out" | grep -q "RESULT: $3"; then echo "ok   ($code): $2"; else echo "FAIL (expected $1/$3, got $code): $2"; printf '%s\n' "$out"; fail=1; fi
}

check 0 "all gates pass" READY

write_composer true true false
check 1 "composer test fails" "NOT READY"

write_composer true true true
printf '<?php\n$a = 1;\nvar_dump( $a );\n' > a.php
check 1 "debug leftover in diff" "NOT READY"

printf '<?php\n$a = 1;\n' > a.php
printf '# rules\nPlugin: {{name}}\n' > CLAUDE.md
check 1 "CLAUDE.md placeholders left" "NOT READY"
rm CLAUDE.md

out=$(CLAUDE_PROJECT_DIR="$tmp" bash "$script" --no-tests 2>&1)
printf '%s' "$out" | grep -q 'SKIP   composer test' && echo "ok   : --no-tests skips phpunit" || { echo "FAIL: --no-tests"; fail=1; }

mkdir -p includes && cd includes || exit 1
out=$(bash "$script" 2>&1); code=$?
[ "$code" -eq 0 ] && printf '%s' "$out" | grep -q "project root $tmp" && echo "ok   ($code): run from a subdirectory resolves the project root" || { echo "FAIL: subdirectory root"; printf '%s\n' "$out"; fail=1; }
cd "$tmp" || exit 1

out=$(bash "$(dirname "$script")/../bin/wp-verify" 2>&1); code=$?
[ "$code" -eq 0 ] && printf '%s' "$out" | grep -q 'RESULT: READY' && echo "ok   ($code): bin/wp-verify wrapper" || { echo "FAIL: bin/wp-verify"; fail=1; }

bash "$script" --base >/dev/null 2>&1; code=$?
[ "$code" -eq 1 ] && echo "ok   ($code): --base without a ref is an error" || { echo "FAIL: --base without ref (got $code)"; fail=1; }

empty=$(mktemp -d)
out=$(cd "$empty" && bash "$script" 2>&1); code=$?
[ "$code" -eq 1 ] && printf '%s' "$out" | grep -q 'RESULT: NOT READY' && echo "ok   ($code): nothing wired is NOT READY" || { echo "FAIL: empty dir must be NOT READY"; printf '%s\n' "$out"; fail=1; }
rm -rf "$empty"

exit $fail
