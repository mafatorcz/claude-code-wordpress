---
name: theme-basics
description: Invoke when touching WordPress theme code - block themes, theme.json, child themes, template hierarchy, or when a plugin needs to render frontend markup that themes may override.
---

## Theme Basics

Primary focus is plugin development — this skill covers what a plugin engineer must know about themes, plus fundamentals for occasional theme work.

### Block themes (the modern default)

```
my-theme/
├── style.css          # theme header (name, version, text domain)
├── theme.json         # design tokens + settings — the heart of a block theme
├── templates/         # index.html, single.html, page.html … (block markup)
├── parts/             # header.html, footer.html
├── patterns/          # PHP files auto-registered as patterns
└── functions.php      # optional — enqueues, supports, block styles
```

- `theme.json` controls: color palette, typography scale, spacing, layout widths, per-block defaults, which UI controls users see. Prefer configuring there over CSS overrides.
- Templates are block markup (HTML comments) editable in the Site Editor; user edits are stored in DB and shadow the files.
- Classic themes (PHP templates, `template hierarchy`: `single-{type}.php` → `single.php` → `singular.php` → `index.php`) still exist in maintenance work — recognize which kind you're in before editing (`wp_is_block_theme()`).

### Child themes

- Never edit a third-party theme directly — updates wipe changes. Child theme: `style.css` with `Template: parent-slug` + own `functions.php` (loaded *before* parent's, not instead).
- Template files in a child override same-named parent files; functions don't override — use hooks or pluggable checks.

### What plugins must respect about themes

- **Render neutral markup**: semantic HTML with prefixed classes, minimal opinionated CSS (layout-only), colors/typography inherited from the theme. Support `theme.json` design tokens via CSS custom properties (`var(--wp--preset--color--primary)`) when styling blocks.
- **Overridable templates**: if the plugin renders whole views (like WooCommerce), load them via a locate-in-theme-first helper (`wc_get_template()` pattern) so themes can override; version template headers and warn on outdated overrides.
- **Hooks over markup**: expose `do_action` slots around plugin output so themes can inject/replace without template overrides.
- Widget/menu/shortcode-era APIs still matter on classic-theme sites; block-first APIs (blocks, patterns, template parts) on block themes. Feature-detect, don't assume.

### Occasional theme tasks — quick reference

- Add block style: `register_block_style( 'core/quote', [ 'name' => 'fancy', 'label' => __( 'Fancy', 'td' ) ] )`.
- Add pattern: file in `patterns/` with header comment (`Title`, `Slug`, `Categories`).
- Theme supports (classic): `add_theme_support( 'post-thumbnails' | 'title-tag' | 'html5' | 'editor-styles' )` on `after_setup_theme`.
- Enqueue: parent+child styles via `wp_enqueue_style` with proper dependency, never `@import`.
- Full theme development (custom block theme from scratch, FSE deep-dives) → study current Theme Handbook / use Context7 for up-to-date docs before designing.
