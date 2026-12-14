#!/usr/bin/env bash
# Install the official checkers used by verify.sh into a private cache folder (one folder per tool,
# because their PHP_CodeSniffer version constraints conflict). Nothing is installed globally.
# Usage: install_tools.sh [magento|wordpress|drupal|prestashop|opencart|all]
# Afterwards: export COMMERCE_TOOLS_DIR="${COMMERCE_TOOLS_DIR:-$HOME/.cache/commerce-dev-tools}"
set -euo pipefail

DIR="${COMMERCE_TOOLS_DIR:-$HOME/.cache/commerce-dev-tools}"
command -v composer >/dev/null || { echo "composer is required: https://getcomposer.org/download/"; exit 1; }
mkdir -p "$DIR"

install() {
  local name="$1"; shift
  echo "== $name -> $DIR/$name"
  mkdir -p "$DIR/$name"
  (cd "$DIR/$name" && [ -f composer.json ] || echo '{}' > composer.json)
  (cd "$DIR/$name" && composer config allow-plugins.dealerdirect/phpcodesniffer-composer-installer true \
     && composer require --dev --no-interaction --quiet "$@")
  register "$DIR/$name"
}

register() {
  local root="$1" paths
  [ -x "$root/vendor/bin/phpcs" ] || return 0
  paths="$(find "$root/vendor" -mindepth 2 -maxdepth 6 -name ruleset.xml -not -path '*/squizlabs/*' -not -path '*/Tests/*' \
           -printf '%h\n' | while IFS= read -r d; do dirname "$d"; done | sort -u | paste -sd, -)"
  [ -n "$paths" ] && "$root/vendor/bin/phpcs" --config-set installed_paths "$paths" >/dev/null
  echo "   phpcs standards: $("$root/vendor/bin/phpcs" -i | sed 's/The installed coding standards are //')"
}

want="${1:-all}"
case "$want" in magento|all) install magento magento/magento-coding-standard ;; esac
case "$want" in wordpress|woocommerce|all) install wordpress "wp-coding-standards/wpcs:^3.0" dealerdirect/phpcodesniffer-composer-installer ;; esac
case "$want" in drupal|all) install drupal drupal/coder ;; esac
case "$want" in prestashop|all)
  install prestashop prestashop/php-dev-tools friendsofphp/php-cs-fixer
  (cd "$DIR/prestashop" && vendor/bin/prestashop-coding-standards cs-fixer:init --dest="$DIR/prestashop" >/dev/null)
  echo "   php-cs-fixer with the PrestaShop ruleset: $DIR/prestashop/.php-cs-fixer.dist.php" ;;
esac
case "$want" in opencart|all) install opencart squizlabs/php_codesniffer ;; esac

echo
echo "Installed into $DIR. verify.sh finds them automatically when COMMERCE_TOOLS_DIR points there:"
echo "  export COMMERCE_TOOLS_DIR=\"$DIR\""
echo "Not installable with composer (install separately if you need them):"
echo "  Shopify Theme Check: npm install -g @shopify/cli   (then: shopify theme check)"
echo "  Shopware: shopware-cli, see https://developer.shopware.com/docs/products/tools/cli/installation.html"
