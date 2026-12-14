---
name: magento
description: "Write, fix and review Magento 2 / Adobe Commerce / Mage-OS code (modules, plugins, observers, admin controllers, layout XML, PHTML templates, UI components, GraphQL and REST APIs, declarative schema, cron, checkout JS) the way Adobe's coding standard and Marketplace review expect, then verify it with the Magento2 phpcs standard. Use this whenever the user touches anything under app/code, a module with registration.php and etc/module.xml, Magento layout or di.xml, or reports Magento problems after deploy (blank admin, 404 for new pages, stale DI, missing styles), even if they only say \"my store\" and the files are Magento."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# Magento 2 / Adobe Commerce

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for security basics. This file adds what is specific to Magento. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Versions
- Read the version from `composer.lock` (`magento/product-community-edition` or `magento/product-enterprise-edition`) or from `bin/magento --version`.
- The supported PHP versions change between 2.4.x releases: 2.4.7 runs PHP 8.2–8.3 and 2.4.8 runs PHP 8.3–8.4, and 2.4.9 moves on again. Check Adobe's system requirements page for the exact release before using newer PHP syntax.
- Mage-OS is a compatible fork: the same rules apply.
- A module that claims "2.4.x" must compile on the oldest 2.4 release it supports, not only the newest. Three things pass on 2.4.8 and break `setup:di:compile` on older releases: a `<plugin type="...">` that names a virtualType (fails on 2.4.4 to 2.4.7, use a real class that extends the base plugin), `Magento\Framework\ObjectManager\ResetAfterRequestInterface` (2.4.7+), and Monolog 3 types such as `Monolog\LogRecord` in a log processor (Magento uses Monolog 2 before 2.4.8). The scan reports them as `MAGENTO-VIRTUALTYPE-PLUGIN` and `MAGENTO-NEW-FRAMEWORK-API`.

## Module anatomy
- `registration.php` + `etc/module.xml` (with `<sequence>` for every module you depend on) + `composer.json`.
- For new modules, use **declarative schema** (`etc/db_schema.xml` plus the generated `db_schema_whitelist.json`) and data/schema **patches**. Do not add `setup_version` to `module.xml` or create `InstallSchema`/`UpgradeSchema` scripts: that is the legacy path and mixing the two causes upgrade surprises.
- Keep the area split: `etc/frontend/`, `etc/adminhtml/`, `etc/webapi_rest/`, `etc/graphql/`. A plugin or preference declared globally runs everywhere and slows everything down.

## Where files go (wrong folder = silently ignored)
| File | Location |
|---|---|
| ACL, module, di, events, crontab | `etc/` (area-specific: `etc/adminhtml/`, `etc/frontend/`) |
| Admin routes and menu | `etc/adminhtml/routes.xml`, `etc/adminhtml/menu.xml`, `etc/adminhtml/system.xml` |
| Layout XML | `view/adminhtml/layout/` or `view/frontend/layout/` (**not** `etc/`) |
| Templates | `view/<area>/templates/`, referenced as `Vendor_Module::path/file.phtml` |
| UI components | `view/<area>/ui_component/` |
| JS, CSS, images | `view/<area>/web/` |

The layout file name is the page handle: `<route id>_<controller folder>_<action class>.xml`, all lowercase, for example `vendor_orders_export_index.xml` for route id `vendor_orders`, controller folder `Export`, action class `Index`. A wrong name or folder gives a blank page with no error.

## Architecture rules
- **Constructor dependency injection only.** Never `ObjectManager::getInstance()` in module code (factories and generated code are the exception). Inject interfaces (`Api\...Interface`) rather than concrete models. Use `\Proxy` (in di.xml) for heavy dependencies that are rarely used.
- **Extend, do not replace.** Prefer, in order: plugins (before/after) → observers → preferences. Avoid `around` plugins unless you must stop the original call, because they break the call stack for everyone after you. Plugins only work on public methods of non-final classes created by the object manager.
- **Service contracts:** repositories plus `SearchCriteriaBuilder` for reading and writing entities. Never call `$model->load()`/`->save()` on resource models from new code. Use the repository or the resource model's `save()`.
- **No business logic in templates.** Put it in a ViewModel (an `ArgumentInterface` passed via layout XML), not in the Block, and never in the PHTML file.
- **Collections:** never load inside a loop (N+1). Add filters before `load()`. Select only the attributes you need. Use `->setPageSize()` for anything that can grow.

## Admin
- Admin controllers extend `\Magento\Backend\App\Action` (never the storefront `\Magento\Framework\App\Action\Action`, which skips admin authentication) and define `public const ADMIN_RESOURCE = 'Vendor_Module::resource';`. Declare the resource in `etc/acl.xml`.
- Admin forms post with the form key automatically when built with UI components or `\Magento\Backend\Block\Widget\Form`. For hand-written forms, include `$block->getFormKey()` and keep the controller on `HttpPostActionInterface`.
- Layout `<block>` elements are **not** protected by an `acl` attribute: it is silently ignored. Use `aclResource="Vendor_Module::resource"` on the block, and still enforce ACL in the controller.
- System config: `etc/adminhtml/system.xml` with a `resource` on the section, secrets with `backend_model="Magento\Config\Model\Config\Backend\Encrypted"`, read via `ScopeConfigInterface` with the right scope.

## Storefront output and XSS
- In PHTML templates, escape every dynamic value with the `$escaper` variable (available in all templates since 2.4): `escapeHtml()`, `escapeHtmlAttr()`, `escapeUrl()`, `escapeJs()`, and `escapeCss()`. `$block->escapeHtml()` still works but is deprecated.
- Pass data to JS through `x-magento-init` / `data-mage-init` JSON built with `$escaper->escapeHtmlAttr($jsonHelper->jsonEncode($config))` or a serializer, never by printing PHP values into inline script.
- `cacheable="false"` on any layout block makes the **whole page** uncacheable for full-page cache (and Varnish). For customer-specific data, use customer-data sections (`sections.xml` + a JS component) or an AJAX endpoint.

## JavaScript and checkout
- Customise core JS with RequireJS **mixins** (`requirejs-config.js` → `config.mixins`), not by copying the core file into the theme.
- Checkout steps, payment renderers and summary items are UI components declared in `checkout_index_index.xml`. Test both the guest and logged-in flows.
- Since 2.4.7, payment pages use Subresource Integrity hashes for scripts. After changing JS, deploy static content so the hashes are regenerated, or checkout scripts will be blocked.
- Third-party domains your JS loads from must be allowed in `etc/csp_whitelist.xml`, or the browser's Content Security Policy will block them in restrict mode.

## APIs
- REST: `etc/webapi.xml` with a `<resource ref="Vendor_Module::resource"/>`. Use `anonymous` only for genuinely public data, and `self` for customer-owned data, plus an ownership check in the service.
- GraphQL: resolvers implement `ResolverInterface`. Check `$context->getExtensionAttributes()->getIsCustomer()` and the owner of every customer record you return. Throw `GraphQlAuthorizationException` / `GraphQlInputException`, never raw exceptions with internal details. Batch-load to avoid N+1 in list resolvers.

## Database
- Through the connection: `$connection->select()->from(...)->where('entity_id = ?', $id)`, `->where('sku IN (?)', $skus)` with an array, and `$connection->insertOnDuplicate()`. Never concatenate values into SQL strings, and allowlist sort columns and directions.
- Table names through `$resource->getTableName()` so table prefixes work.

## Cron and queues
- Keep cron jobs short and idempotent. Lock with `\Magento\Framework\Lock\LockManagerInterface` if two runs must not overlap. Move long work to a message queue consumer.

## Deploy steps the user must run
Tell the user which of these the change needs (production mode):
- New module, or schema / patch changes → `bin/magento setup:upgrade` (in production this also clears `pub/static`, so a static deploy must follow, or the admin and storefront lose their styles).
- Constructor, plugin or di.xml changes → `bin/magento setup:di:compile`.
- Template, JS, LESS or layout changes → `bin/magento setup:static-content:deploy <locales> -f` (production), then `bin/magento cache:flush`.
- Run these commands as the web-server user, not root. Compiling as root leaves `generated/` unwritable for PHP-FPM.
- Reload PHP-FPM after compiling when OPcache timestamp validation is off; otherwise PHP keeps serving the old compiled code.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh magento app/code/Vendor/Module
```
The Magento2 phpcs standard is the same one Adobe uses for Marketplace review. Its severity-10 findings are blockers; also fix lower-severity warnings in code you wrote. To check only the Marketplace blockers on existing code, run with `PHPCS_SEVERITY=10`. Run the module's unit tests:
`vendor/bin/phpunit -c dev/tests/unit/phpunit.xml.dist app/code/Vendor/Module/Test/Unit`

## Common breakages to check in review
- An admin controller without `ADMIN_RESOURCE`, or one extending the storefront Action class.
- Customer GraphQL/REST data returned without an ownership check (IDOR).
- `cacheable="false"` added to a common handle such as `default`, `catalog_product_view` or `cms_page_view`.
- A plugin on a method that is final, private or called on `$this` internally (it will never run).
- A plugin whose `type` is a virtualType (compile fails on Magento 2.4.4 to 2.4.7).
- Observers doing heavy work on `controller_action_predispatch` or `sales_order_save_after`, which slows every request or order.
- An upgrade-unsafe template override copied from core when a layout argument or mixin would do.
