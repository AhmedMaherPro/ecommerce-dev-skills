---
name: opencart
description: "Write, fix and review OpenCart 3 and 4 extensions (modules, payment and shipping extensions, admin pages, catalog controllers, events, OCMOD modifications, Twig templates) in an upgrade-safe way, with the version-specific traps of OpenCart 4.0.x vs 4.1, then verify with PSR-12 phpcs and the security scan. Use this whenever the user works on admin/controller or catalog/controller code, an extension with install.json, OCMOD XML, or OpenCart events, even if they only call it \"my shop extension\"."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# OpenCart extensions

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for the security basics. OpenCart has no official coding-standard ruleset and changed its extension system between majors, so version awareness matters more here than anywhere else. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Versions: check before writing anything
- Read `VERSION` in `admin/index.php` / `index.php`.
- **OpenCart 3.0.x:** extensions live in core folders (`admin/controller/extension/module/...`). Modifications are made with **OCMOD** XML (`install.ocmod.zip`). Admin permission checks use `$this->user->hasPermission('modify', 'extension/module/name')`, and admin links carry `user_token`.
- **OpenCart 4.x:** extensions are self-contained under `extension/<vendor_ext>/admin|catalog/...` with an `install.json`, namespaced classes (`namespace Opencart\Admin\Controller\Extension\MyExt\Module;`), and are installed from the Extension Installer.
  - **4.0.0.0 removed OCMOD.** Changes to core behaviour must use **events**. OCMOD returned in **4.1.0.0**, but events are still the preferred, upgrade-safe way.
  - Event action syntax changed in **4.0.2.0**: `extension/myext/module/name.method` (dot) instead of the `|` separator used in 4.0.0–4.0.1, and `addEvent()` takes an array instead of positional arguments. Code that must support both needs a version check.
- **OpenCart 5** is in development (the main branch reports `5.0.0.0 Alpha`). Do not claim 5.x compatibility until you have tested on a release.
- Never write one extension that "works on 3 and 4" without testing both. The structures are different.

## Events (preferred extension point)
- Register on install with `$this->model_setting_event->addEvent([...])` (4.0.2+) using a unique code, and delete it on uninstall.
- Handler signatures: `before` events receive `&$route, &$args` (and can change args), `after` events receive `&$route, &$args, &$output` (and can change the output).
- Prefer events over OCMOD edits to core files. Every OCMOD search/replace is a merge conflict waiting for the next update.

## Security
- **Admin:** every admin action that changes data checks `$this->user->hasPermission('modify', '<route>')` and returns an error otherwise. Every admin link and form carries `user_token`. Never trust a hidden field for authorization.
- **Database:** OpenCart's DB layer has no bound parameters. Cast numbers with `(int)` / `(float)`, wrap strings with `$this->db->escape()`, and quote them. Allowlist sort and order fields (OpenCart's own list pages do this; copy that pattern).
- **Output:** OpenCart has historically configured Twig with `autoescape` disabled. Check your version's Twig setup. If it is off, escape in Twig with `|e` or `|escape`, or escape in the controller with `htmlspecialchars($value, ENT_QUOTES, 'UTF-8')`. Values read through `$this->request` are run through `htmlspecialchars(..., ENT_COMPAT)` by OpenCart's request object. ENT_COMPAT encodes double quotes but **not single quotes**, so a request value printed inside a single-quoted HTML attribute is still exploitable. Always use double-quoted attributes, do not double-escape request values, and never decode them back into HTML output.
- **Catalog (storefront) controllers:** check that orders, addresses and downloads belong to `$this->customer->getId()` before returning them.
- **Payment callbacks:** verify the provider signature and the order total and currency before calling `addHistory` (4.x) / `addOrderHistory` (3.x) with a paid status. Make the callback idempotent.

## Structure and quality
- Language strings in `language/en-gb/...`; settings stored through `model_setting_setting->editSetting('module_name', ...)`, prefixed with the extension code.
- Keep SQL in model files. Controllers orchestrate; templates only display.
- Create your own tables on install (`CREATE TABLE IF NOT EXISTS` with the `DB_PREFIX`) and drop them on uninstall.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh opencart extension/myext
```
This runs a phpcs ruleset built for OpenCart's own style (`../commerce-dev/assets/phpcs-opencart.xml`: tab indentation, forbidden functions, dead code, deprecated functions; OpenCart's own core passes it almost cleanly, while PSR-12 would report hundreds of style errors on it), the admin permission-check structure test for extension controllers, and the security scan. Test install, uninstall and reinstall on each OpenCart version you claim.

## Common breakages to check in review
- Admin `save()` without `hasPermission('modify', ...)`.
- Request values inside SQL without `(int)` or `$this->db->escape()`.
- 4.0.0–4.0.1 vs 4.0.2+ event syntax mismatch (the event silently never fires).
- OCMOD on 4.0.x (unsupported there), or OCMOD replacing large core blocks on 3.x.
