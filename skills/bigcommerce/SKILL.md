---
name: bigcommerce
description: "Build, fix and review BigCommerce storefronts and apps (Stencil themes with Handlebars templates, front matter and theme config, Catalyst headless Next.js storefronts on the GraphQL Storefront API, and single-click apps using the REST/GraphQL Management APIs and webhooks), then verify with the security scan and the project's lint and typecheck. Use this whenever the user works on a theme with templates/layout/base.html and schema.json, a Catalyst project, or BigCommerce API and webhook code, even if they only say \"my BigCommerce store\"."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# BigCommerce (Stencil, Catalyst, apps)

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for the security basics. BigCommerce is SaaS: you build themes, headless storefronts or apps against its APIs. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Pick the right surface
- **Stencil:** the native theme framework (Handlebars templates, SCSS, JS bundled with Stencil CLI). Use it for standard hosted storefronts. Stencil CLI needs Node 20+ (check the current docs for the exact version).
- **Catalyst:** the official headless storefront (Next.js + React + the GraphQL Storefront API), hosted by you (Vercel or any Node/Docker host). Use it for composable or custom storefront needs.
- **Apps:** server-side apps that use the Management APIs with OAuth, installed by merchants.

## Stencil themes
- Data comes from **front matter** at the top of templates (and optional GraphQL in front matter). Request only what the page needs, because every resource requested slows rendering.
- `{{var}}` escapes HTML; `{{{var}}}` does not. Use triple-stash only for HTML that merchants entered in the admin (descriptions, widgets), never for URL parameters or customer input.
- Settings that merchants change go in `config.json` / `schema.json` (theme editor), not hard-coded.
- Use the theme's `lazysizes` / responsive image helpers (`getImageSrcset`) and keep third-party scripts out of the critical path (Script Manager with the right placement).
- Test with `stencil start` against a real store, and `stencil bundle` before upload (it fails on template errors).

## Catalyst (Next.js)
- Follow Catalyst's structure and its GraphQL client. Keep the Storefront API token server-side where the Catalyst architecture expects it, and never put the Management API (admin) token in the browser bundle.
- Customer data: use the customer access token flow from Catalyst. Never trust a customer ID from the client.
- `pnpm lint` and TypeScript must pass. ESLint runs in the Next.js build and fails it on errors.

## Apps
- OAuth install flow: exchange the code server-side and store the access token encrypted, per store hash.
- Verify the `signed_payload_jwt` (JWT signed with your client secret) on load, uninstall and remove-user callbacks before trusting the store hash or user.
- Webhooks: create them with custom headers that carry a secret you check on receipt, respond fast and process asynchronously, and make handlers idempotent (BigCommerce retries).
- Respect API rate limits (read the rate-limit headers), and paginate.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh bigcommerce-stencil path/to/theme
bash ../commerce-dev/scripts/verify.sh bigcommerce-catalyst path/to/catalyst
```
Stencil has no separate linter: the scan checks triple-stash and secrets, and `stencil bundle` catches template errors. Catalyst runs lint and the TypeScript check.

## Common breakages to check in review
- `{{{ }}}` on values that can come from the URL or the customer.
- An API token committed in theme JS or a Catalyst client component.
- App callbacks that trust `store_hash` without verifying the signed JWT.
