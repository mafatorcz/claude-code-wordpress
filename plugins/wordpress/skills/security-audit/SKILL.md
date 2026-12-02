---
name: security-audit
description: Invoke when auditing a FINISHED WordPress/WooCommerce plugin or theme for security vulnerabilities (whole codebase, including third-party/inherited code) - entry-point inventory, vulnerability-class catalog, static tooling, prioritized findings. For writing secure code use `security`; this is for hunting bugs in code that already exists.
---

## Auditing a Finished WordPress Plugin/Theme

This is the **audit** counterpart to `wordpress:security` (which is how to *write* secure code — sanitize/escape/nonce/prepare reference lives there; don't duplicate it, consult it). Here the code already exists and the job is to find what's exploitable. For the class-by-class anti-pattern catalog with real-world prevalence, see [vulnerability-patterns.md](vulnerability-patterns.md).

### Why a whole-codebase audit differs from a diff review

A diff review (`wp-security-reviewer`) sees only what changed. An audit sees a finished artifact with no "what changed" signal — so the method is **inventory-driven, not diff-driven**: enumerate every entry point, then trace each. Coverage must be *auditable* (you list what you traced) because "I didn't see anything" is worthless without knowing what was looked at.

### Step 1 — Recon & inventory (before reading logic)

Build the map first. Grep the whole tree for every trust boundary:

- **REST routes**: `register_rest_route(` → for each, the `permission_callback` (missing / `__return_true` / present-but-weak) and whether the route mutates state.
- **AJAX**: `wp_ajax_` and especially `wp_ajax_nopriv_` (unauthenticated) action registrations → the handler each maps to.
- **admin-post**: `admin_post_` / `admin_post_nopriv_`.
- **Forms & handlers**: `$_POST` / `$_GET` / `$_REQUEST` / `$_FILES` / `$_COOKIE` / `$_SERVER` usages → the code that consumes each.
- **Shortcodes / blocks**: `add_shortcode(`, dynamic block `render` callbacks (attributes are input).
- **Hooks doing work on input**: `init`/`template_redirect`/`admin_init` callbacks reading request data; `save_post`, WooCommerce `woocommerce_*` callbacks.
- **CLI / cron / webhooks**: `WP_CLI::add_command`, `wp_schedule_event` callbacks, payment/gateway webhook handlers.
- **Direct file access**: PHP files missing `defined( 'ABSPATH' ) || exit;`.
- **Abilities / MCP**: `wp_register_ability(` → `required_capabilities` / `permission_callback`, and whether `meta.mcp.public` exposes it to AI agents (an exposed ability is a remote entry point like a REST route).
- **Builder extensions** (if present): Elementor Pro form actions, Bricks `bricks/form/custom_action` — form submissions are input (`wordpress:elementor` / `wordpress:bricks`).

Also record: min WP/PHP/WC versions, bundled libraries + versions (known-CVE check), whether HPOS/block-checkout, whether it writes files or runs remote HTTP.

### Step 2 — Run the static analyzers (cheap, catches the obvious)

Don't hand-trace what a tool finds instantly. Run and triage:

- **PHPCS + WPCS `WordPress.Security`** — the highest-value pass: `NonceVerification`, `ValidatedSanitizedInput`, `EscapeOutput`, `PreparedSQL`/`PreparedSQLPlaceholders`, `extract()`/`eval()` flags. `phpcs --standard=WordPress-Extra --sniffs=WordPress.Security.* .`
- **PHPStan** + `szepeviktor/phpstan-wordpress` — correctness/type-confusion (unhandled `false`/`WP_Error` returns become vulns).
- **Data-flow (XSS/SQLi/LFI)**: Psalm `--taint-analysis` or Semgrep with WP rules (`muhanLuo/wordpress-plugin-semgrep-rules`).
- **Known CVEs in dependencies/version**: WPScan / Wordfence vuln DB for bundled libs and the plugin itself.

Tools produce leads, not verified findings — every hit still needs Step 3. But a tool-clean unescaped-echo is rare; most real bugs are *logic* (authorization) the tools can't see.

### Step 3 — Trace each entry point: source → authz → validation → sink

For every entry point from Step 1, follow the data. A finding is a concrete broken link, not a style note:

1. **Authorization** — is there a `current_user_can( $specific_cap, $object_id )`? IDOR: can user A act on user B's record? `is_admin()` is NOT authorization (it means "admin screen"). Authentication ≠ authorization — a logged-in subscriber hitting a `wp_ajax_` handler with no cap check is broken access control (the #1 rising/most-exploited class).
2. **CSRF** — state change without nonce (`wp_verify_nonce`/`check_admin_referer`/`check_ajax_referer`)? Nonce present but used *as* the authorization (a nonce proves intent, not privilege, and is often in page source) = still broken.
3. **Injection sinks** — input reaching `$wpdb->query/get_*` without `prepare()` (incl. unescaped identifiers, `ORDER BY`, `LIKE` without `esc_like`); `include`/`require`/`file_get_contents` built from request (LFI); `unserialize`/`maybe_unserialize` on input (object injection → POP chain); `eval`/`create_function`/dynamic callback on input; `move_uploaded_file` without `wp_check_filetype_and_ext` allowlist (file upload → RCE); `wp_remote_*`/cURL on user-supplied URL without host allowlist (SSRF).
4. **XSS** — dynamic data echoed without context-correct `esc_*`, including from your own DB (stored) and admin screens (admin XSS → takeover); `$_GET`/`add_query_arg`/`remove_query_arg` reflected without `esc_url`/`esc_html` (reflected XSS).
5. **Sensitive data / privesc** — role/capability writes reachable without proper cap; secrets in output/REST responses/logs; user enumeration.

### Step 4 — Verify before reporting (no speculative noise)

Re-read the full call path. If sanitization/authorization happens upstream, it's not a finding. Confirm exploitability: who (unauth / subscriber / contributor — 34% of real exploits need only contributor) can reach the sink, with what request, to what effect. A finding you can't turn into "actor X sends Y → Z happens" is a lead, not a finding — drop it or mark it explicitly low-confidence.

### Step 5 — Rank & report

- **Critical**: unauth RCE (file upload, `eval`, object injection), unauth SQLi, auth bypass, unauth privilege escalation.
- **High**: authenticated-but-low-priv access control bypass, stored XSS, IDOR, SSRF to internal infra.
- **Medium**: CSRF on meaningful action, reflected XSS behind auth, info disclosure.
- **Low/Hardening**: missing `ABSPATH` guard, defense-in-depth, version headers.

Each finding: `file:line`, the broken chain link, concrete exploit scenario, the specific fix (exact WP function). Report the entry-point inventory you traced so coverage is auditable. Zero findings is a valid result — state what you checked.

### Reference priorities (what to hunt first, from real-world data)

XSS dominates *disclosures* (~35–53%) but is mostly low-severity; **broken access control / missing authorization is the fastest-rising and most-exploited class**; **arbitrary file upload and privilege escalation dominate the actually-damaging subset**. ~96% of vulnerabilities are in plugins (not themes/core), and premium/paid components are disproportionately exploitable. Weight the hunt accordingly: authorization gaps and injection-to-RCE sinks first, reflected-XSS sweep second.
