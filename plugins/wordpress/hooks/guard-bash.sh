#!/usr/bin/env bash
# PreToolUse hook (matcher: Bash): deny-list of commands that destroy data or
# publish irreversibly. Exit 2 = blocked (stderr goes back to the agent);
# exit 0 = allowed. The hook is a tripwire, not a sandbox: it tells the agent
# to hand the command to a human instead of running it.
#
# Disable for one session by exporting CLAUDE_WP_GUARD=off in YOUR shell or
# settings.json "env" — the agent cannot set it from inside a Bash command.

[ "${CLAUDE_WP_GUARD:-on}" = "off" ] && exit 0

input=$(cat)

if command -v jq >/dev/null 2>&1; then
	cmd=$(printf '%s' "$input" | jq -r '.tool_input.command // empty' 2>/dev/null)
else
	cmd=$(printf '%s' "$input" | python3 -c '
import json, sys
try:
    data = json.load(sys.stdin)
    print(data.get("tool_input", {}).get("command", ""))
except Exception:
    pass
' 2>/dev/null)
fi

[ -n "$cmd" ] || exit 0

deny() {
	echo "BLOCKED by wordpress guard hook: $1" >&2
	echo "Command: $cmd" >&2
	echo "This action is destructive or irreversible. Do not retry or work around it — explain to the user what you want to run and why, and let them run it (or export CLAUDE_WP_GUARD=off for this session)." >&2
	exit 2
}

# Normalise: every whitespace character (tab, CR, VT, FF, newline) becomes a space and
# runs collapse, so the regexes below — which use ' ' — see what bash would split on.
flat=$(printf '%s' "$cmd" | tr '\n\t\r\v\f' '     ' | tr -s ' ')

# --- Filesystem --------------------------------------------------------------
# Recursive rm is checked word by word, per command segment (split on ; & |), the way
# bash would see the words — not by regex over the raw string:
#   - quotes are deleted (adjacent parts join), backslash escapes removed (\/etc → /etc),
#     substitution/subshell openers ( ) ` { } < > ! become separators ("$(rm" → "rm");
#   - an rm is any word whose basename is rm (rm, /bin/rm, \rm), behind any wrapper
#     (sudo, env, xargs, nohup…);
#   - it is recursive if ANY later word is -…r/R… or --recursive (GNU rm takes options
#     anywhere, e.g. rm -f -r x, rm x -rf);
#   - every operand after the first rm is checked; `--` ends options.
# Then: no variables/~ (unverifiable), no .., no root/home/glob/wp-content/., no absolute
# path outside the project and temp dirs, and no relative path after a cd that leaves
# the project. Fail closed whenever something can't be resolved. Still a tripwire, not
# a shell parser — see SECURITY.md.
project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
under_safe_root() { # path → 0 if inside the project or a temp dir
	case "$1" in
		/tmp/*|/private/tmp/*|/var/folders/*|"$project_dir"/*) return 0 ;;
	esac
	return 1
}
if printf '%s' "$flat" | grep -q 'rm'; then
	cwd_unsafe=0 # set once a cd/pushd/popd moved outside the project (relative paths unknown)
	while IFS= read -r seg; do
		words=$(printf '%s' "$seg" | tr -d '"'"'"'' | sed -E 's/\\(.)/\1/g; s/\\$//' | tr '()`{}<>!' '        ')
		set -f # no glob expansion while splitting words
		# shellcheck disable=SC2086
		set -- $words
		set +f
		# 1. directory changes in this segment
		prev=""
		for tok in "$@"; do
			case "$prev" in
				cd)
					case "$tok" in
						*'$'*|'~'*|-*|*..*) cwd_unsafe=1 ;;
						/*) under_safe_root "$tok/" || cwd_unsafe=1 ;;
					esac ;;
			esac
			case "$tok" in pushd|popd) cwd_unsafe=1 ;; esac
			prev="$tok"
		done
		[ "$prev" = "cd" ] && cwd_unsafe=1 # bare cd → $HOME
		# 2. find the first rm and decide whether it is recursive
		found=0; recursive=0; ops=""
		end_opts=0
		for tok in "$@"; do
			if [ "$found" -eq 0 ]; then
				[ "${tok##*/}" = "rm" ] && found=1
				continue
			fi
			if [ "$end_opts" -eq 0 ]; then
				case "$tok" in
					--) end_opts=1; continue ;;
					--recursive) recursive=1; continue ;;
					--*) continue ;;
					-*[rR]*) recursive=1; continue ;;
					-*) continue ;;
				esac
			fi
			ops="$ops $tok"
		done
		[ "$found" -eq 1 ] && [ "$recursive" -eq 1 ] || continue
		# 3. check every operand
		[ -n "$ops" ] || deny "rm -r whose arguments could not be parsed: $seg"
		set -f
		# shellcheck disable=SC2086
		for tok in $ops; do
			case "$tok" in
				# Variables and ~ expand at run time — the target can't be checked, so fail closed.
				*'$'*|'~'*) deny "rm -r on a path with a variable or ~ (target cannot be verified): $tok" ;;
				# A '..' segment anywhere defeats the prefix allowlist (/tmp/../etc).
				..|../*|*/..|*/../*) deny "rm -r on a path with a parent-directory segment: $tok" ;;
				'*'|'./*'|'.'|'./'|.git|./.git|.git/) deny "rm -r on the whole working directory, a bare glob or .git: $tok" ;;
				*wp-content|*wp-content/|*wp-content/uploads|*wp-content/uploads/|*wp-content/plugins|*wp-content/plugins/|*wp-content/themes|*wp-content/themes/)
					deny "rm -r on a wp-content directory: $tok" ;;
				"$project_dir"|"$project_dir"/) deny "rm -r on the project root: $tok" ;;
				/*) under_safe_root "$tok" || deny "rm -r on an absolute path outside the project and temp dirs: $tok" ;;
				*) [ "$cwd_unsafe" -eq 1 ] && deny "rm -r on a relative path after cd left the project: $tok" ;;
			esac
		done
		set +f
	done < <(printf '%s\n' "$flat" | tr ';&|' '\n\n\n')
fi
if printf '%s' "$flat" | grep -Eq '(^|[;&| ])chmod +(-R|--recursive) +[0-7]*777'; then
	deny "chmod -R 777"
fi

# --- rsync --delete against shared WordPress state ---------------------------
if printf '%s' "$flat" | grep -Eq '(^|[;&| ])rsync ' && printf '%s' "$flat" | grep -Eq -- '--delete'; then
	if printf '%s' "$flat" | grep -Eq '(wp-content/?("| |$)|wp-content/uploads|wp-content/plugins/?("| |$)|wp-content/themes/?("| |$))'; then
		deny "rsync --delete against wp-content (would wipe uploads/other plugins); rsync --delete is only allowed inside this plugin's own directory"
	fi
fi

# --- WP-CLI / database -------------------------------------------------------
# wp accepts an @alias and global --options (--path=, --url=, --ssh=…) before the subcommand.
wp_re='(^|[;&| ])wp +(@[a-zA-Z0-9_-]+ +|--[a-z-]+(=[^ ]+)? +)*'
# The disposable local wp-env database is fair game: `npx wp-env run <container> wp db reset`
# (no @alias). Neutralise only that exact form, so every other wp db call is still checked.
flat_db=$(printf '%s' "$flat" | sed -E 's/wp-env +run +[a-zA-Z0-9_-]+ +(--[^ ]+ +)*wp +(db|site) /wp-env-local-\2 /g')
if printf '%s' "$flat_db" | grep -Eq "$wp_re"'db +(drop|reset|clean|import)\b'; then
	deny "wp db drop/reset/clean/import (allowed only against wp-env: npx wp-env run cli wp db …)"
fi
if printf '%s' "$flat_db" | grep -Eq "$wp_re"'site +(empty|delete)\b'; then
	deny "wp site empty/delete"
fi
if printf '%s' "$flat" | grep -Eq '(^|[;&| ])wp +(--[a-z-]+(=[^ ]+)? +)*@(prod|production|live)[a-zA-Z0-9_-]*( |$)'; then
	deny "WP-CLI against a production alias (@prod/@production/@live) — production changes need explicit human confirmation"
fi
if printf '%s' "$flat" | grep -Eiq '(^|[;&| ])(wp +(@[a-zA-Z0-9_-]+ +|--[a-z-]+(=[^ ]+)? +)*db +query|mysql|mariadb)\b.*(DROP +(TABLE|DATABASE|SCHEMA)|TRUNCATE +TABLE|DELETE +FROM)'; then
	deny "destructive SQL (DROP/TRUNCATE/DELETE FROM) via CLI"
fi

# --- git ---------------------------------------------------------------------
# git accepts global options before the subcommand: -C <dir>, -c <k=v>, long options that
# take a separate value (--git-dir <d>, --work-tree <d>, …), and any other -x / --flag[=v].
git_re='(^|[;&| (`{])git +((-C|-c|--git-dir|--work-tree|--namespace|--exec-path|--super-prefix|--config-env|--list-cmds|--attr-source) +[^ ]+ +|-[a-zA-Z-][^ ]* +)*'
# [^;&|]* keeps a match inside one command segment ("git push x && rm -f y" is fine).
# --force-with-lease is allowed (it refuses to clobber unseen remote work); +refspec is a force push.
if printf '%s' "$flat" | grep -Eq "$git_re"'push\b[^;&|]*( --force( |$)| -f( |$)| --delete( |$)| -d( |$)| :[^ ]+| \+[^ ]+)'; then
	deny "git push --force / +refspec / branch deletion"
fi
if printf '%s' "$flat" | grep -Eq "$git_re"'branch +(-D|--delete +--force)\b'; then
	deny "git branch -D"
fi
if printf '%s' "$flat" | grep -Eq "$git_re"'reset +--hard\b'; then
	deny "git reset --hard (discards uncommitted work)"
fi
if printf '%s' "$flat" | grep -Eq "$git_re"'clean\b[^;&|]*( -[a-zA-Z]*f|--force)'; then
	deny "git clean -f (deletes untracked files)"
fi
if printf '%s' "$flat" | grep -Eq "$git_re"'(checkout|restore) +(HEAD[^ ]* +|--source[= ][^ ]+ +)?(-- +)?\.( |$)'; then
	deny "git checkout/restore . (discards all working-tree changes)"
fi

# --- wp.org SVN publishing ---------------------------------------------------
if printf '%s' "$flat" | grep -Eq '(^|[;&| ])svn +(commit|ci|delete|del|rm|remove)\b'; then
	deny "svn commit/delete — publishing to wp.org is irreversible; prepare the working copy and let the user commit"
fi

exit 0
