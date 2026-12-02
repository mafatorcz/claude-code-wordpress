# Contributing

This repo is a Claude Code marketplace with one plugin (`plugins/wordpress`). Read [STATUS.md](STATUS.md) first — it explains the architecture and the design decisions you should not undo.

## Ground rules

- **Skill = knowledge, agent = role.** Domain facts go into `skills/<name>/SKILL.md` (plus supplementary `.md` files loaded on demand); agents stay short and invoke the skills they need. Don't duplicate knowledge into an agent.
- **Read-only agents stay read-only.** Planners, reviewers and auditors get `tools: Glob, Grep, Read, WebFetch, WebSearch, Skill` (auditor adds `Bash`) — `Skill` so they can load the skills they are told to invoke. Edit capability is reserved for implementer/remediator agents.
- **Facts come from live documentation, not memory.** When adding or changing an API claim, verify it against the official docs/changelog and cite the source in the commit message. Escaping is always shown, even where official examples omit it.
- **Enforcement over instruction.** If something must always happen (lint, guard, stop check), it belongs in a hook or `scripts/verify.sh`, not in a paragraph the model may skip.
- Skill and agent content is written in English. Repo docs are English; a Czech README lives in `README.cs.md`.

## Adding or changing things

1. Skill: `skills/<name>/SKILL.md` with frontmatter `name` (= directory name) and `description` written as a trigger ("Invoke when/before …"). Agent: `agents/<name>.md` with `name` (= file name), `description`, `tools` (minimal), `model: inherit`.
2. Hook: add the script under `hooks/`, wire it in `hooks/hooks.json` using `${CLAUDE_PLUGIN_ROOT}`, add a table-driven test under `tests/hooks/`.
3. Eval: for behavior the plugin must guarantee, add `evals/<case>/prompt.md` + `graders/*.md` (see existing cases). CI validates structure; `claude plugin eval ./plugins/wordpress` runs them where enabled.
4. Bump `version` in `plugins/wordpress/.claude-plugin/plugin.json` (MINOR for new skills/agents/hooks, PATCH for fixes/fact refreshes, MAJOR for behavior changes users must adapt to) and add a `CHANGELOG.md` entry.
5. Update `README.md` (and `README.cs.md`) tables and `STATUS.md`.
6. Run the local checks below; open a PR. CI must be green.

Security issues (including guard-hook bypasses) go through [SECURITY.md](SECURITY.md), not public issues. By participating you agree to the [Code of Conduct](CODE_OF_CONDUCT.md).

## Local checks

```shell
python3 -m json.tool plugins/wordpress/.claude-plugin/plugin.json
bash tests/hooks/guard-bash.test.sh
bash tests/hooks/stop-check.test.sh
bash tests/hooks/lint-php.test.sh
bash tests/scripts/verify.test.sh
shellcheck -x -S warning plugins/wordpress/hooks/*.sh plugins/wordpress/scripts/*.sh plugins/wordpress/bin/wp-verify
```

## Knowledge freshness

Version numbers and API facts rot. A GitHub Action opens a `knowledge-refresh` issue on the 1st of each month; close it only after running `/refresh-knowledge` (repo-local skill in `.claude/skills/`) for real.
