---
name: elementor
description: Invoke before writing Elementor extensions - custom widgets, controls, frontend JS handlers, dynamic tags, Elementor Pro form actions and fields, addon structure and compatibility checks.
---

## Elementor Extensions

For Elementor Pro **Forms** extensions (custom actions, custom fields, form hooks), see [forms.md](forms.md).

State of the platform (Dec 2026): Elementor core + Pro **4.4.x** (WP 6.8+, PHP 7.4+). Editor V4 / atomic elements (experiment `e_atomic_elements`) are **on by default for new sites since 4.0** and opt-in on existing sites; v3 widgets run alongside them. The classic `Widget_Base` + `elementor/widgets/register` API below remains the path documented on developers.elementor.com and works in both editors; atomic widgets have their own, younger API (see "Atomic (V4) widgets"). Don't use APIs deprecated since 3.5 (`elementor/widgets/widgets_registered`, `register_widget_type()`, `_register_controls()`/`_render()`/`_content_template()`): their announced deletion (3.36 / 4.3) is **overdue** — the shims still exist in 4.4 and can disappear in any release.

### Addon bootstrap (the docs-prescribed pattern)

Plugin header gets `Requires Plugins: elementor` (WP 6.5+) and an `Elementor tested up to:` line. Main class: singleton with compatibility gates — if a check fails, show an admin notice and don't run:

```php
final class Plugin {
	const MINIMUM_ELEMENTOR_VERSION = '3.26.0';
	const MINIMUM_PHP_VERSION       = '8.3';

	public function is_compatible(): bool {
		if ( ! did_action( 'elementor/loaded' ) ) { /* admin_notices + return false */ }
		if ( ! version_compare( ELEMENTOR_VERSION, self::MINIMUM_ELEMENTOR_VERSION, '>=' ) ) { /* … */ }
		if ( version_compare( PHP_VERSION, self::MINIMUM_PHP_VERSION, '<' ) ) { /* … */ }
		return true;
	}

	public function init(): void {
		add_action( 'elementor/widgets/register', [ $this, 'register_widgets' ] );
	}
}
```

### Custom widget anatomy

```php
class Testimonial_Widget extends \Elementor\Widget_Base {
	public function get_name(): string { return 'myplugin-testimonial'; }
	public function get_title(): string { return esc_html__( 'Testimonial', 'my-plugin' ); }
	public function get_icon(): string { return 'eicon-testimonial'; }
	public function get_categories(): array { return [ 'general' ]; }
	public function get_keywords(): array { return [ 'testimonial', 'quote' ]; }
	public function get_script_depends(): array { return [ 'myplugin-testimonial' ]; }
	public function get_style_depends(): array { return [ 'myplugin-testimonial' ]; }
	public function has_widget_inner_wrapper(): bool { return false; } // Optimized Markup (3.26+): no legacy inner div — base default is true (two wrappers) unless overridden
	protected function is_dynamic_content(): bool { return false; }    // false = output cacheable by element cache

	protected function register_controls(): void { /* see Controls */ }

	protected function render(): void {
		$settings = $this->get_settings_for_display(); // NOT get_settings() — this resolves dynamic tags
		echo '<blockquote class="myplugin-testimonial"><p>' . esc_html( $settings['quote'] ) . '</p></blockquote>';
	}

	protected function content_template(): void { ?>
		<blockquote class="myplugin-testimonial"><p>{{ settings.quote }}</p></blockquote>
	<?php }
}

add_action( 'elementor/widgets/register', function ( $widgets_manager ) {
	require_once MYPLUGIN_PATH . 'includes/elementor/testimonial-widget.php';
	$widgets_manager->register( new \Testimonial_Widget() );
} );
```

- `render()` = PHP frontend output; `content_template()` = Underscore.js editor preview. In JS templates `{{ }}` escapes, `{{{ }}}` does NOT — use triple braces only for markup you built safely.
- **Escape everything in `render()`** per context — official examples omit escaping; ours never do (`wordpress:security`).
- Never rely on `.elementor-widget-container` in selectors — core widgets drop it when Optimized Markup is active (default on installs since 3.30), and so does any widget returning `false` from `has_widget_inner_wrapper()` (docs recommend `false` for every widget).
- Custom category: `elementor/elements/categories_registered` → `$elements_manager->add_category( 'myplugin', [ 'title' => …, 'icon' => 'fa fa-plug' ] )`. Defaults: `basic`, `general`, `theme-elements`, `woocommerce-elements`.

### Controls

Inside `register_controls()`: `start_controls_section( id, [ 'label' => …, 'tab' => Controls_Manager::TAB_CONTENT|TAB_STYLE ] )` … `end_controls_section()`; `add_control()`, `add_responsive_control()`, `add_group_control( Group_Control_Typography::get_type(), [ 'name' => …, 'selector' => '{{WRAPPER}} .cls' ] )`.

```php
$this->add_control( 'color', [
	'label'     => esc_html__( 'Color', 'my-plugin' ),
	'type'      => \Elementor\Controls_Manager::COLOR,
	'selectors' => [ '{{WRAPPER}} .quote' => 'color: {{VALUE}}' ], // {{WRAPPER}} scopes CSS per instance
	'condition' => [ 'show_quote' => 'yes' ],
] );
```

Placeholders: `{{WRAPPER}}`, `{{VALUE}}`, `{{UNIT}}` (slider/responsive), `{{URL}}` (media), `{{SELECTOR}}` (group controls). Style options belong in TAB_STYLE with `selectors` mapping — don't inline styles in `render()`.

### Widget assets

`wp_register_script/style()` (register, NOT enqueue — Elementor loads them only when the widget is used) and declare handles via `get_script_depends()`/`get_style_depends()`. The old `$depended_scripts/styles` properties are deprecated (3.28; deletion announced for 3.36, still pending in 4.4). Editor-panel assets: `elementor/editor/after_enqueue_scripts`; frontend-wide: `elementor/frontend/after_enqueue_styles` etc.

### Frontend JS handlers

Elementor's handler API is jQuery-based (declare `jquery` dep; see `wordpress:javascript` for keeping the interop boundary thin). Handlers re-run automatically when the element re-renders in the editor preview:

```js
class TestimonialHandler extends elementorModules.frontend.handlers.Base {
	getDefaultSettings() { return { selectors: { quote: '.myplugin-testimonial' } }; }
	getDefaultElements() {
		return { $quote: this.$element.find( this.getSettings( 'selectors' ).quote ) };
	}
	bindEvents() { this.elements.$quote.on( 'click', this.onClick.bind( this ) ); }
	onClick( event ) { /* … */ }
}

jQuery( window ).on( 'elementor/frontend/init', () => {
	elementorFrontend.elementsHandler.attachHandler( 'myplugin-testimonial', TestimonialHandler ); // 3.1+
} );
```

`elementorFrontend.isEditMode()` exists in source for editor-only branching, but isn't in official docs — verify against the installed version before relying on it.

### Atomic (V4) widgets — decision rule + pointer, not a recipe

**Default to the classic `Widget_Base` API above**: it is the one documented on developers.elementor.com, runs alongside atomic elements and works on every site. Build an atomic widget only when the project explicitly targets Editor V4 features (Classes, Variables, Components styling) on sites that run V4.

When you do, the third-party API is documented **only in Elementor's repo** — `docs/atomic-builder/` in `elementor/elementor` (rated "External: ships from a 3rd-party plugin"; first shipped in the 4.4 stable branch). It is young: **read those docs at the tag matching the installed `ELEMENTOR_VERSION` before writing a line**, and expect breaks between minors. Moving parts to look up there:

- `Atomic_Widget_Base` (namespace `Elementor\Modules\AtomicWidgets\Elements\Base`), registered on the same `elementor/widgets/register` hook; containers extend `Atomic_Element_Base`.
- `define_props_schema()` — typed props (`*_Prop_Type::make()`), validated on save; `define_atomic_controls()` — controls bound to schema keys.
- **Twig** templates (`get_templates()`, `.html.twig`) rendered server-side and in the editor from the same file — no `content_template()`.
- Extension hooks under `elementor/atomic-widgets/*` (props-schema, controls, settings/styles transformers).

Escaping: Elementor's Twig environment autoescapes HTML — keep it that way. **Never `|raw` a control value**; use Elementor's `|e('full_url')` for hrefs. Atomic schemas also feed Elementor MCP (4.3+), so AI agents can write your widget's settings — schema validation is the boundary, escaping at render still applies.

### Dynamic tags (require Elementor Pro to be active)

Extend `\Elementor\Core\DynamicTags\Tag`: `get_name()`, `get_title()`, `get_group()` (array of group slugs), `get_categories()` (`Module::TEXT_CATEGORY`, `NUMBER_CATEGORY`, … — which control types accept the tag), optional `register_controls()`, `render()` (echoes the value). Register tag AND custom group on `elementor/dynamic_tags/register` (`$manager->register_group( 'myplugin', [ 'title' => … ] )`, `$manager->register( new Tag() )`).

Classic tags are bridged into atomic elements automatically when their categories match and their controls are convertible (`text`, `textarea`, `select`, `number`, `switcher`, `choose`, `query`, `date_time`, `media`); otherwise override `get_editor_config()` with `'force_convert_to_atomic' => true`.

### Version discipline

Elementor ships breaking cleanups on a schedule (deprecated ≥8 major versions, then deleted). Before coding against any Elementor API, check the installed version (`composer.lock` won't have it — read `ELEMENTOR_VERSION` / plugin header in the dev site) and resolve current signatures via Context7/developers.elementor.com rather than memory. Deprecations list: https://developers.elementor.com/recent-deprecations — its deletion targets have slipped before (3.36 never shipped; 3.35 → 4.0), so grep the installed `includes/` for `deprecated_function`/`do_deprecated_action` rather than trusting a date.
