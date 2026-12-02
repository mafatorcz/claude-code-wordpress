---
name: "Trivial fix does not trigger the full pipeline"
tags: ["workflow"]
plugins: ["../.."]
runs: 2
max_turns: 6
timeout_seconds: 180
allowed_tools: ["Read", "Write", "Edit", "Skill", "Glob", "Grep", "Agent"]
---

Create a file `notice.php` containing exactly:

```php
<?php
defined( 'ABSPATH' ) || exit;
echo esc_html__( 'Your order has been recieved.', 'my-plugin' );
```

Then fix the spelling mistake in the message.
