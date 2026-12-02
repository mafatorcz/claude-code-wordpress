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

# Normalise: collapse whitespace so regexes stay simple.
flat=$(printf '%s' "$cmd" | tr '\n' ' ' | tr -s ' ')

# --- Filesystem --------------------------------------------------------------
# rm -r on root, home, parent dirs, globs, WordPress content dirs, or absolute paths outside temp/project.
rm_flags='(-[a-zA-Z]*[rR][a-zA-Z]*|--recursive)'
# What may precede an rm word: separators, subshell/substitution openers, quotes (bash -c "rm …").
rm_pre='[;&| (`{"'"'"'$<\]'
rm_re='(^|'"$rm_pre"')rm +'"$rm_flags"'( +-[a-zA-Z-]+)*'
if printf '%s' "$flat" | grep -Eq "$rm_re"' +("?~|"?/"? *($|[;&|])|\$HOME|\.\.|\*|[^ ]*wp-content/?("| |$)|[^ ]*wp-content/(uploads|plugins|themes)/?("| |$))'; then
	deny "rm -r on a root, home, parent, glob or wp-content path"
fi
if printf '%s' "$flat" | grep -Eq "$rm_re"; then
	project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
	# Inspect every command segment separately: only an rm's own arguments count
	# (a later "&& cp /etc/hosts x" is not an rm target), and every rm is checked.
	# rm may sit behind a wrapper (sudo, env, xargs, nohup, time…) or a subshell
	# opener — match it anywhere in the segment, then check EVERY word after the
	# FIRST rm (a later word "rm" must not reset the scan and hide earlier operands).
	while IFS= read -r seg; do
		printf '%s' "$seg" | grep -Eq '(^|'"$rm_pre"')rm +'"$rm_flags"'( |$)' || continue
		# Quotes are deleted (adjacent parts join into one word, as bash does); substitution and
		# subshell openers become separators, so "$(rm", "<(rm", "`rm" yield the word "rm".
		# $ is kept: an operand with $ is an unresolvable expansion and is denied below.
		# Backslash escapes are removed as bash does (\/etc is /etc, \rm is rm).
		words=$(printf '%s' "$seg" | tr -d '"'"'"'' | sed -E 's/\\(.)/\1/g; s/\\$//' | tr '()`{}<>!' '        ')
		seen_rm=0
		set -f # no glob expansion while splitting words
		# shellcheck disable=SC2086
		for tok in $words; do
			if [ "$seen_rm" -eq 0 ]; then
				[ "$tok" = "rm" ] && seen_rm=1
				continue
			fi
			case "$tok" in
				-*) continue ;;
				# Variables and ~ expand at run time — the target can't be checked, so fail closed.
				*'$'*|'~'*) deny "rm -r on a path with a variable or ~ (target cannot be verified): $tok" ;;
				# A '..' segment anywhere defeats the prefix allowlist below (/tmp/../etc).
				..|../*|*/..|*/../*) deny "rm -r on a path with a parent-directory segment: $tok" ;;
				/tmp/*|/private/tmp/*|/var/folders/*|"$project_dir"/*) continue ;;
				/*) deny "rm -r on an absolute path outside the project and temp dirs: $tok" ;;
			esac
		done
		set +f
		# Fail closed: the segment has a recursive rm but its operands could not be isolated.
		[ "$seen_rm" -eq 1 ] || deny "rm -r whose arguments could not be parsed: $seg"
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
