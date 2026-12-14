---
name: drupal
description: "Write, fix and review Drupal 10 and 11 modules and themes, including Drupal Commerce (services and dependency injection, OOP hooks, routes and access, Form API, render arrays and cache metadata, entities and fields, config schema, Twig), then verify with Drupal Coder (Drupal and DrupalPractice phpcs standards) and the security scan. Use this whenever the user works on a folder with a .info.yml, .module or .routing.yml file, Drupal Commerce code, or asks about drupal.org security review, even if they only say \"my site module\"."
license: MIT
compatibility: "Pairs with the commerce-dev skill from the same repository, which holds the shared workflow and the verification scripts (bash, python3, php). Install both."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# Drupal and Drupal Commerce

Read `../commerce-dev/SKILL.md` for the shared workflow and `../commerce-dev/references/security.md` for the security basics. This file adds the Drupal specifics. If the `commerce-dev` folder is not next to this skill, install it first (`npx skills add AhmedMaherPro/ecommerce-dev-skills --skill commerce-dev`). Without it, the rules here still apply, but the verification scripts are not available, so say that the work is unverified.

## Versions
- Read `core_version_requirement` in the module's `.info.yml` and the installed core in `composer.lock` (`drupal/core`). Drupal 10 and 11 differ in deprecations and PHP versions. Use `drupal-check` / `phpstan-drupal` or Upgrade Status to find deprecated API use before claiming 11 compatibility.
- Drupal Commerce: read `drupal/commerce` in `composer.lock` and check its release notes for your core version.

## Architecture
- **Services and dependency injection.** Inside classes (controllers, forms, plugins, event subscribers), inject services through the constructor (`create()` + `ContainerInjectionInterface` / `ContainerFactoryPluginInterface`). `\Drupal::service()` static calls belong only in procedural code (`.module` files) where DI is not available.
- **Hooks:** Drupal 11.1+ supports OOP hooks with `#[Hook('hook_name')]` attributes on classes in `src/Hook/`. Use them for new code when the minimum core version allows. Otherwise use procedural hooks in `.module`.
- **Entities:** load and query through the entity type manager (`getStorage('node')->loadMultiple()`), and use entity queries with `->accessCheck(TRUE)` (or an explicit `FALSE` with a reason). The access check argument is mandatory in current Drupal.
- **Config:** ship defaults in `config/install`, describe them in `config/schema/*.yml` (missing schema breaks translation and validation), and read them through `ConfigFactoryInterface`.
- **Cache metadata:** every render array that depends on something must declare it: `#cache` `tags` (`node:5`, `config:my.settings`), `contexts` (`user.permissions`, `url.query_args`) and `max-age`. Missing metadata causes the classic "the wrong user sees someone else's content" bug, or content that never updates.

## Security
- **Routes:** every route in `*.routing.yml` has `requirements` (`_permission`, `_entity_access`, `_custom_access`, `_role`). `_access: 'TRUE'` is only for genuinely public pages. Define new permissions in `*.permissions.yml`.
- **Forms:** the Form API adds CSRF tokens automatically. For links that change state (GET), add `_csrf_token: 'TRUE'` to the route requirements.
- **Output:** Twig auto-escapes. In PHP, render user text with `#plain_text`, or use `#markup` only with trusted or filtered content (`Xss::filter()` / `Xss::filterAdmin()`). Never `|raw` user data. Translate with placeholders: `@var` (escaped), `%var` (escaped and emphasised); `:var` is for URLs.
- **Database:** `$connection->select()` / the query builder, or `->query('... WHERE nid = :nid', [':nid' => $nid])`. Never concatenate values into SQL. `db_query()` no longer exists.
- **Commerce:** never trust prices or totals from the client. Recalculate through order refresh and price resolvers. Payment gateways (`OnsitePaymentGatewayBase` / `OffsitePaymentGatewayBase`) must verify the provider's notification signature in `onNotify()`.

## Verify
```bash
bash ../commerce-dev/scripts/verify.sh drupal web/modules/custom/my_module
```
This runs Drupal Coder (the `Drupal` and `DrupalPractice` phpcs standards, the same ones drupal.org's tooling uses), a route-access structure check, and the security scan. Also run PHPUnit (`vendor/bin/phpunit -c web/core web/modules/custom/my_module`) and `drupal-check` for deprecations.

## Common breakages to check in review
- A route without `requirements`, or with `_access: TRUE`, on a page that changes data.
- Render arrays missing cache contexts or tags (personalised content cached for everyone).
- Entity queries without `accessCheck()`.
- `\Drupal::` static calls inside classes that should use DI (untestable, and flagged by DrupalPractice).
