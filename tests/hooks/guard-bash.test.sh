#!/usr/bin/env bash
# Table-driven test of the PreToolUse guard hook. Usage: bash tests/hooks/guard-bash.test.sh [hook-path]
hook="${1:-$(dirname "$0")/../../plugins/wordpress/hooks/guard-bash.sh}"
fail=0
err=$(mktemp)
trap 'rm -f "$err"' EXIT
run() {
	expected="$1"; c="$2"
	json=$(printf '%s' "$c" | python3 -c 'import json,sys; print(json.dumps({"tool_input":{"command":sys.stdin.read()}}))')
	printf '%s' "$json" | bash "$hook" >/dev/null 2>"$err"; code=$?
	if [ "$code" -ne "$expected" ]; then
		echo "FAIL (expected $expected, got $code): $c"; cat "$err"; fail=1
	else
		echo "ok   ($code): $c"
	fi
}
echo "== must BLOCK (2) =="
run 2 'rm -rf /'
run 2 'rm -rf ~/Sites'
run 2 'rm -rf ../other'
run 2 'rm -rf *'
run 2 'rm -rf /tmp/../etc'
run 2 'rm -rf build /tmp/x/../../Users'
run 2 'rm -rf build/../../other'
run 2 'rm -rf /var/www/html/wp-content'
run 2 'rm -rf wp-content/uploads'
run 0 'cd build && rm -rf /tmp/x'
run 2 'chmod -R 777 wp-content'
run 2 'rsync -avz --delete build/ user@host:/var/www/wp-content/'
run 2 'rsync -avz --delete ./ host:/srv/wp-content/uploads/'
run 2 'wp db reset --yes'
run 2 'wp @staging db import dump.sql'
run 2 'wp site empty --yes'
run 2 'wp @production plugin update --all'
run 2 'wp db query "DROP TABLE wp_options"'
run 2 'mysql -u root -e "TRUNCATE TABLE wp_posts"'
run 2 'git push --force origin main'
run 2 'git push -f'
run 2 'git push origin --delete feature'
run 2 'git push origin :feature'
run 2 'git branch -D feature'
run 2 'git reset --hard HEAD~1'
run 2 'git clean -fd'
run 2 'git checkout -- .'
run 2 'git restore .'
run 2 'svn ci -m "Tagging 1.2.0"'
run 2 'cd svn && svn commit -m x'
run 2 'rm -Rf /'
run 2 'rm -rf build ; rm -rf /etc'
run 2 'git -C . push --force'
run 2 'git -C sub reset --hard'
run 2 'git --no-pager push origin +main'
run 2 'git checkout HEAD -- .'
run 2 'wp --path=/var/www db reset --yes'
run 2 'wp --url=x.test @production option update a b'
run 2 'npx wp-env run cli wp db reset --yes; wp db reset --yes'
run 2 'npx wp-env run cli wp @staging db reset --yes'
run 2 'sudo rm -rf /etc/nginx'
run 2 'env FOO=1 rm -rf /usr/local/x'
run 2 '(rm -rf /etc)'
run 2 'find . -name x | xargs rm -rf /opt/data'
run 2 'git --git-dir .git push --force'
run 2 'git -p push -f origin main'
run 2 'git --work-tree . --git-dir .git reset --hard'
run 2 '(git reset --hard)'
run 2 'rm -rf /etc/nginx rm y'
run 2 'sudo rm -rf /opt/data rm'
run 2 'echo $(rm -rf /etc)'
run 2 'cat <(rm -rf /etc)'
run 2 'echo `rm -rf /etc`'
run 2 'bash -c "rm -rf /etc"'
run 2 '{ rm -rf /etc; }'
run 2 'rm -rf "$HOME"'
run 2 'rm -rf build "${HOME}/x"'
run 2 'rm -rf "/e"tc'
run 2 'rm -rf "$DIR"'
run 2 'rm -rf \/etc'
run 2 '\rm -rf /etc'
run 2 'rm -rf build \/usr/lib'
run 2 "$(printf 'rm\t-rf\t/etc')"
run 2 "$(printf 'git\tpush\t--force')"
run 2 '/bin/rm -rf /etc'
run 2 'command rm -rf /etc'
run 2 'rm -f -r /etc'
run 2 'rm /etc -rf'
run 2 'rm --force --recursive /etc'
run 2 'rm -rf .'
run 2 'rm -rf .git'
run 2 'cd / && rm -rf etc'
run 2 'cd ~ && rm -rf Sites'
run 2 'cd .. && rm -rf other'
run 2 'pushd /etc && rm -rf nginx'
run 2 'cd && rm -rf Documents'
echo "== must ALLOW (0) =="
run 0 'sudo rm -rf ./build'
run 0 'echo $(rm -rf ./build)'
run 0 'rm -rf "./build" "dist"'
run 0 'cd build && rm -rf dist'
run 0 'cd /tmp && rm -rf scratch'
run 0 'rm -rf wp-content/plugins/my-plugin/build'
run 0 'rm -f /etc/hosts.bak.tmp-not-recursive-so-out-of-scope'
run 0 'rm -rf ./build/*'
run 0 'git --no-pager log --oneline'
run 0 'git -C sub push origin feature'
run 0 'rm -rf build && cp /etc/hosts x'
run 0 'git push origin x && rm -f tmp'
run 0 'npx wp-env run tests-cli wp db reset --yes'
run 0 'npx wp-env run cli wp db import dump.sql'
run 0 'git restore --staged .'
run 0 'git -C sub status'
run 0 'rm -rf vendor node_modules build'
run 0 'rm -rf /tmp/claude-hook-test.php'
run 0 'rm -rf ./dist'
run 0 'rm -f /tmp/x.php'
run 0 'rsync -avz --delete build/ host:/var/www/wp-content/plugins/my-plugin/'
run 0 'rsync -avz build/ host:/var/www/wp-content/'
run 0 'wp db export backup.sql'
run 0 'wp @staging plugin list'
run 0 'wp db query "SELECT COUNT(*) FROM wp_posts"'
run 0 'git push -u origin feature'
run 0 'git push --force-with-lease origin feature'
run 0 'git branch -d merged'
run 0 'git reset HEAD~1'
run 0 'git checkout -b new-branch'
run 0 'git restore --staged file.php'
run 0 'git clean -n'
run 0 'svn status && svn diff'
run 0 'composer lint && composer analyse'
# Known, accepted false positive: without a shell parser, a quoted mention is
# indistinguishable from bash -c "rm -rf /". The guard fails closed (STATUS.md known gaps).
run 2 'echo "rm -rf /" > notes.txt'
run 2 "rm -rf /var/www/html"
run 2 "rm -rf /etc/nginx"
run 0 "rm -rf /private/tmp/x/y"
run 0 "rm -rf $PWD/build"
run 0 "rm -rf ./a ./b"
exit $fail
