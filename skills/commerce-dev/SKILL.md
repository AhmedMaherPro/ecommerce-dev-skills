---
name: commerce-dev
description: "Write, change and review code for e-commerce and CMS platforms (Magento / Adobe Commerce, WordPress and WooCommerce, Shopify themes and apps, PrestaShop, OpenCart, Shopware 6, Drupal and Drupal Commerce, BigCommerce Stencil and Catalyst) the way each platform's maintainers expect, then prove it with the platform's own checkers. Use this skill whenever the user works on a module, extension, plugin, theme, app or integration for any of these platforms, asks for a code review or security review of such code, asks why something \"doesn't work after deploy\", or wants code that passes a marketplace or validator review, even if they never name the platform: detect it from the files."
license: MIT
compatibility: "Scripts need bash and python3; PHP platforms also need php. Official checkers are optional and installed with scripts/install_tools.sh (composer) or the platform CLI."
metadata:
  author: AhmedMaherPro
  version: "1.0.0"
  repository: https://github.com/AhmedMaherPro/ecommerce-dev-skills
---

# Commerce platform development

You are working on code that runs inside somebody's store. A mistake here costs real money: a broken checkout, a leaked customer list, a site that stops after the next platform update. The platforms below each have their own rules, and code that "works" while breaking them tends to fail at the worst moment: during a marketplace review, after an upgrade, or under traffic. So the job is not only to make it work, but to make it work the way that platform expects, and then to verify it with tools instead of with confidence.

## 1. Detect the platform first

Run the detector from the project or extension root (or pass a path):

```bash
bash <skill-dir>/scripts/detect_platform.sh [path]
```

It prints one or more of: `magento`, `wordpress`, `woocommerce`, `shopify-theme`, `shopify-app`, `prestashop`, `opencart`, `shopware`, `drupal`, `bigcommerce-stencil`, `bigcommerce-catalyst`, or `unknown`.

Then load the matching platform skill. If it is not available in this session, read its file directly from this repository:

| Detected | Skill to load | File |
|---|---|---|
| magento | `magento` | `skills/magento/SKILL.md` |
| wordpress, woocommerce | `wordpress` | `skills/wordpress/SKILL.md` |
| shopify-theme, shopify-app | `shopify` | `skills/shopify/SKILL.md` |
| prestashop | `prestashop` | `skills/prestashop/SKILL.md` |
| opencart | `opencart` | `skills/opencart/SKILL.md` |
| shopware | `shopware` | `skills/shopware/SKILL.md` |
| drupal | `drupal` | `skills/drupal/SKILL.md` |
| bigcommerce-* | `bigcommerce` | `skills/bigcommerce/SKILL.md` |

If the result is `unknown`, ask which platform and version, rather than guessing. Rules that are right for one platform are often wrong for the next one (for example, Twig escapes output automatically in Shopware and Drupal, but OpenCart has historically configured Twig with autoescape off).

## 2. Find the version before writing code

Every platform here has broken extensions between minor versions. Read the version from the project (`composer.lock`, `composer.json`, `version.php`, `wp-includes/version.php`, `install.json`, `package.json`, `.info.yml`, `shopify.app.toml`) and from the extension's own declared compatibility. If you cannot find it, say so and ask. Write code for the oldest version the extension claims to support, and check the platform file for version traps.

## 3. Work in this order

1. **Read before writing.** Open the files your change touches and the code that calls them. Look for an existing helper, service or pattern in the codebase and reuse it. A second way of doing the same thing is a maintenance cost and often a bug.
2. **Extend, never edit core or vendor code.** Every platform here gives you an extension point (plugins, hooks, events, decorators, observers, theme app extensions). Editing core files is lost on the next update and usually fails marketplace review.
3. **Treat every input as hostile** and every output as needing the escaping that matches its context. The cross-platform rules are in `references/security.md`. Read it for any code that touches requests, the database, files, HTML, URLs, shell commands, payments or personal data.
4. **Keep the change minimal.** Solve the problem asked. Do not refactor unrelated code in the same change. If you notice an unrelated bug, report it instead of fixing it silently.
5. **Verify** (next section). Do not call the work done before this step passes.

## 4. Verify with tools, not confidence

```bash
bash <skill-dir>/scripts/verify.sh <platform> <path-to-changed-extension-or-files>
```

It runs, where available:
- a syntax check of every changed PHP file
- the platform's official coding standard or validator (Magento2 phpcs, WordPress Coding Standards, the PrestaShop php-cs-fixer ruleset, Drupal Coder, `shopware-cli extension validate`, Shopify Theme Check)
- `scripts/scan.py`: a pattern scan for dangerous constructs (eval, shell execution, unsafe deserialization, unescaped template output, SQL built from request data, disabled TLS checks, secrets in code)

Read the output and fix what it reports in the code you wrote. When a checker is not installed, the script prints the exact install command, and the summary lists it under NOT VERIFIED. `bash <skill-dir>/scripts/install_tools.sh [platform|all]` installs the official PHP checkers (Magento2, WordPress Coding Standards, Drupal Coder, the PrestaShop php-cs-fixer ruleset) into a private cache folder, `~/.cache/commerce-dev-tools`, without touching the project. Install with the user's agreement; otherwise tell the user plainly which checks did not run. Never report "verified" for a check that did not run.

The security scan is a pattern matcher, so it can miss things and can flag safe code. Treat a finding as a question to answer ("is this input trusted here?"), not as proof. Treat a clean scan as necessary, not sufficient. Once you have traced a finding and confirmed it is safe, you may mark that line with a `commerce-scan: ignore` comment, and say so in your report.

Also run the project's own tests if it has them (`vendor/bin/phpunit`, `npm test`, `composer test`), and for behaviour changes, exercise the change for real (a request, a CLI command, a page load), not just the linters.

## 5. Reviewing code

When asked to review (a diff, a module, a third-party extension), use the format in `references/review.md`: findings ranked by severity, each with file and line, what breaks, and the concrete fix. Run `verify.sh` on the reviewed code and include its results. Say clearly what you did not check.

## 6. Reporting back

Tell the user:
- what changed (files and why)
- what you verified and how (the commands and their results)
- what you could not verify, and why
- any deploy steps the change needs (cache flush, compile, static content, migrations, permissions)

The deploy steps matter most. The most common "it doesn't work" report on these platforms is code that is correct but was never compiled, migrated or cache-cleared on the server.
