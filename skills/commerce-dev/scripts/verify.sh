#!/usr/bin/env bash
# Run the platform's own checkers plus the security scan on an extension or files.
# Usage: verify.sh <platform|auto> <path> [more paths...]
# Exit code: 0 = everything that ran passed, 1 = a check failed, 2 = usage error.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLATFORM="${1:-}"; shift || true
[ -n "$PLATFORM" ] && [ $# -gt 0 ] || { echo "usage: verify.sh <platform|auto> <path> [paths...]"; exit 2; }
PATHS=("$@")
for p in "${PATHS[@]}"; do [ -e "$p" ] || { echo "no such path: $p"; exit 2; }; done

if [ "$PLATFORM" = "auto" ]; then
  first="${PATHS[0]}"; [ -d "$first" ] || first="$(dirname "$first")"
  PLATFORM="$(bash "$HERE/detect_platform.sh" "$first" | awk '{print $NF}')"
  echo "detected platform: $PLATFORM"
fi

FAILED=0
SKIPPED=()
ran() { echo; echo "== $1"; }
skip() { SKIPPED+=("$1: $2"); echo; echo "== $1: SKIPPED ($2)"; }

find_tool() {
  local name="$1" dir
  dir="$(cd "$(dirname "${PATHS[0]}")" && pwd)"
  [ -d "${PATHS[0]}" ] && dir="$(cd "${PATHS[0]}" && pwd)"
  while [ "$dir" != "/" ]; do
    [ -x "$dir/vendor/bin/$name" ] && { echo "$dir/vendor/bin/$name"; return 0; }
    [ -x "$dir/node_modules/.bin/$name" ] && { echo "$dir/node_modules/.bin/$name"; return 0; }
    dir="$(dirname "$dir")"
  done
  local tools="${COMMERCE_TOOLS_DIR:-$HOME/.cache/commerce-dev-tools}" t
  [ -x "$tools/bin/$name" ] && { echo "$tools/bin/$name"; return 0; }
  for t in "$tools"/*/vendor/bin/"$name"; do [ -x "$t" ] && { echo "$t"; return 0; }; done
  command -v "$name" 2>/dev/null
}

phpcs_for() {
  local standard="${1%%,*}" c tools="${COMMERCE_TOOLS_DIR:-$HOME/.cache/commerce-dev-tools}" dir
  dir="$(cd "${PATHS[0]}" 2>/dev/null && pwd || cd "$(dirname "${PATHS[0]}")" && pwd)"
  local candidates=()
  while [ "$dir" != "/" ]; do [ -x "$dir/vendor/bin/phpcs" ] && candidates+=("$dir/vendor/bin/phpcs"); dir="$(dirname "$dir")"; done
  for c in "$tools"/*/vendor/bin/phpcs; do [ -x "$c" ] && candidates+=("$c"); done
  c="$(command -v phpcs 2>/dev/null)" && candidates+=("$c")
  for c in "${candidates[@]}"; do
    local needs="$standard"
    [ -f "$1" ] && needs="$(grep -oE 'rule ref="[A-Za-z0-9]+"' "$1" | head -n1 | sed -E 's/rule ref="(.*)"/\1/')"
    if [ -z "$needs" ] || "$c" -i 2>/dev/null | grep -qw "$needs"; then echo "$c"; return 0; fi
  done
  return 1
}

php_files() {
  find "${PATHS[@]}" \( -name vendor -o -name node_modules -o -name .git -o -name generated \) -prune -o -type f \
    \( -name '*.php' -o -name '*.phtml' -o -name '*.module' -o -name '*.inc' -o -name '*.install' -o -name '*.theme' \) -print 2>/dev/null
}

lint_php() {
  local files; files="$(php_files)"
  [ -z "$files" ] && return 0
  if ! command -v php >/dev/null; then skip "PHP syntax" "php not installed"; return 0; fi
  ran "PHP syntax ($(echo "$files" | wc -l) files)"
  local bad=0
  while IFS= read -r f; do
    out="$(php -l "$f" 2>&1)" || { echo "$out"; bad=1; }
  done <<< "$files"
  [ $bad -eq 0 ] && echo "ok" || FAILED=1
}

phpcs_standard() {
  local standard="$1" extensions="$2" install="$3" severity="${4:-${PHPCS_SEVERITY:-}}"
  local phpcs; phpcs="$(phpcs_for "$standard")" || phpcs=""
  if [ -z "$phpcs" ]; then skip "phpcs $standard" "no phpcs with the $standard standard found. Install: bash $HERE/install_tools.sh, or $install"; return; fi
  ran "phpcs --standard=$(basename "$standard") ${severity:+--severity=$severity}"
  "$phpcs" -q --standard="$standard" --extensions="$extensions" ${severity:+--severity=$severity} \
    --ignore='*/vendor/*,*/node_modules/*' --report=summary "${PATHS[@]}" 2>/dev/null
  local rc=$?
  if [ $rc -eq 0 ]; then echo "ok"; else
    "$phpcs" -q --standard="$standard" --extensions="$extensions" ${severity:+--severity=$severity} \
      --ignore='*/vendor/*,*/node_modules/*' --report=full "${PATHS[@]}" 2>/dev/null | head -n 200
    FAILED=1
  fi
}

scan() {
  ran "security and conventions scan"
  python3 "$HERE/scan.py" --platform "$PLATFORM" "${PATHS[@]}" || FAILED=1
}

case "$PLATFORM" in
  magento)
    lint_php
    phpcs_standard Magento2 php,phtml "composer require --dev magento/magento-coding-standard"
    xml_files="$(find "${PATHS[@]}" -name '*.xml' -not -path '*/vendor/*' 2>/dev/null)"
    if [ -n "$xml_files" ] && command -v xmllint >/dev/null; then
      ran "XML well-formedness"
      if echo "$xml_files" | xargs -d '\n' xmllint --noout 2>&1; then echo ok; else FAILED=1; fi
    fi
    scan ;;
  wordpress|woocommerce)
    lint_php
    wpstd=WordPress; [ "$PLATFORM" = "woocommerce" ] && wpstd="$HERE/../assets/phpcs-woocommerce.xml"
    phpcs_standard "$wpstd" php "composer require --dev wp-coding-standards/wpcs:'^3.0' dealerdirect/phpcodesniffer-composer-installer"
    if command -v wp >/dev/null; then
      echo; echo "note: for a full WordPress.org-style review also run: wp plugin check <plugin-slug> (Plugin Check plugin)"
    fi
    scan ;;
  prestashop)
    lint_php
    fixer="$(find_tool php-cs-fixer)"
    cfg=""; d="$(cd "${PATHS[0]}" 2>/dev/null && pwd || dirname "${PATHS[0]}")"
    while [ "$d" != "/" ]; do [ -f "$d/.php-cs-fixer.dist.php" ] && { cfg="$d/.php-cs-fixer.dist.php"; break; }; d="$(dirname "$d")"; done
    tools="${COMMERCE_TOOLS_DIR:-$HOME/.cache/commerce-dev-tools}"
    if [ -z "$cfg" ] && [ -f "$tools/prestashop/.php-cs-fixer.dist.php" ]; then
      cfg="$tools/prestashop/.php-cs-fixer.dist.php"; fixer="$tools/prestashop/vendor/bin/php-cs-fixer"
    fi
    if [ -n "$fixer" ] && [ -n "$cfg" ]; then
      ran "php-cs-fixer (PrestaShop ruleset, dry run)"
      out="$("$fixer" fix --dry-run --diff --config="$cfg" "${PATHS[@]}" 2>&1)"; rc=$?
      echo "$out" | tail -n 80
      [ $rc -eq 0 ] || FAILED=1
    else
      skip "php-cs-fixer (PrestaShop ruleset)" "Install: composer require --dev prestashop/php-dev-tools && vendor/bin/prestashop-coding-standards cs-fixer:init"
    fi
    scan ;;
  opencart)
    lint_php
    phpcs_standard "$HERE/../assets/phpcs-opencart.xml" php "composer require --dev squizlabs/php_codesniffer"
    scan ;;
  shopware)
    lint_php
    cli="$(find_tool shopware-cli)"
    if [ -n "$cli" ]; then
      ran "shopware-cli extension validate"
      out="$("$cli" extension validate "${PATHS[0]}" 2>&1)"; rc=$?
      echo "$out" | tail -n 60
      if [ $rc -ne 0 ] && echo "$out" | grep -q 'cannot parse phpstan output'; then
        skip "phpstan (inside shopware-cli)" "PHPStan could not run with this extension's phpstan config; the other validators were re-run without it"
        "$cli" extension validate "${PATHS[0]}" --exclude phpstan 2>&1 | tail -n 30 || FAILED=1
        "$cli" extension validate "${PATHS[0]}" --exclude phpstan >/dev/null 2>&1 || FAILED=1
      elif [ $rc -ne 0 ]; then FAILED=1; fi
    else
      skip "shopware-cli extension validate" "Install shopware-cli: https://developer.shopware.com/docs/products/tools/cli/installation.html"
    fi
    scan ;;
  drupal)
    lint_php
    phpcs_standard Drupal,DrupalPractice php,module,inc,install,test,profile,theme,info,yml "composer require --dev drupal/coder"
    scan ;;
  shopify-theme)
    shopify="$(find_tool shopify)"
    if [ -n "$shopify" ]; then
      ran "shopify theme check"
      "$shopify" theme check --path "${PATHS[0]}" --fail-level error || FAILED=1
    else
      skip "shopify theme check" "Install Shopify CLI: npm install -g @shopify/cli"
    fi
    scan ;;
  shopify-app)
    if [ -f "${PATHS[0]}/package.json" ] && grep -q '"lint"' "${PATHS[0]}/package.json" && [ -d "${PATHS[0]}/node_modules" ]; then
      ran "npm run lint"; (cd "${PATHS[0]}" && npm run -s lint) || FAILED=1
    else
      skip "app lint" "run npm install in the app, then npm run lint"
    fi
    scan ;;
  bigcommerce-stencil)
    skip "stencil" "Stencil has no separate lint step; run 'stencil start' and 'stencil bundle' to catch template errors"
    scan ;;
  bigcommerce-catalyst)
    if [ -d "${PATHS[0]}/node_modules" ]; then
      ran "pnpm lint / tsc"; (cd "${PATHS[0]}" && (pnpm -s lint 2>/dev/null || npm run -s lint) && npx -y tsc --noEmit) || FAILED=1
    else
      skip "lint/typecheck" "run pnpm install first"
    fi
    scan ;;
  *)
    echo "unknown platform '$PLATFORM'. Use one of: magento wordpress woocommerce shopify-theme shopify-app prestashop opencart shopware drupal bigcommerce-stencil bigcommerce-catalyst auto"
    exit 2 ;;
esac

echo
if [ ${#SKIPPED[@]} -gt 0 ]; then
  echo "NOT VERIFIED (checks that did not run):"
  for s in "${SKIPPED[@]}"; do echo "  - $s"; done
fi
if [ $FAILED -eq 0 ]; then echo "RESULT: all checks that ran passed"; exit 0; fi
echo "RESULT: FAILED"; exit 1
