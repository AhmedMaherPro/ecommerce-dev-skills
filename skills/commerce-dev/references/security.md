# Cross-platform security rules for store code

Store code handles money, addresses, emails, order history and admin sessions. These rules apply on every platform; each platform skill names the exact functions to use.

## Contents
1. Input
2. Output escaping by context
3. Database
4. Authentication, authorization and CSRF
5. Files and uploads
6. Outbound requests (SSRF)
7. Shell, eval and deserialization
8. Secrets and configuration
9. Personal data and payments
10. Webhooks and callbacks
11. Logging and errors

## 1. Input
- Everything from the request is attacker-controlled: query string, POST body, JSON body, headers (including `Host` and `X-Forwarded-*`), cookies, uploaded file names and contents, and webhook payloads until their signature is verified.
- Validate against what you expect (type, length, allowed values), using allowlists rather than blocklists. Cast IDs to integers. Reject what does not match; do not "clean" it into something else and continue.
- Read input through the platform's request object, not superglobals, so the platform's own normalisation and tests apply.

## 2. Output escaping by context
Escape at output time, for the context you are writing into. One escaping function does not fit all contexts:

| Context | What to use |
|---|---|
| HTML text | HTML escape |
| HTML attribute | attribute escape (and always quote the attribute) |
| URL in `href` or `src` | URL escape plus scheme allowlist (block `javascript:`) |
| Inside `<script>` or JS strings | JSON-encode the value; never concatenate into JS |
| CSS | avoid user data in CSS; if needed, strict allowlist |
| Rich HTML a merchant entered | the platform's HTML sanitizer, with an allowlist of tags |

- Template engines that auto-escape (Twig in Drupal, Shopware and Symfony, React/JSX, Handlebars `{{ }}`) are safe until you opt out (`|raw`, `{{{ }}}`, `dangerouslySetInnerHTML`, `innerHTML`). Every opt-out needs a reason you could defend in review.
- Shopify Liquid does **not** auto-escape. Escape with `| escape` for any value that could contain user input.

## 3. Database
- Use the platform's query builder, repository or prepared statements with bound parameters. Never build SQL by concatenating request data, even "sanitised" data.
- Identifiers (table and column names, sort fields, directions) cannot be bound: map them through an allowlist.
- `LIKE` patterns: escape `%` and `_` in user input as well as binding it.
- Do not alter core tables. Create your own tables through the platform's schema or migration system, and remove them on uninstall if the platform expects that.

## 4. Authentication, authorization and CSRF
- Every admin page, admin AJAX endpoint and API route checks **both** that the user is logged in **and** that they have the specific permission for that action. "Logged in as admin" is not a permission check.
- Every state-changing request (POST, PUT, DELETE, and any GET that changes something) needs the platform's CSRF token: form key, nonce, user token or session token.
- Customer-facing endpoints must check that the record belongs to the current customer (order, address, wishlist, cart). Guessable IDs plus a missing ownership check (IDOR) is the most common data leak in store extensions.
- Never trust a customer or user ID sent by the client. Take it from the session or token.

## 5. Files and uploads
- Allowlist extensions and check the real content type. Generate the stored file name yourself. Never use the client-supplied name or path.
- Store uploads outside the web root, or in a directory where the web server cannot execute scripts.
- Cap the size. Strip path segments (`../`). Resolve the final path and check it stays inside the target directory.
- Use the platform's filesystem abstraction where it has one.

## 6. Outbound requests (SSRF)
- If a URL comes from input or config that a lower-privileged user can set, allowlist the scheme (`https`) and host, and block private, loopback and link-local addresses after DNS resolution. That includes 169.254.169.254, the cloud metadata address.
- Keep TLS verification on. `CURLOPT_SSL_VERIFYPEER => false` / `verify: false` is never an acceptable fix for a certificate error in shipped code.
- Set timeouts on every outbound call. A slow third party should not hang checkout.

## 7. Shell, eval and deserialization
- No `eval`, no `create_function`, no `assert` with strings, no `preg_replace` with `/e`.
- Avoid shell execution. If it is unavoidable, use an argument-array API (Symfony Process) or escape every argument, and never pass request data.
- Never `unserialize()` untrusted data (it allows PHP object injection). Use JSON, or `unserialize($x, ['allowed_classes' => false])` for legacy data you control.
- In JavaScript, no `eval`, `new Function`, or string arguments to `setTimeout`.

## 8. Secrets and configuration
- No API keys, passwords or tokens in code, templates or front-end bundles. Use the platform's encrypted configuration or environment variables.
- Anything shipped to the browser is public, including "hidden" config values in JS.
- Do not log secrets or full request bodies that may contain them.

## 9. Personal data and payments
- Collect and store only what the feature needs. Customer data you never stored cannot leak.
- Never store card numbers, CVV or full track data. Use the payment provider's tokens and hosted fields. Card data in your code or logs puts the whole store in PCI scope.
- Payment callbacks: verify the provider's signature, check the amount and currency against the order, and make the handler idempotent (the same callback can arrive twice).
- Respect data-subject requests: Shopify's mandatory privacy webhooks, the WordPress privacy exporters and erasers, and Magento's and Shopware's customer deletion.

## 10. Webhooks and callbacks
- Verify the signature (HMAC, or JWT for some platforms) with a constant-time comparison **before** parsing or acting on the payload.
- Use the raw request body for the signature, not a re-encoded one.
- Answer quickly and do the work asynchronously (queue or cron). Most senders retry on timeout, which causes duplicates.

## 11. Logging and errors
- Show customers a generic error. Log the detail server-side.
- Never leave debug output, `var_dump`, `print_r`, `console.log` of sensitive data, or debug flags enabled in shipped code.
