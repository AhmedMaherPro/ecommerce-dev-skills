---
name: shopify
description: "Build, fix and review Shopify themes (Liquid sections, blocks, snippets, Online Store 2.0 JSON templates, theme app blocks) and Shopify apps (embedded admin apps, theme app extensions, checkout and function extensions, webhooks, Admin GraphQL API usage) to Shopify's current requirements, then verify with Theme Check and the security scan. Use this whenever the user edits .liquid files, a theme with layout/theme.liquid, a project with shopify.app.toml, Shopify webhooks or Admin API code, or asks about App Store review, even if they only say \"my store theme\" or \"my app\"."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# Shopify themes and apps

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for the security basics. Shopify is hosted (SaaS): you never touch the server, so most rules are about the theme and app contracts that Shopify enforces. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Check current requirements first
Shopify changes requirements often (API versions are released quarterly, and App Store rules are updated). Before relying on a detail here, check shopify.dev for the current API version and App Store requirements, and pin your app to a specific supported `api_version`.

## Themes
- **Online Store 2.0:** JSON templates (`templates/*.json`) referencing sections. Sections declare a `{% schema %}` with settings, blocks and presets so merchants can edit them in the theme editor. Avoid hard-coding content merchants will want to change.
- Include `{"type": "@app"}` in the blocks of sections where app blocks make sense, so apps can be added without code edits.
- **Liquid does not auto-escape.** `search.terms` is raw visitor input: always output it with `| escape` (Shopify's reference theme, Dawn, does this everywhere). Escape any value you build yourself from user-controlled data, and use `| json` when passing values into `<script>`. Shopify escapes translated content by default, so passing a value as a parameter of a normal translation key (`{{ 'templates.search.results_with_count' | t: terms: search.terms, count: search.results_count }}`, Dawn's pattern) is safe. Keys ending in `_html` are not escaped, so never pass user input into them. When unsure whether Shopify has already escaped an object's value, follow what Dawn does for that object, or escape.
- **Performance:** use `image_url` with explicit `width` and `image_tag` (it adds responsive `srcset`, `loading` and dimensions). Lazy-load below the fold. Keep render-blocking JS out of `<head>`. Prefer `defer` and native web components. Avoid loops over large collections. Paginate with `{% paginate %}`.
- **Accessibility:** a real `<button>` for actions, labels for inputs, `alt` text from the image's alt, visible focus states, and sufficient colour contrast. Theme Store review checks these.
- Translations live in `locales/*.json` and are used with `{{ 'key' | t }}`. Never hard-code storefront text.
- Do not edit a live theme directly. Work on a duplicate or development theme (`shopify theme dev`), then publish.

## Apps
- Build new apps with the current Shopify app template (React Router / Remix-based, via `shopify app init`) and Shopify CLI. Configuration lives in `shopify.app.toml`.
- **Admin API:** new public apps must use the **GraphQL Admin API**; REST is legacy. GraphQL rate limits are cost-based, so request only the fields you need, paginate with cursors, and use bulk operations for large exports.
- **Authentication:** embedded apps use App Bridge session tokens (token exchange in the current template). Do not roll your own OAuth unless you have to, and never expose access tokens to the browser.
- **Scopes:** request the minimum access scopes the features need. Reviewers reject excess scopes.
- **Webhooks:** subscribe in `shopify.app.toml`. Verify `X-Shopify-Hmac-Sha256` against the **raw** request body with a constant-time comparison before acting (the template's `authenticate.webhook` does this). Respond fast and process asynchronously. Make handlers idempotent (`X-Shopify-Webhook-Id`).
- **Mandatory privacy webhooks** (`customers/data_request`, `customers/redact`, `shop/redact`) must be implemented for public apps.
- **Theme integration:** use theme app extensions (app blocks and app embeds). Writing to theme files through the Asset API is restricted. Never inject scripts by editing merchants' themes.
- **Checkout:** customise with Checkout UI extensions and Shopify Functions (discounts, delivery, payment customisations). `checkout.liquid` and script-tag checkout edits are no longer supported.
- **Billing:** charge through the Billing API (app subscriptions / one-time charges) for public apps.
- **Uninstall:** handle `app/uninstalled`. Delete or stop using the shop's token, and remove data as your privacy policy says.

## Security specifics
- Store shop access tokens encrypted. Scope every database query by `shop` domain. Validating `shop` from the session is the multi-tenant equivalent of an ownership check.
- Validate the `shop` parameter format (`*.myshopify.com`) before using it in any redirect or request.
- App proxy requests: verify the `signature` query parameter.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh shopify-theme path/to/theme
bash ../commerce-dev/scripts/verify.sh shopify-app path/to/app
```
Theme: `shopify theme check` (Theme Check) plus the security scan. App: your lint setup plus the scan (webhook HMAC, secrets). Also test the app on a development store with `shopify app dev`.

## Common breakages to check in review
- Unescaped `search.terms` or form values in Liquid.
- Webhook handlers that parse JSON before verifying the HMAC, or verify against re-serialised JSON.
- Database queries in an app not scoped to the current shop (one merchant can read another's data).
- Large images without `width`, render-blocking scripts in `<head>`, and N+1 Liquid loops.
