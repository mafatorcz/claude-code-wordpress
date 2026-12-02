---
name: gutenberg-blocks
description: Invoke before creating or modifying Gutenberg blocks - block.json, edit/save components, @wordpress/scripts, dynamic blocks, block variations.
---

## Gutenberg Block Development

### Scaffolding & tooling

```shell
npx @wordpress/create-block@latest my-block --namespace myplugin   # new standalone block plugin
# Inside an existing plugin: --no-plugin to generate just the block into src/
```

- Build tooling is `@wordpress/scripts`: `npm run build` / `npm run start` (watch). Don't hand-roll webpack config.
- Sources in `src/`, compiled output in `build/` — register from `build/`.

### block.json is the source of truth

```json
{
	"$schema": "https://schemas.wp.org/trunk/block.json",
	"apiVersion": 3,
	"name": "myplugin/testimonial",
	"title": "Testimonial",
	"category": "widgets",
	"icon": "format-quote",
	"textdomain": "my-plugin",
	"attributes": {
		"quote":  { "type": "string", "source": "html", "selector": "blockquote" },
		"author": { "type": "string", "default": "" }
	},
	"supports": { "html": false, "align": [ "wide", "full" ], "color": { "background": true, "text": true }, "spacing": { "padding": true } },
	"editorScript": "file:./index.js",
	"style": "file:./style-index.css",
	"editorStyle": "file:./index.css",
	"render": "file:./render.php"
}
```

Register in PHP (handles all assets automatically):

```php
add_action( 'init', function () {
	register_block_type( __DIR__ . '/build/testimonial' );
	// Multiple blocks (WP 6.8+): wp_register_block_types_from_metadata_collection( __DIR__ . '/build', __DIR__ . '/build/blocks-manifest.php' );
} );
```

### Static vs dynamic blocks

- **Static**: `save()` returns the final markup, stored in post content. Changing `save()` output later breaks existing blocks (validation error) — add a `deprecated` entry for every markup change.
- **Dynamic**: `save()` returns `null` (or just InnerBlocks content); markup rendered by `render.php` on each request. Use for anything data-driven (latest posts, prices). In `render.php`: `$attributes`, `$content`, `$block` are in scope; escape all output.

```php
<div <?php echo get_block_wrapper_attributes(); ?>>
	<?php echo esc_html( $attributes['author'] ?? '' ); ?>
</div>
```

### Edit component essentials

```jsx
import { useBlockProps, RichText, InspectorControls } from '@wordpress/block-editor';
import { PanelBody, ToggleControl } from '@wordpress/components';
import { __ } from '@wordpress/i18n';

export default function Edit( { attributes, setAttributes } ) {
	return (
		<>
			<InspectorControls>
				<PanelBody title={ __( 'Settings', 'my-plugin' ) }>
					<ToggleControl … />
				</PanelBody>
			</InspectorControls>
			<blockquote { ...useBlockProps() }>
				<RichText
					tagName="p"
					value={ attributes.quote }
					onChange={ ( quote ) => setAttributes( { quote } ) }
					placeholder={ __( 'Quote…', 'my-plugin' ) }
				/>
			</blockquote>
		</>
	);
}
```

- `useBlockProps()` in edit, `useBlockProps.save()` in save — mandatory for apiVersion 2+.
- Use `supports` (color, spacing, typography) instead of custom attributes for styling — free UI, consistent theme.json integration.
- Data from WP: `@wordpress/core-data` + `useSelect` / `useEntityRecords`; don't fetch manually in components.
- Nested content: `<InnerBlocks />` with `allowedBlocks` / `template`; in save: `<InnerBlocks.Content />`.

### Frontend interactivity

- Small/standard interactivity (toggles, sliders): **Interactivity API** (`viewScriptModule`, `data-wp-*` directives) — the modern default since WP 6.5.
- Simple cases can still use a plain `viewScript`.

### WordPress 7.x notes

- WP 7.1 enforces the **iframed editor** even when legacy meta boxes are present: editor-side code must not reach into the post editor DOM from the outer document; use `@wordpress/block-editor` APIs and `editorScript`/`editorStyle` assets instead.
- Block CSS is emitted only when the block is on the page — keep styles in `style`/`viewStyle` declared in block.json, never enqueue block CSS globally.
- WP 7.2 Interactivity API: new `data-wp-html` directive — values must be wrapped in `asDangerousHTML()` (JS) / `wp_interactivity_as_dangerous_html()` (PHP) and are **not** sanitized (escape/kses first). **Removed:** `data-wp-ignore`, two-hyphen unique IDs (use `data-wp-watch---id`), negated function references (`!actions.x` → derived state). `core/router` gains `state.navigating`/`state.initiator`; `state.navigation.hasStarted` is deprecated.
- WP 7.2 editor: `InspectorControls` `__experimentalGroup` removed (use `group`); new `style-state` group; `supports.typography.textShadow`; the deprecated `@wordpress/components` (Animate, Divider, Elevation, ResponsiveWrapper, Scrollable, Surface, Tip, ZStack) are removed in 7.4.
- Abilities API (`wp_register_ability()`, `wp_get_abilities()`) is the core way to expose plugin actions to agents/MCP — see `wordpress:plugin-development`.

### Other block-adjacent APIs

- **Variations**: `registerBlockVariation` for preconfigured flavors of existing blocks (e.g. a preset embed/query).
- **Block styles**: `register_block_style()` for CSS-only alternatives.
- **Patterns**: `register_block_pattern()` for composed layouts (or in a theme, files in `patterns/`).
- **Filters on existing blocks**: `blocks.registerBlockType` (JS) and `render_block` / `render_block_{name}` (PHP) — prefer wrapping over rewriting.
