---
name: wordpress
description: "Write, fix and review WordPress plugins, themes, blocks and WooCommerce extensions (payment gateways, shipping methods, order and product customisations, checkout blocks, REST endpoints, admin pages, AJAX handlers) to WordPress Coding Standards and WooCommerce's HPOS and block-checkout requirements, then verify with WPCS and the security scan. Use this whenever the user works on wp-content code, a file with a \"Plugin Name:\" header, functions.php, a block theme, or anything WooCommerce, or asks why a plugin breaks orders, fails Plugin Check, or is flagged insecure, even if they never say \"WordPress\"."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# WordPress and WooCommerce

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for the security basics. This file adds the WordPress and WooCommerce specifics. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Versions
- WordPress: read `wp-includes/version.php`, and the plugin header's `Requires at least` and `Requires PHP`. WooCommerce: read `WC requires at least` / `WC tested up to` and the installed `woocommerce/woocommerce.php` version.
- Write for the minimum PHP version in the plugin header. Do not use newer syntax without raising it.

## Plugin structure
- Main file with a complete header (`Plugin Name`, `Version`, `Requires at least`, `Requires PHP`, `License`, `Text Domain`). For WooCommerce add-ons, also include `WC requires at least`, `WC tested up to`, and `Requires Plugins: woocommerce` (supported since WordPress 6.5).
- Every PHP file that is not meant to be loaded directly starts with `defined( 'ABSPATH' ) || exit;`.
- Prefix everything global (functions, classes, options, hooks, transients, AJAX actions, CSS handles) with a unique prefix, or use a namespace. Collisions with other plugins are a top cause of fatal errors.
- Load assets with `wp_enqueue_script()` / `wp_enqueue_style()` only on the screens that need them, with a version for cache-busting. Pass data with `wp_localize_script()` or `wp_add_inline_script()` plus `wp_json_encode()`.
- Activation, deactivation and uninstall: `register_activation_hook()`, `uninstall.php` (check `WP_UNINSTALL_PLUGIN`), and clean up your own options and tables only.

## Security: the WordPress way
- **Escape late**, at output: `esc_html()`, `esc_attr()`, `esc_url()`, `esc_js()`, `esc_textarea()`, `wp_kses_post()` / `wp_kses()` for allowed HTML. Translation helpers have escaping variants: `esc_html__()`, `esc_attr_e()`.
- **Sanitise early**, at input: `sanitize_text_field()`, `sanitize_email()`, `absint()`, `sanitize_key()`, `esc_url_raw()`, `wp_unslash()` before sanitising `$_POST` values.
- **Nonces** on every state-changing request: `wp_nonce_field()` + `check_admin_referer()` for forms, `check_ajax_referer()` for AJAX, and the `X-WP-Nonce` header for the REST API from logged-in JS. A nonce proves intent, not permission, so always pair it with a capability check.
- **Capabilities:** `current_user_can( 'manage_options' )`, or better, the specific capability (`edit_post` with the ID, `manage_woocommerce`). Check it in the handler, not only by hiding the menu item.
- **REST routes:** every `register_rest_route()` needs a `permission_callback`. Use `__return_true` only for public read-only data. Validate and sanitise args with `validate_callback` / `sanitize_callback`.
- **Database:** `$wpdb->prepare()` with `%d`, `%s`, `%f` and `%i` (identifiers, WordPress 6.2+) for every query containing a variable. Prefer `WP_Query`, `get_posts()`, `wc_get_orders()` and the options and meta APIs over raw SQL.
- **Files:** `wp_handle_upload()` with `mimes` and `test_form`. Check `wp_check_filetype_and_ext()`. Never write PHP files into `uploads`.
- **Remote requests:** `wp_remote_get()` / `wp_safe_remote_get()` (the safe variant blocks local and private addresses for URLs from users). Keep `sslverify` on and set a timeout.

## WooCommerce specifics
- **HPOS (High-Performance Order Storage)** is the default for new stores. Never read or write orders through post functions (`get_post_meta( $order_id, ...)`, `WP_Query` with `post_type => shop_order`, direct `wp_posts` SQL). Use `wc_get_order()`, `$order->get_meta()`, `$order->update_meta_data()` + `$order->save()`, and `wc_get_orders()`.
- After auditing your order access, declare compatibility:
  ```php
  add_action( 'before_woocommerce_init', function () {
      if ( class_exists( \Automattic\WooCommerce\Utilities\FeaturesUtil::class ) ) {
          \Automattic\WooCommerce\Utilities\FeaturesUtil::declare_compatibility( 'custom_order_tables', __FILE__, true );
      }
  } );
  ```
  Declaring without fixing the code hides the warning and breaks stores, so audit first.
- **Block checkout (Cart and Checkout blocks)** is the default on new stores. Classic `woocommerce_checkout_fields` / `woocommerce_after_order_notes` hooks do not run there. Payment gateways need a blocks integration (`AbstractPaymentMethodType` + a registered JS payment method). Custom fields use the Additional Checkout Fields API or the Store API extend schema. Declare `cart_checkout_blocks` compatibility only once this works.
- **Payment gateways:** extend `WC_Payment_Gateway`. In `process_payment()`, return a result array, never echo. For webhook/IPN handlers (`woocommerce_api_{class}`), verify the provider signature, re-check amount and currency against the order, and make the handler idempotent (`$order->is_paid()`).
- Money: use `wc_format_decimal()` and store currencies; never use floats for comparisons without rounding to the store's decimals.
- Use WooCommerce's logger (`wc_get_logger()`) rather than `error_log`, and never log card data or full payment payloads.

## Performance
- Do not run queries in loops. Cache expensive results with transients or the object cache (`wp_cache_get/set`).
- Avoid `posts_per_page => -1` on anything that can grow. Avoid meta queries on large unindexed meta tables.
- Autoloaded options load on every request: set `autoload` to false (`'no'` on older WordPress) for large or rarely used options.
- Use Action Scheduler (bundled with WooCommerce) for background work instead of long requests or bare WP-Cron for heavy jobs.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh woocommerce wp-content/plugins/my-plugin   # or: wordpress
```
This runs WPCS (the `WordPress` ruleset) and the security scan. For plugins aimed at WordPress.org, also run the official Plugin Check: `wp plugin check my-plugin`.

## Common breakages to check in review
- AJAX/REST handlers with a nonce but no capability check, or the reverse.
- `$_POST` values echoed back into an admin page without escaping.
- Order code using post meta (breaks on HPOS stores), or checkout customisations that only exist on the classic shortcode checkout.
- Missing prefixes that fatal-error with another plugin.
- Assets enqueued on every admin page, or on the whole storefront when needed on one page.
