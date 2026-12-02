# Elementor Pro Forms — Extensions

Requires **Elementor Pro** (the Forms module lives there). Namespace root: `\ElementorPro\Modules\Forms\`.

This file covers the **classic Form widget**. Since 4.0, Pro also has **Atomic Forms** (`e-form` + `e-form-*` field elements, experiment `e_pro_atomic_form`) — a separate element family with no documented third-party action/field API; don't assume `Action_Base`/`Field_Base` extensions or the hooks below apply to it until verified on the installed Pro.

## Custom form action (action after submit)

Extend `\ElementorPro\Modules\Forms\Classes\Action_Base`:

```php
class Send_To_Crm_Action extends \ElementorPro\Modules\Forms\Classes\Action_Base {

	public function get_name(): string { return 'send-to-crm'; }           // id
	public function get_label(): string { return esc_html__( 'Send to CRM', 'my-plugin' ); }

	public function register_settings_section( $widget ): void {
		$widget->start_controls_section( 'section_send_to_crm', [
			'label'     => esc_html__( 'Send to CRM', 'my-plugin' ),
			'condition' => [ 'submit_actions' => $this->get_name() ], // show only when action selected
		] );
		$widget->add_control( 'crm_endpoint', [
			'label' => esc_html__( 'CRM endpoint', 'my-plugin' ),
			'type'  => \Elementor\Controls_Manager::TEXT,
		] );
		$widget->end_controls_section();
	}

	public function run( $record, $ajax_handler ): void {
		$settings = $record->get( 'form_settings' );

		$raw_fields = $record->get( 'fields' );
		$fields     = [];
		foreach ( $raw_fields as $id => $field ) {
			$fields[ $id ] = sanitize_text_field( (string) $field['value'] ); // per-type: sanitize_email, sanitize_textarea_field…
		}

		$response = wp_safe_remote_post( esc_url_raw( $settings['crm_endpoint'] ), [ // safe_: editors set this URL — block internal hosts (SSRF)
			'timeout' => 10,
			'body'    => $fields,
		] );

		if ( is_wp_error( $response ) || 200 !== wp_remote_retrieve_response_code( $response ) ) {
			$ajax_handler->add_error_message( esc_html__( 'Submission could not be delivered.', 'my-plugin' ) );
			// log details server-side (wc_get_logger()/error_log) — never leak endpoint/API details to the visitor
		}
	}

	public function on_export( $element ): array {
		unset( $element['crm_endpoint'] ); // strip credentials/endpoints from template exports
		return $element;
	}
}

add_action( 'elementor_pro/forms/actions/register', function ( $registrar ) {
	require_once MYPLUGIN_PATH . 'includes/elementor/send-to-crm-action.php';
	$registrar->register( new \Send_To_Crm_Action() );
} );
```

Rules for `run()`:

- Field values are **user input**: sanitize before use, and remember external delivery (CRM/API) is an outbound trust boundary — never interpolate into URLs/headers unescaped.
- `$ajax_handler->add_error( $field_id, $msg )` = per-field error (documented); `add_error_message( $msg )` = general error. `add_admin_error_message()` and `$record->get_formatted_data()` exist in Pro source but are NOT in official docs — verify against the installed Pro version before using.
- Remote calls: timeout set, failures handled — a hanging CRM must not hang the visitor's submit.
- Secrets (API keys) come from plugin settings/constants, never from widget controls if avoidable (widget settings export with templates — hence `on_export`).

## Custom form field

Extend `\ElementorPro\Modules\Forms\Fields\Field_Base`, register on `elementor_pro/forms/fields/register` (same registrar pattern):

- `get_type(): string` — unique field type id; `get_name(): string` — label in the field-type dropdown.
- `render( $item, $item_index, $form )` — frontend HTML via `$form->add_render_attribute()` + `$form->get_render_attribute_string()`.
- `validation( $field, $record, $ajax_handler )` — server-side validation; fail with `$ajax_handler->add_error( $field['id'], esc_html__( '…', 'my-plugin' ) )`. Client-side checks are UX only — this method is the security boundary.
- `update_controls( $widget )` — inject field-specific controls into the form widget.
- Editor preview: print a JS filter `elementor_pro/forms/content_template/field/{type}` (via `elementor.hooks.addFilter`) returning the preview HTML.

## Form lifecycle hooks (without writing an action/field)

| Hook | Type | Signature |
|---|---|---|
| `elementor_pro/forms/validation` | action | `$record, $ajax_handler` — add errors to block processing |
| `elementor_pro/forms/validation/{field_type}` | action | `$field, $record, $ajax_handler` |
| `elementor_pro/forms/process` | action | `$record, $ajax_handler` — after validation |
| `elementor_pro/forms/new_record` | action | `$record, $handler` — after submit actions ran |
| `elementor_pro/forms/webhooks/response` | action | `$response, $record` |
| `elementor_pro/forms/wp_mail_message` | filter | `$email_text` |
| `elementor_pro/forms/wp_mail_headers` | filter | `$headers` |
| `elementor_pro/forms/mail_sent` | action | `$settings, $record` |

Choose the right altitude: one-off glue for a single site → lifecycle hook; reusable/configurable behavior with editor UI → proper `Action_Base`/`Field_Base` class.
