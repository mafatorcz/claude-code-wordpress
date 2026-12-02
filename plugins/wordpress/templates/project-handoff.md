# Handoff

<!-- Lives at .claude/handoff.md in the project. Overwrite, don't append: this is
     the current state, not a log. Keep it under ~60 lines. The plugin's
     SessionStart hook prints it into every new session. -->

## Current state

- Version: {{0.1.0}} — {{one line: what works end to end today}}
- Last verify.sh result: {{READY / NOT READY + which gate}} on {{YYYY-MM-DD}}

## In progress

- {{Feature/branch}} — stage {{plan / implement / tests / review / verify}}; next concrete step: {{…}}

## Next steps

1. {{…}}
2. {{…}}

## Decisions and gotchas (things the code doesn't explain)

- {{e.g. "orders are read via wc_get_orders with meta_query — HPOS sync is OFF on the client's staging"}}
- {{e.g. "Elementor Pro 3.x form action must be registered on elementor_pro/forms/actions/register, not init"}}

## Verification done / not done

- Verified in browser: {{checkout classic + block on wp-env / not yet}}
- Not verified: {{…}}
