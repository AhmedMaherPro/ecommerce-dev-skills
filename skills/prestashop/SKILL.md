---
name: prestashop
description: "Write, fix and review PrestaShop 1.7, 8 and 9 modules (hooks, front and admin controllers, Symfony back-office pages, Smarty and Twig templates, payment and carrier modules, overrides) to PrestaShop's coding standard and Validator rules, then verify with the PrestaShop php-cs-fixer ruleset and the security scan. Use this whenever the user works on a folder with a class extending Module / PaymentModule, _PS_VERSION_ checks, .tpl templates, or asks about PrestaShop Addons validation, even if they just say \"my shop module\"."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# PrestaShop modules

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for the security basics. This file adds the PrestaShop specifics. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Versions
- Read `_PS_VERSION_` from `config/autoload.php` / `app/AppKernel.php`, and the module's `ps_versions_compliancy`. PrestaShop 1.7, 8 and 9 differ in Symfony version, PHP version and back-office pages. Write for the lowest declared version, and test on each major you claim.
- The official developer docs are versioned (devdocs.prestashop-project.org/9/, /8/ and so on). Read the page for your target version.

## Module structure
- Main class `class MyModule extends Module` in `mymodule/mymodule.php`, with `name`, `tab`, `version`, `author`, `need_instance`, `ps_versions_compliancy` and `bootstrap = true`.
- Every PHP file starts with `if (!defined('_PS_VERSION_')) { exit; }`. Every folder contains the standard `index.php`. The Validator checks both.
- `install()` registers hooks (`$this->registerHook('displayHeader')`) and creates **your own** tables. `uninstall()` removes them and your configuration. Never alter core tables.
- Namespaced classes go through `composer.json` autoloading (`"autoload": {"psr-4": ...}`), shipped with the module's `vendor/`.

## Extending PrestaShop
- Use **hooks** first (display and action hooks). If no hook exists, consider a decorator for Symfony services. Use **overrides** only as a last resort: they conflict with other modules and many marketplaces reject them. Do not remove or rename default hooks.
- Front controllers extend `ModuleFrontController`. Admin pages on PrestaShop 8 and 9 should be Symfony controllers (`FrameworkBundleAdminController`) with routes in `config/routes.yml` and Twig templates. Legacy `ModuleAdminController` still exists for old-style pages.
- Configuration: `Configuration::get/updateValue`, prefixed with the module name. Secrets belong in configuration, not code.

## Security
- **Input:** `Tools::getValue()` returns raw input. Cast IDs with `(int)`, validate with the `Validate::is*` methods, and escape strings for SQL with `pSQL()` (`bqSQL()` for identifiers inside backticks). Prefer `DbQuery` or Doctrine with parameters for new code.
- **Output:** PrestaShop 1.7 was designed to escape front-office Smarty variables by default (`nofilter` opts out), but independent security testing on 1.7 and 8 found cases where plain `{$var}` output was not escaped. Do not rely on the default: escape untrusted values explicitly with `|escape:'htmlall':'UTF-8'` (and `|escape:'javascript':'UTF-8'` inside scripts). Never use `nofilter` on data a customer or a URL can influence. Twig (Symfony pages) auto-escapes; avoid `|raw`.
- **CSRF and tokens:** front controllers handling forms or AJAX check `Tools::getToken(false)` / a `token` parameter. Legacy admin controllers use admin tokens (`Tools::getAdminTokenLite('AdminModules')`). Symfony admin pages use Symfony's CSRF protection and `@AdminSecurity` attributes/annotations for permissions.
- **Ownership:** front controllers serving orders, addresses or carts must check that the record belongs to `$this->context->customer->id`.
- **Uploads:** check the extension and MIME type, store with a generated name, and never inside a web-executable path.
- **Payment modules:** validate the order with `validateOrder()` only after verifying the provider's signature and the amount and currency. Guard against double callbacks.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh prestashop modules/mymodule
```
This runs the PrestaShop php-cs-fixer ruleset (`prestashop/php-dev-tools`, the same one the Validator's "Standards" check uses), the `_PS_VERSION_` and `index.php` structure checks, and the security scan. Before submitting to PrestaShop Addons, also upload the zip to the official PrestaShop Validator.

## Common breakages to check in review
- `Tools::getValue()` concatenated into SQL without `pSQL()` / `(int)`.
- Admin AJAX endpoints without a token and permission check.
- Overrides of core classes that another module also overrides.
- Uninstall that leaves tables and configuration behind, or deletes data that is not the module's own.
