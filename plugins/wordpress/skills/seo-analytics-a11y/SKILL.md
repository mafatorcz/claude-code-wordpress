---
name: seo-analytics-a11y
description: Invoke whenever plugin/theme code renders frontend markup users or crawlers see - SEO (structured data, meta, sitemaps), Core Web Vitals on the frontend (LCP, CLS, INP), accessibility (WCAG 2.2 AA, EAA), and analytics/conversion tracking (GA4 e-commerce events, consent mode).
---

## SEO, Analytics & Accessibility

Frontend output is a marketing and legal surface, not just markup. Every widget, block, or template a plugin renders is judged by crawlers (SEO), by real devices (Core Web Vitals), by assistive tech (a11y — legally required in the EU since June 2025, EAA), and by the client's revenue reports (analytics).

### SEO

- **Structured data**: JSON-LD via `wp_head` (or better, the seo plugin's API). WooCommerce core already outputs `Product` schema — extend it via the `woocommerce_structured_data_product` filter instead of emitting a duplicate block (duplicate schema = rich-result disqualification). For custom entities: `FAQPage`, `Event`, `Article` etc. via a single `<script type="application/ld+json">` with `wp_json_encode()`.
- **Respect the installed SEO plugin, don't fight it**: titles/meta/OG belong to Yoast/Rank Math/SEOPress when present — integrate via their filters (`wpseo_metadesc`, `rank_math/frontend/description`) and only fall back to core (`document_title_parts`, `wp_robots`) when none is active.
- **Sitemaps**: core `wp_sitemaps` covers registered public CPTs automatically — set `'public' => true` correctly instead of hand-rolling XML; exclude non-landing CPTs via `wp_sitemaps_post_types`.
- **Robots/indexing**: paramized/duplicate views (filters, thank-you pages, wishlist permalinks) get `wp_robots` `noindex`. Canonicals on paginated/filtered archives.
- **Rendered content**: crawlable content must be in the server-rendered HTML — a widget that fetches its content client-side is invisible to most crawlers. SSR first, hydrate after.
- Semantic heading hierarchy in rendered fragments: a widget must NOT hardcode `<h1>`/`<h2>` — heading level is a user-facing control (both SEO and a11y).

### Core Web Vitals (frontend rendering)

Backend/query performance is `wordpress:performance`; this is about what the markup does to LCP/CLS/INP:

- **CLS**: every `<img>` gets `width`+`height` (or `aspect-ratio`); reserve space for embeds/sliders/dynamic banners; no content injected above existing content after load; `font-display: swap` + preload for icon/webfonts.
- **LCP**: hero/above-fold images `fetchpriority="high"` and NOT lazy-loaded (`loading="lazy"` on a LCP image is the classic self-inflicted wound — core lazy-loads by default, override via `wp_get_loading_optimization_attributes`); use `wp_get_attachment_image()` so `srcset`/`sizes` come free.
- **INP/JS weight**: defer everything (see `wordpress:javascript`); no monolithic bundle for one widget — per-feature entry points; hydrate on visibility/interaction for below-fold interactive widgets.
- **CSS**: small, scoped stylesheets enqueued only where the widget renders; no render-blocking third-party CSS for a single component.
- Measure before/after: Lighthouse CI or PageSpeed Insights on a representative page; `@web-vitals` in the field if the project warrants it.

### Accessibility (WCAG 2.2 AA — EAA makes this a legal requirement for e-commerce in the EU)

- **Semantics first**: native elements over ARIA (`<button>`, `<a href>`, `<label for>`, `<fieldset>/<legend>` for grouped inputs). ARIA only for state (`aria-expanded`, `aria-current`, `aria-live`) — "no ARIA is better than bad ARIA".
- **Forms** (Elementor forms, checkout fields, custom widgets): every input labeled (visible label, not placeholder-as-label); errors announced (`aria-describedby` + `role="alert"`/`aria-live="polite"`), focus moved to the first invalid field; `autocomplete` attributes on identity/payment fields (WCAG 1.3.5).
- **Keyboard**: everything mouse-operable is keyboard-operable; visible focus (never `outline: none` without a replacement, WCAG 2.4.7/2.4.11); modals/offcanvas trap focus, close on ESC, return focus to the trigger.
- **Contrast**: text ≥ 4.5:1 (3:1 for large text), UI components/focus indicators ≥ 3:1. Widget style controls should default to compliant combos.
- **Media & motion**: alt text (empty `alt=""` for decorative), no autoplaying motion without pause, respect `prefers-reduced-motion` in animations/sliders.
- **Announce dynamic changes**: cart updates, filter results, form submit outcomes → `aria-live` region; a visual-only spinner is invisible to a screen reader.
- Test: keyboard-only pass + axe (`@axe-core/playwright` in e2e specs) — automated catches ~40%, the keyboard pass catches the rest.

### Analytics & conversion tracking

- **GA4 e-commerce events**: shops live off `view_item`, `view_item_list`, `add_to_cart`, `begin_checkout`, `add_payment_info`, `purchase` — pushed to `window.dataLayer` (GTM convention) with the GA4 `items` array (`item_id`, `item_name`, `price`, `quantity`, `currency`, `value`). Don't hardcode gtag/GTM snippets in a plugin — push to `dataLayer` and let the site's tag manager (or a dedicated plugin like GTM4WP) own the tags; check for an existing integration before adding a second one (double tracking corrupts the client's data).
- **Purchase deduplication**: `purchase` must fire exactly once per order — key it on `transaction_id` (order ID) and guard against thank-you-page reloads (order meta flag or dataLayer dedup).
- **Block checkout**: classic checkout jQuery events don't exist there — hook Store API/`wp.data` equivalents and test both checkouts (same trap as in `wordpress:woocommerce`).
- **Consent mode v2**: in the EU, no marketing/analytics storage before consent. Integrate with the site's CMP (Consent API / `wp_has_consent()` when available); events queued or dropped per consent state — a plugin that fires tags unconditionally creates GDPR liability for every client.
- **Custom interactions worth measuring** (widget engagement, form step abandonment): push namespaced dataLayer events (`myplugin_form_step`) with a documented payload — document them in the README so the marketer can build the GTM triggers.
