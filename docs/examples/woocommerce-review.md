# Example: reviewing a WooCommerce plugin

This is what the skill produces when an agent is asked to "review this plugin before we install it". The plugin is `tests/fixtures/woo-bad/bad-plugin`, a deliberately vulnerable test fixture in this repository. The commands and their results below are real output.

```text
$ bash skills/commerce-dev/scripts/detect_platform.sh tests/fixtures/woo-bad
wordpress woocommerce

$ bash skills/commerce-dev/scripts/verify.sh woocommerce tests/fixtures/woo-bad/bad-plugin
== PHP syntax (1 files)                      ok
== phpcs --standard=WordPress                18 errors, 5 warnings
== security and conventions scan             0 critical, 3 high, 5 medium
RESULT: FAILED
```

The two layers find different things. WordPress Coding Standards reports the escaping, nonce and SQL problems. The scan adds two that WPCS does not look for: the REST route with no `permission_callback`, and the order access that breaks on HPOS stores.

---

## Review: Bad Plugin (WooCommerce, WC requires at least 8.0)

Checked with: PHP lint, WordPress Coding Standards 3 (`WordPress` ruleset), commerce-dev scan.
Not checked: Plugin Check (no WordPress install available), and runtime behaviour on a store.

### Critical
1. `bad-plugin.php:7`: the REST route `bad/v1/orders` has no `permission_callback`, and its callback returns rows from `wp_posts` for any email. The route is public, so anyone can read orders over the REST API.
   Impact: anonymous visitors can read order data.
   Fix: add `'permission_callback' => fn() => current_user_can( 'manage_woocommerce' )`, and return only the fields that are needed.
2. `bad-plugin.php:16`: `$email` from the request is interpolated into SQL.
   Impact: SQL injection on a public endpoint.
   Fix: `$wpdb->prepare( "SELECT ... WHERE post_title = %s", $email )`, or better, `wc_get_orders( array( 'billing_email' => $email ) )`.

### High
1. `bad-plugin.php:19`: `$_GET['name']` is echoed without escaping in an unauthenticated AJAX handler (`wp_ajax_nopriv_bad_lookup`).
   Impact: reflected XSS on the store's domain.
   Fix: `echo esc_html( sanitize_text_field( wp_unslash( $_GET['name'] ?? '' ) ) );`, plus a nonce check.
2. `bad-plugin.php:23`: `sslverify => false` on an outbound request.
   Impact: man-in-the-middle on API calls.
   Fix: remove it and fix the certificate chain instead.

### Medium
1. `bad-plugin.php:21-22`: order data is read through `get_post_meta()`, and orders are queried as `post_type => shop_order`. Both break on HPOS stores, which are the default for new WooCommerce installs.
   Fix: `wc_get_order( $id )->get_total()` and `wc_get_orders()`. Then declare `custom_order_tables` compatibility.
2. No HPOS compatibility declaration. Add it only after fixing item 1.

### Verdict
Do not install: two critical issues expose order data to anonymous visitors.
