# Claude Code – WordPress plugin

*English: [README.md](README.md)*

Claude Code plugin pro seniorní, převážně **agentní** vývoj WordPress a WooCommerce pluginů — včetně Gutenberg bloků, rozšíření pro Elementor a Bricks, se základním pokrytím šablon. Repozitář je zároveň vlastní marketplace: instaluje se přímo z této složky (nebo z gitu) a funguje ve všech projektech.

Pro autonomní práci není klíčová jen znalost, ale **vynucení kolem ní**: guard hook blokující destruktivní příkazy, lint hook po každé editaci PHP, stop hook proti zapomenutým debug výpisům, `verify.sh` brána se strojově čitelným verdiktem READY / NOT READY, handoff poznámky přežívající session a evaly ověřující, že skilly opravdu naskakují.

Odložené věci: [ROADMAP.md](ROADMAP.md). Handoff pro správce: [STATUS.md](STATUS.md). Přispívání: [CONTRIBUTING.md](CONTRIBUTING.md). Změny: [CHANGELOG.md](CHANGELOG.md).

## Skills

| Skill | Kdy se aktivuje |
|---|---|
| `wordpress:new-plugin` | Založení nového pluginu — kompletní scaffold (bootstrap, composer, phpcs/phpstan, wp-env, testy, CI, CLAUDE.md, handoff) |
| `wordpress:feature` | Netriviální feature — řídí řetěz plán → implementace → testy → review → security → verify s branami mezi fázemi |
| `wordpress:plugin-development` | Vývoj WP pluginů — hooks, CPT, REST API, struktura, i18n |
| `wordpress:security` | Sanitizace, escapování, nonces, `$wpdb->prepare()`, capabilities |
| `wordpress:security-audit` | Audit hotového pluginu/šablony — inventura entry pointů, katalog zranitelností, statické nástroje |
| `wordpress:gutenberg-blocks` | Vlastní bloky — block.json, edit/save, @wordpress/scripts, Interactivity API, poznámky k WP 7.x |
| `wordpress:woocommerce` | WooCommerce — CRUD objekty, HPOS, hooks, šablony, Action Scheduler, poznámky k WC 11.x |
| `wordpress:elementor` | Elementor — widgety, controls, JS handlery, dynamic tags, Pro Forms akce/pole (forms.md) |
| `wordpress:bricks` | Bricks — custom elementy, nestable, form akce a validace, dynamic data tagy, query loops |
| `wordpress:javascript` | JavaScript — @wordpress/scripts, vanilla vs jQuery interop (WC/Elementor), apiFetch, JS i18n, Vitest |
| `wordpress:php-standards` | Moderní PHP 8.3+, typování, PHPStan, WPCS, Composer tooling |
| `wordpress:performance` | N+1 dotazy, cache vrstvy, autoload options, asset loading |
| `wordpress:seo-analytics-a11y` | Frontend markup — structured data, Core Web Vitals, WCAG 2.2/EAA, GA4 dataLayer, consent mode |
| `wordpress:testing` | PHPUnit — unit (Brain Monkey) i integrační (WP_UnitTestCase), wp-env, Playwright e2e |
| `wordpress:theme-basics` | Základy šablon — block themes, theme.json, child themes |
| `wordpress:local-environment` | wp-env, WP-CLI, debug konfigurace |

## Agenti

| Agent | Role |
|---|---|
| `wp-use-case-validator` | Go/no-go businessového smyslu PŘED vývojem (read-only) |
| `wp-architect` | Plán implementace nové funkce — strukturovaný plán, nepíše kód (read-only) |
| `wp-builder-extension-dev` | Implementace Elementor/Bricks rozšíření — widgety, elementy, form akce, s ověřením v prohlížeči |
| `wp-test-engineer` | Psaní a spouštění PHPUnit testů po implementaci |
| `wp-code-reviewer` | Review kvality — bugy, N+1, HPOS kompatibilita, konvence (read-only) |
| `wp-security-reviewer` | Security review nad **diffem** před mergem — SQLi, XSS, CSRF, autorizace, IDOR (read-only) |
| `wp-security-auditor` | Audit **celého** hotového pluginu/šablony — inventura entry pointů, statické nástroje, prioritizované nálezy (read-only) |
| `wp-security-remediator` | Oprava **potvrzených** nálezů — minimální fix po jednom, s ověřením; nikdy neztlumí kontrolu |
| `wp-compat-auditor` | Kompatibilita s novými verzemi WP/WooCommerce/PHP/Elementor/Bricks, údržba pluginů |
| `wp-release-manager` | Příprava release — verze napříč soubory, changelog, readme.txt, verify brána + e2e smoke, distribuční ZIP, tag |
| `wp-deployer` | Nasazení staging → produkce — strategie dle hostingu, staging smoke gate, DB migrace, rollback plán, post-deploy verifikace; produkce jen s explicitním potvrzením |
| `wp-i18n-translator` | i18n audit, .pot/.po/.mo přes WP-CLI, překlady do cílových jazyků projektu (čeština jako vzorový příklad) |
| `wp-docs-writer` | Dokumentace z kódu — README, reference hooks/REST API, docblocky, uživatelský návod |

Rychlé hledání v kódu pokrývá vestavěný agent **Explore**.

## Hooks (vynucená pravidla)

| Událost | Skript | Co dělá |
|---|---|---|
| `SessionStart` (startup/resume/clear/compact/fork) | `hooks/session-start.sh` | Vloží do kontextu `.claude/handoff.md` projektu (bez něj mlčí) |
| `PreToolUse` na `Bash` | `hooks/guard-bash.sh` | Blokuje destruktivní/nevratné příkazy: `rm -rf` mimo projekt, `rsync --delete` na `wp-content`, `wp db reset/import`, WP-CLI na `@production`, `git push --force`, `git reset --hard`, `svn commit`… (i přes `git -C`, `wp --path=`, `+refspec`; `wp db …` uvnitř `wp-env run` je povolené). Agent má příkaz předat tobě. Je to pojistka, ne sandbox: zablokovat ho umí i text v uvozovkách, který blokovaný příkaz jen zmiňuje. Vypnutí pro session: `CLAUDE_WP_GUARD=off` v *tvém* prostředí |
| `PostToolUse` na `Edit`/`Write` | `hooks/lint-php.sh` | `php -l`, pak `phpcs` a `phpstan` na editovaný soubor, pokud má projekt config + binárku. Chyby se vrací jako blokující. Nástroje z `vendor/bin` projektu spouští jen tehdy, když je nainstaloval composer (soubor ve `vendor/bin` commitnutý v gitu přeskočí); `CLAUDE_WP_LINT_PROJECT_BINS=off` je vypne |
| `Stop` | `hooks/stop-check.sh` | Jen ve WordPress projektech: nedovolí ukončit tah, dokud přidané řádky obsahují `var_dump`, `print_r` (kromě `print_r( …, true )`), `console.log`, `debugger`… — hlásí `soubor:řádek`; záměrný řádek označ `debug-ok` (`CLAUDE_WP_STOP_CHECK=off` vypne) |

Hooky potřebují `bash` a `jq` nebo `python3`.

## Verify brána

`wp-verify [--base <ref>] [--no-tests]` (příkaz z `bin/` pluginu, na PATH, dokud je plugin zapnutý; totéž co `bash ${CLAUDE_PLUGIN_ROOT}/scripts/verify.sh`) najde kořen projektu od aktuálního adresáře a spustí všechny brány, které projekt má zapojené — `composer lint/analyse/test`, `npm run lint:js/build/test:unit`, sken debug zbytků v diffu, kontrolu placeholderů v CLAUDE.md — a vypíše tabulku PASS/FAIL/SKIP zakončenou `RESULT: READY` nebo `RESULT: NOT READY` (exit 0/1). Běh, ve kterém neprošla žádná composer/npm brána, je NOT READY — prázdná tabulka nic nedokazuje. Skill `feature`, scaffold `new-plugin` a `wp-release-manager` ji používají jako stop-podmínku.

## Evaly

`plugins/wordpress/evals/` obsahuje případy pro `claude plugin eval` (early access): autorizace a sanitizace REST endpointu, HPOS-safe order meta, `$wpdb->prepare`, escapování v Elementor widgetu, spuštění feature workflow, scope triage triviální opravy a blokace force push guard hookem. CI validuje strukturu při každém pushi a spouští je, když má účet přístup a je nastavený `ANTHROPIC_API_KEY`.

## MCP

Bundlované, pinované:

- **Context7** (`@upstash/context7-mcp`) — aktuální dokumentace knihoven podle skutečně nainstalovaných verzí. Vyžaduje Node/npx.
- **Playwright** (`@playwright/mcp`) — ovládání skutečného prohlížeče: runtime verifikace proti wp-env. Před prvním použitím: `npx playwright install chromium`.

Chceš štíhlejší kontext? Odeber `playwright` z `plugins/wordpress/.mcp.json` a nech e2e v CI.

## Šablony

Žijí v `plugins/wordpress/templates/`; kopíruje a vyplňuje je `wordpress:new-plugin`. Ruční použití:

- `project-CLAUDE.md` → `CLAUDE.md` projektu: workflow, definition of done (verify.sh), runtime verifikace, tvrdá bezpečnostní pravidla, handoff a etiketa hooků.
- `github-workflows-ci.yml` → `.github/workflows/ci.yml`: matice phpcs/phpstan (PHP 8.3–8.5, 8.6 informativně), unit testy, integrační testy ve wp-env (minimální WP + větve 7.1 a 7.2), JS lint+build+Vitest, Playwright e2e smoke.
- `project-handoff.md` → `.claude/handoff.md`: poznámky mezi sessions, které vkládá SessionStart hook.

## Instalace

```shell
claude plugin marketplace add mafatorcz/claude-code-wordpress
claude plugin install wordpress@claude-code-wordpress
```

Nebo z lokálního klonu (pro úpravy pluginu):

```shell
git clone https://github.com/mafatorcz/claude-code-wordpress.git
claude plugin marketplace add ./claude-code-wordpress
claude plugin install wordpress@claude-code-wordpress
```

Doporučené doplňky:

```shell
npm i -g intelephense
claude plugin install php-lsp@claude-plugins-official
npx playwright install chromium
```

## Aktualizace

```shell
claude plugin marketplace update claude-code-wordpress
claude plugin update wordpress@claude-code-wordpress
```

Přispěvatelé: viz [CONTRIBUTING.md](CONTRIBUTING.md) (ke každé změně zvýšení verze + záznam v CHANGELOG).

## Údržba repa

- `.github/workflows/ci.yml` — CI repa: JSON manifesty, frontmatter skills/agentů, struktura evalů, shellcheck + tabulkové testy všech hooků a `verify.sh`, YAML validace šablon, volitelný běh evalů.
- `.claude/skills/refresh-knowledge/` — měsíční freshness audit znalostí. Připomínku vytváří `knowledge-refresh-reminder.yml` jako GitHub issue 1. den v měsíci.
- `tests/` — testy hooků a skriptů.

## Licence

MIT — viz [LICENSE](LICENSE).

Nezávislý komunitní projekt, který není spojen s WordPress Foundation, Automattic, WooCommerce, Elementorem, Bricks ani Anthropicem a není jimi podporován. WordPress, WooCommerce, Elementor a Bricks jsou ochranné známky svých vlastníků.
