---
name: bricks
description: Invoke before writing Bricks Builder extensions - custom elements, nestable elements, element controls, form custom actions and validation, dynamic data tags, custom query loop types.
---

## Bricks Builder Extensions

Bricks is a premium **theme** (not wp.org): distributed as ZIP from my.bricksbuilder.io, license-key updates. API baseline is Bricks 2.0 (current **2.4.x** — 2.4.6 as of Dec 2026; run ≥ 2.4.3 for its form upload/validation/action security fixes; 2.5 in beta. 2.4 added a File element, per-action form conditions, WooCommerce v2 cart/order-item elements and AI abilities exposed via the WP Abilities API + MCP Adapter plugin (needs WP 6.9+; experimental in 2.4, non-experimental from 2.5). Security-review items on client sites: `BRICKS_ENABLE_PHP_ABILITIES` (renamed in 2.4 from `BRICKS_ENABLE_EXECUTE_PHP_ABILITY`, which is no longer recognized — grep for both) and `BRICKS_DANGEROUSLY_AUTO_SIGN_CODE_ON_BUILDER_SAVE` / `_ON_BUILDER_RERENDER` must stay undefined; `BRICKS_DISABLE_MCP` / `BRICKS_LOCK_CODE_SIGNATURES` are the hardening switches. 2.5 beta changes Search element markup/CSS — re-check custom styling against it). Officially documented home for custom code is the **Bricks child theme**; registering from a plugin works identically (same `init` hook) but guard it — Bricks may be inactive:

```php
add_action( 'init', function () {
	if ( ! class_exists( '\Bricks\Elements' ) ) {
		return; // Bricks not active — plugin must degrade gracefully
	}
	\Bricks\Elements::register_element( MYPLUGIN_PATH . 'includes/bricks/element-testimonial.php' );
}, 11 ); // priority 11 — after Bricks registers its own elements
```

### Custom element anatomy

```php
class Myplugin_Element_Testimonial extends \Bricks\Element {
	public $category     = 'general';                 // or a custom category name
	public $name         = 'myplugin-testimonial';    // unique, lowercase, prefixed
	public $icon         = 'ti-quote-right';          // Themify/FontAwesome 6/Ionicons class
	public $css_selector = '.myplugin-testimonial';   // default target for control CSS
	public $scripts      = [ 'mypluginTestimonial' ]; // JS re-run on render (frontend + builder)

	public function get_label() { return esc_html__( 'Testimonial', 'my-plugin' ); }

	public function set_control_groups() {
		$this->control_groups['content'] = [ 'title' => esc_html__( 'Content', 'my-plugin' ), 'tab' => 'content' ];
	}

	public function set_controls() {
		$this->controls['quote'] = [
			'tab'   => 'content', 'group' => 'content',
			'label' => esc_html__( 'Quote', 'my-plugin' ),
			'type'  => 'textarea',
		];
		$this->controls['color'] = [
			'tab'  => 'style', 'label' => esc_html__( 'Color', 'my-plugin' ), 'type' => 'color',
			'css'  => [ [ 'property' => 'color', 'selector' => '.quote' ] ], // responsive UI comes free
		];
	}

	public function enqueue_scripts() {
		wp_enqueue_script( 'myplugin-testimonial', /* build asset, see javascript skill */ );
	}

	public function render() {
		$quote = $this->settings['quote'] ?? '';
		if ( ! $quote ) {
			return $this->render_element_placeholder( [ 'icon-class' => 'ti-quote-right',
				'text' => esc_html__( 'No quote set.', 'my-plugin' ) ] );
		}
		$this->set_attribute( '_root', 'class', 'myplugin-testimonial' );
		echo "<div {$this->render_attributes( '_root' )}><p class=\"quote\">" . esc_html( $quote ) . '</p></div>';
	}
}
```

- Control types: text, textarea, editor, select, color, typography, icon, image, image-gallery, repeater, slider, number, checkbox, dimensions, border, box-shadow, background, gradient, link, code, info…
- Universal keys: `tab` (content|style), `group`, `label`, `type`, `default`, `inline`, `small`, `description`, `css` (`[['property'=>…, 'selector'=>…]]`), `required` (condition: `['controlID','=','value']`, values may be arrays).
- Dynamic data in control values: render via `$this->render_dynamic_data( $value )`.
- Builder detection: `bricks_is_builder_main()`, `bricks_is_builder_iframe()`, `bricks_is_builder_call()` — don't strip/alter markup the builder needs when any is true.
- **Escape all output in `render()`** — Bricks docs are silent on escaping; our standard rules apply (`wordpress:security`).

### Nestable elements (Bricks 1.5+)

`public $nestable = true;` + `get_nestable_children()` returning child definitions (`name`, `label`, `settings`, recursive `children`); render children with `\Bricks\Frontend::render_children( $this )`. Repeater-style child management: control `_children` with `'type' => 'repeater', 'items' => 'children'`.

### Forms — custom actions & validation

- **Custom action** (user selects "Custom" in form actions): `add_action( 'bricks/form/custom_action', fn( $form ) => … )`. Named actions: `bricks/form/action/{name}` (reserved: email, redirect, mailchimp, sendgrid, login, registration, lost-password, reset-password, custom).
- Read data: `$form->get_fields()` (`form-field-{id}` keys + `postId`, `formId`, `referrer`), `$form->get_field_value( $field_id )`, `$form->get_settings()`, `$form->get_uploaded_files()`.
- Respond: `$form->set_result( [ 'action' => 'my_action', 'type' => 'success|error|info|redirect', 'message' => …, 'redirectTo' => … ] )`.
- **Validation** (1.7.1+): `add_filter( 'bricks/form/validate', fn( $errors, $form ) => $errors, 10, 2 )` — append error strings to block submission. Also: `bricks/form/response`, `bricks/form/file_directory`. Select fields accept a single value unless `bricks/form/select/allow_multiple` is filtered — a `multiple` attribute or `name[]` alone is not enough (2.5 also rejects multiple values on single selects).
- Frontend JS events (via `document.addEventListener`, payload in `event.detail`): `bricks/form/submit|success|error`; AJAX/query loops: `bricks/ajax/nodes_added`, `bricks/ajax/query_result/displayed`; popups: `bricks/popup/open|close`; tabs/accordion: `bricks/tabs/changed`, `bricks/accordion/open|close`.

### Dynamic data tags

```php
add_filter( 'bricks/dynamic_tags_list', fn( $tags ) => array_merge( $tags, [
	[ 'name' => '{myplugin_rating}', 'label' => 'Rating', 'group' => 'My Plugin' ],
] ) );
add_filter( 'bricks/dynamic_data/render_tag', 'myplugin_render_tag', 20, 3 );          // ($tag, $post, $context)
add_filter( 'bricks/dynamic_data/render_content', 'myplugin_render_in_content', 20, 3 ); // tags inside text
add_filter( 'bricks/frontend/render_data', 'myplugin_render_in_content', 20, 2 );
```

`$context` may be `text` or `image` (image expects attachment ID/URL array). Support arguments by matching `{myplugin_rating:args}` in the content filters.

### Custom query loop types

1. Add the type to the dropdown: `bricks/setup/control_options` filter (`queryTypes` key).
2. `add_filter( 'bricks/query/run', fn( $results, $query_obj ) => …, 10, 2 )` — return the result array when `$query_obj->object_type` matches; pair with `bricks/query/loop_object` to map each row. For built-in types use `bricks/posts/query_vars` etc. instead.

### Other high-value hooks

`bricks/element/render` (conditional render), `bricks/element/render_attributes`, `bricks/elements/{name}/controls`, `bricks/frontend/render_element` (`$html, $element`, 2.0+), `bricks/conditions/options` + `bricks/conditions/result` (custom display conditions), `bricks/code/allow_execution` (lock down code-execution — security-relevant on client sites).
