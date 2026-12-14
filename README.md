# E-commerce Dev Skills

Agent skills that make AI coding assistants (Claude Code, Codex, Cursor, and others) write and review e-commerce code the way each platform's maintainers expect, and then **prove it with the platform's own checkers** instead of with confidence.

| Platform | What it covers | Official checker it runs |
|---|---|---|
| **Magento 2 / Adobe Commerce / Mage-OS** | modules, plugins, admin, layout, PHTML, checkout JS, GraphQL/REST, declarative schema, deploy steps | Magento2 phpcs standard (the one Adobe's Marketplace review uses) |
| **WordPress + WooCommerce** | plugins, themes, REST, AJAX, payment gateways, HPOS, block checkout | WordPress Coding Standards 3 (+ Plugin Check if `wp` is installed) |
| **Shopify** | Liquid themes (OS 2.0), apps, webhooks, theme app extensions, checkout extensions | Shopify Theme Check |
| **PrestaShop 1.7 / 8 / 9** | modules, hooks, Symfony admin pages, Smarty/Twig, payment modules | PrestaShop php-cs-fixer ruleset (the Validator's "Standards" check) |
| **OpenCart 3 / 4** | extensions, events, OCMOD, the 4.0.x vs 4.1 traps | an OpenCart-style phpcs ruleset (OpenCart has no official one) |
| **Shopware 6** | plugins and apps, DAL, decorators, Storefront and Administration | `shopware-cli extension validate` |
| **Drupal 10/11 + Drupal Commerce** | services and DI, OOP hooks, routes and access, cache metadata | Drupal Coder (`Drupal`, `DrupalPractice`) |
| **BigCommerce** | Stencil themes, Catalyst (Next.js), apps | lint + TypeScript (Catalyst); template scan (Stencil) |

Every platform also gets a **security and conventions scan** with rules written for store code: SQL built from request data, admin endpoints without permission checks, webhooks without signature checks, WooCommerce order code that breaks on HPOS, Magento admin controllers that skip authentication, unescaped Liquid and Handlebars output, committed API keys, disabled TLS verification, and more.

## Works with

Any AI coding tool that supports the [Agent Skills standard](https://agentskills.io), including:

| AI tool | Install with `-a` | Skills folder |
|---|---|---|
| **Claude Code** | `claude-code` | `.claude/skills/` (or install as a Claude Code plugin) |
| **OpenAI Codex** | `codex` | `.agents/skills/` |
| **Google Antigravity** | `antigravity` | `.agents/skills/` |
| **Gemini CLI** | `gemini-cli` | `.agents/skills/` |
| **Cursor** | `cursor` | `.agents/skills/` |
| **GitHub Copilot** | `github-copilot` | set by the installer |
| **Windsurf** | `windsurf` | set by the installer |
| **Cline** | `cline` | set by the installer |
| **Roo Code** | `roo` | set by the installer |
| **Kilo Code** | `kilo` | set by the installer |
| **OpenCode** | `opencode` | set by the installer |
| **Kiro CLI** | `kiro-cli` | set by the installer |
| **Amp** | `amp` | set by the installer |
| **Goose** | `goose` | set by the installer |
| **Junie (JetBrains)** | `junie` | set by the installer |
| **Trae** | `trae` | set by the installer |
| **Zed** | `zed` | set by the installer |
| **Warp** | `warp` | set by the installer |
| **Qwen Code** | `qwen-code` | set by the installer |
| **Continue** | `continue` | set by the installer |

Install into every AI tool on your machine at once:
```bash
npx skills add AhmedMaherPro/ecommerce-dev-skills --all
```

<details>
<summary>All supported AI tools (80+)</summary>

AdaL, AiderDesk, Amp, Antigravity, Antigravity CLI, AstrBot, Augment, Autohand Code CLI, Claude Code, Cline, CodeArts Agent, CodeBuddy, Codemaker, Code Studio, Codex, Command Code, Continue, Cortex Code, Crush, Cursor, Deep Agents, Devin for Terminal, Dexto, Droid, Eve, Firebender, ForgeCode, fx, Gemini CLI, GitHub Copilot, Goose, Grok Build, Hermes Agent, IBM Bob, iFlow CLI, inference.sh, Jazz, Junie, Kilo Code, Kimchi, Kimi Code CLI, Kiro CLI, Kode, Lingma, Loaf, MCPJam, MiniMax Code, Mistral Vibe, Moxby, Mux, Neovate, Ona, OpenClaw, OpenCode, OpenHands, Pi, Pochi, Posit Assistant, PromptScript, Qoder, Qwen Code, Reasonix, Replit, Roo Code, Rovo Dev, Sarvam Code, Tabnine CLI, Terramind, Tinycloud, Trae, Warp, Windsurf, ZCode, Zed, Zencoder, Zenflow.

This is the list of tools the `skills` installer supports (`npx skills add --help`). We tested the skills in Claude Code, Codex, Gemini CLI, Antigravity and Cursor.
</details>

Tools without skill support can still use the rules through [AGENTS.md](AGENTS.md).

## Why this is different

Most coding skills are a page of advice. This one is advice **plus verification**:

1. **It detects the platform and version first.** The rules that are right for one platform are often wrong for the next. For example, Twig auto-escapes in Shopware and Drupal, but OpenCart has historically turned autoescape off. The skills carry the version traps that break extensions in practice: OpenCart 4.0.0 removed OCMOD and 4.1 brought it back; the event syntax changed in 4.0.2; WooCommerce HPOS and block checkout; Shopify's GraphQL-only rule for new public apps.
2. **It runs the platform's official checker**, not a generic linter, plus a scanner for the store-specific bugs those checkers do not look for. In the WooCommerce example, WPCS catches the escaping and SQL issues, and only the scan catches the public REST route with no permission check and the HPOS breakage. See [docs/examples/woocommerce-review.md](docs/examples/woocommerce-review.md).
3. **It never pretends.** Any check that could not run is listed under `NOT VERIFIED`, with the install command. The agent is told never to report a check as verified when it did not run.
4. **It was tuned against real code, not only against its own test files.** A scanner that cries wolf gets ignored, so the rules were tested on official, well-written projects and every false positive was fixed and locked in with a regression test:

| Real codebase | Files | Critical | High | Notes |
|---|---:|---:|---:|---|
| MageMonitor (commercial Magento module) | 266 | 0 | 0 | |
| WooCommerce (official plugin) | 4,161 | 0 | 3 | all 3 are `unserialize()` on database data: real review items |
| Dawn (Shopify's reference theme) | 130 | 0 | 0 | Theme Check ran and passed |
| Cornerstone (BigCommerce's reference theme) | 326 | 0 | 0 | |
| PrestaShop official example modules | 351 | 0 | 0 | |
| Drupal `admin_toolbar` | 107 | 0 | 0 | Drupal Coder ran and passed |
| OpenCart core | 2,366 | 0 | 20 | real: shell `exec` in the cron runner, legacy md5/sha1 password checks, `unserialize()` |
| Shopware demo-data plugin | 29 | 0 | 0 | `shopware-cli extension validate` ran |

5. **It was A/B tested with AI agents.** On a top-tier model, results were equally correct with or without the skills; the skills added verification. On a smaller model, the skills raised the score from 79% to 95% and prevented two real bugs (a misdiagnosed OpenCart event and a WooCommerce plugin without HPOS declared). The one gap the test found was fixed and re-tested. Full details and limits: [docs/EVALUATION.md](docs/EVALUATION.md).
6. **It is tested.** `bash tests/run.sh` runs 109 checks: platform detection, that each rule catches the vulnerable fixture for its platform, that clean code passes, that every known false positive stays quiet, and that every file a skill refers to exists. CI also installs the official checkers and confirms that clean fixtures pass them and vulnerable ones fail. CI runs it on every push.

## Install

The skills follow the open [Agent Skills standard](https://agentskills.io) (every `SKILL.md` passes the official `agentskills validate`), so they work in any agent that reads skills: Claude Code, OpenAI Codex, Gemini CLI, Google Antigravity, Cursor, GitHub Copilot, Windsurf, Cline, OpenCode, Kiro and more.

### Any agent (recommended): the `skills` installer
```bash
npx skills add AhmedMaherPro/ecommerce-dev-skills                  # choose agents and skills interactively
npx skills add AhmedMaherPro/ecommerce-dev-skills --skill '*' -a claude-code -a codex -a gemini-cli -a antigravity -a cursor -y
npx skills add AhmedMaherPro/ecommerce-dev-skills --skill '*' -g   # for your user, in every project
```
Tested: this installs all 9 skills into `.agents/skills/`, which Codex, Gemini CLI, Antigravity and Cursor read, and links them into `.claude/skills/` for Claude Code, with the scripts working from either place. Always install `commerce-dev` together with any platform skill, because it holds the shared workflow and the verification scripts.

### Claude Code plugin
```bash
/plugin marketplace add AhmedMaherPro/ecommerce-dev-skills
/plugin install ecommerce-dev-skills@ahmedmaherpro
```

### Manual copy
Copy the folders in `skills/` into your agent's skills folder, keeping them side by side:

| Agent | Project folder | User-wide folder |
|---|---|---|
| Codex, Gemini CLI, Antigravity, Cursor (shared standard location) | `.agents/skills/` | see each tool's docs |
| Claude Code | `.claude/skills/` | `~/.claude/skills/` |
| Google Antigravity | `.agents/skills/` | `~/.gemini/antigravity/skills/` |

### Agents without skill support
Point the agent at [AGENTS.md](AGENTS.md) (read by Codex, Copilot, Cursor, Jules and others), which tells it to read `skills/commerce-dev/SKILL.md` first.

### The official checkers (recommended)
```bash
bash skills/commerce-dev/scripts/install_tools.sh all      # or: magento | wordpress | drupal | prestashop | opencart
```
This installs the PHP checkers into `~/.cache/commerce-dev-tools` (one folder per tool, because their versions conflict), and never touches your project. Shopify Theme Check comes with the Shopify CLI (`npm install -g @shopify/cli`), and Shopware's validator with [shopware-cli](https://developer.shopware.com/docs/products/tools/cli/installation.html).

## Use

Just work. The skills trigger on their own when the agent sees a Magento module, a WordPress plugin, a `.liquid` file and so on. Things you can ask:

- "Add a Magento admin page that exports orders for a date range."
- "Review this WooCommerce plugin before we install it on the store."
- "Why does my OpenCart 4 event never fire?"
- "Make this PrestaShop module pass the Addons validator."
- "Add a Shopify webhook for orders/paid to our app."

You can also run the tools yourself:
```bash
bash skills/commerce-dev/scripts/detect_platform.sh path/to/project
bash skills/commerce-dev/scripts/verify.sh auto path/to/extension        # or name the platform
python3 skills/commerce-dev/scripts/scan.py --platform magento app/code/Vendor/Module
```
`verify.sh` exits 0 when everything that ran passed, 1 when a check failed, and 2 on a usage error, so it can gate CI. To check only Adobe Marketplace blockers on existing Magento code, set `PHPCS_SEVERITY=10`. To silence one reviewed scan finding, add `commerce-scan: ignore` to that line.

## Layout
```
skills/
  commerce-dev/        shared workflow, security rules, review format, all scripts
    scripts/           detect_platform.sh, verify.sh, scan.py, install_tools.sh
    references/        security.md, review.md
    assets/            phpcs-opencart.xml
  magento/ wordpress/ shopify/ prestashop/ opencart/ shopware/ drupal/ bigcommerce/
tests/                 run.sh + vulnerable, clean and false-positive fixtures
docs/examples/         real output of a full review
```

## Limits, stated plainly
- The scan is a pattern matcher. It finds likely problems fast, and the agent is told to trace each one before calling it confirmed. A clean scan is necessary, not sufficient.
- The platform rules were written against current documentation and checked against real code, but platforms change. Each skill tells the agent to confirm version-specific details against the official docs for the version in use.
- Wix and Squarespace are not covered: they offer little or no custom code surface.

## Contributing
Issues and pull requests are welcome. A new scan rule needs a vulnerable fixture it catches, and a run against at least one real, well-written project to show it does not produce false positives. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License
MIT. These skills capture what gets checked on real stores every day, so your AI assistant ships code that survives reviews, upgrades and real traffic. If they save you a broken deploy, a star helps other developers find them.
