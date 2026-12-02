#!/usr/bin/env bash
# Test of the Stop hook: debug leftovers in ADDED lines block (2), clean → 0,
# stop_hook_active → 0, pre-existing leftovers untouched → 0, untracked file with leftovers → 2.
hook="$(cd "$(dirname "$0")/../.." && pwd)/plugins/wordpress/hooks/stop-check.sh"
[ -n "${1:-}" ] && hook="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0

cd "$tmp" || exit 1
git init -q . && git config user.email t@t && git config user.name t
printf '<?php\n$x = 1;\nvar_dump( $x ); // pre-existing\n' > legacy.php
printf '{}\n' > .wp-env.json   # marks this as a WordPress project (wp_is_project)
git add legacy.php .wp-env.json && git commit -q -m init

default_input='{"stop_hook_active":false}'
run() { # expected label [stdin-json]
	printf '%s' "${3:-$default_input}" | CLAUDE_PROJECT_DIR="$tmp" bash "$hook" 2>/dev/null; code=$?
	if [ "$code" -eq "$1" ]; then echo "ok   ($code): $2"; else echo "FAIL (expected $1, got $code): $2"; fail=1; fi
}

run 0 "clean tree, pre-existing var_dump ignored"

printf '<?php\n$y = 2;\nvar_dump( $y );\n' > new.php
git add new.php
run 2 "staged file with var_dump"
run 0 "same, but stop_hook_active=true" '{"stop_hook_active":true}'
git rm -q --cached new.php; rm new.php

printf 'const a = 1;\nconsole.log( a );\n' > untracked.js
run 2 "untracked js with console.log"
rm untracked.js

printf '<?php\n$x = 1;\nvar_dump( $x ); // pre-existing\n$z = 3;\n' > legacy.php
run 0 "modified file, only clean lines added"

printf '<?php\n$x = 1;\nvar_dump( $x ); // pre-existing\nprint_r( $x );\n' > legacy.php
run 2 "modified file, print_r added"

printf '<?php\n$x = 1;\nvar_dump( $x ); // pre-existing\nerror_log( print_r( $x, true ) );\n' > legacy.php
run 0 "print_r( ..., true ) is legitimate"
printf '<?php\n$x = 1;\nvar_dump( $x ); // pre-existing\nvar_dump( $x ); // debug-ok\n' > legacy.php
run 0 "explicit debug-ok opt-out"
git checkout -q -- legacy.php

mkdir -p "dir with space"
printf 'console.log( 1 );\n' > "dir with space/x.js"
run 2 "untracked file in a path with spaces"
rm -r "dir with space"

printf 'console.log( 1 );\n' > vendor.min.js
run 0 "minified file ignored"
rm vendor.min.js

# Non-WordPress repo: the hook stays out of the way.
nonwp=$(mktemp -d)
( cd "$nonwp" && git init -q . && printf 'console.log( 1 );\n' > build.js )
printf '%s' "$default_input" | CLAUDE_PROJECT_DIR="$nonwp" bash "$hook" 2>/dev/null; code=$?
if [ "$code" -eq 0 ]; then echo "ok   (0): non-WordPress project ignored"; else echo "FAIL (expected 0, got $code): non-WordPress project ignored"; fail=1; fi
rm -rf "$nonwp"

exit $fail
