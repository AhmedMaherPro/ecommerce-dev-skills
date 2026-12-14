---
name: shopware
description: "Write, fix and review Shopware 6 plugins and apps (DAL entities and repositories, event subscribers, service decoration, Storefront Twig and JS plugins, Administration Vue components, Store API and Admin API routes, migrations, app manifests and webhooks), then verify with shopware-cli extension validate and the security scan. Use this whenever the user works on a composer.json of type shopware-platform-plugin, a manifest.xml app, src/Resources/config/services.xml, or Shopware Twig with sw_extends, even if they just call it \"my shop plugin\"."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# Shopware 6 plugins and apps

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for the security basics. This file adds the Shopware specifics. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Versions
- Read `shopware/core` in `composer.lock` and the plugin's `composer.json` `require` constraint. Each minor (6.5, 6.6, 6.7) removes deprecated APIs. Run the validator against the target version (`--target-version`, see Verify).
- **Plugin or app?** Plugins run PHP inside the shop (self-hosted only). Apps run on your own server and talk to Shopware over the API and webhooks, which is the only way to extend Shopware SaaS. Choose before you write code.

## Plugin architecture
- Services in `src/Resources/config/services.xml` (or PHP config) with autowiring where the version supports it. Extend behaviour by **decorating** services (`decorates=`) and **event subscribers**. Do not copy core classes.
- **Data Abstraction Layer (DAL):** read and write through repositories (`sales_channel.product.repository`, `order.repository`) with a `Criteria` (filters, associations, limits). Always pass the right `Context` / `SalesChannelContext`: it carries language, currency and permission scope. Avoid raw SQL. If you use DBAL for performance, bind every parameter.
- Custom entities: an `EntityDefinition` plus a migration (`src/Migration/Migration<timestamp>...`). Never modify core tables in a migration.
- Configuration in `src/Resources/config/config.xml`, read through `SystemConfigService` with the sales-channel ID.
- Heavy or slow work goes to the message queue (`MessageBus`, async handlers), not into the request or the event subscriber.

## Storefront and Administration
- Twig: extend with `{% sw_extends '@Storefront/storefront/...' %}` and override **blocks**, never whole templates. Twig auto-escapes; `|raw` disables it, so use it only for trusted HTML (CMS content already sanitized by Shopware).
- Storefront JS: register JS plugins through the plugin manager. Build with `bin/build-storefront.sh` (or `shopware-cli extension build`).
- Administration: Vue components registered via `Shopware.Component.register/override`. Use the ACL system (`acl.can('product.editor')`) and declare privileges for any new admin module.

## Security
- **Store API / Admin API routes:** define the route scope (`_routeScope`: `store-api`, `storefront`, `api`). Admin API routes need the right ACL privileges. Store API routes that return customer data must require a logged-in customer (`_loginRequired`) and filter by `$context->getCustomer()->getId()`.
- **CSRF:** since 6.5 the storefront relies on SameSite cookies (`lax` by default) instead of CSRF tokens. The `sw_csrf` Twig function and the `csrf` storefront config were removed, so older plugins that use them must be updated. Keep state-changing storefront actions on POST routes, and do not set `cookie_samesite` to null. Storefronts embedded in a cross-site iframe need extra care, because lax cookies are not sent there.
- **Apps:** verify the `shopware-shop-signature` header on every webhook and action-button request with the app secret (HMAC-SHA256) before trusting it, and store each shop's credentials separately.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh shopware custom/plugins/MyPlugin
```
This runs `shopware-cli extension validate` (it covers PHPStan, coding standards and Shopware-specific checks; add `--target-version 6.7` to check against a specific release) and the security scan. Run your PHPUnit tests through the Shopware test bootstrap.

## Common breakages to check in review
- Repository calls with `Context::createDefaultContext()` in storefront code (wrong language and currency, and permissions bypassed).
- DBAL queries built with string concatenation.
- Store API routes returning customer data without `_loginRequired` and an owner filter.
- Whole-template overrides instead of block overrides (they break on every update).
