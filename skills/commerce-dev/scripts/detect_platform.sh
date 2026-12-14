#!/usr/bin/env bash
# Print the platform(s) a project or extension belongs to.
# Usage: detect_platform.sh [path]   (default: current directory)
set -uo pipefail

ROOT="${1:-.}"
[ -d "$ROOT" ] || { echo "unknown"; exit 0; }

found=()
add() { for x in "${found[@]:-}"; do [ "$x" = "$1" ] && return; done; found+=("$1"); }

files() {
  find "$ROOT" -maxdepth 6 \( -name vendor -o -name node_modules -o -name .git -o -name generated -o -name var \) -prune -o -type f "$@" -print 2>/dev/null
}
has_path() { [ -n "$(files -path "*$1" | head -n 1)" ]; }
grep_files() {
  local pattern="$1"; shift
  files "$@" | head -n 400 | xargs -r -d '\n' grep -lE -m1 -- "$pattern" 2>/dev/null | head -n 1
}

if [ -f "$ROOT/app/etc/env.php" ] || [ -f "$ROOT/bin/magento" ] \
   || [ -n "$(grep_files 'ComponentRegistrar::register' -name registration.php)" ] \
   || [ -n "$(grep_files 'urn:magento:framework:Module/etc/module.xsd' -name module.xml)" ]; then
  add magento
fi

if [ -f "$ROOT/wp-config.php" ] || [ -f "$ROOT/wp-includes/version.php" ] \
   || [ -n "$(grep_files '^[[:space:]]*\*?[[:space:]]*Plugin Name:' -name '*.php')" ] \
   || [ -n "$(grep_files '^[[:space:]]*Theme Name:' -name style.css)" ]; then
  add wordpress
  if [ -d "$ROOT/wp-content/plugins/woocommerce" ] \
     || [ -n "$(grep_files '(WC requires at least|WC tested up to|Requires Plugins:.*woocommerce)' -name '*.php')" ]; then
    add woocommerce
  fi
fi

if [ -n "$(files -name 'shopify.app*.toml' | head -n 1)" ] || [ -n "$(files -name shopify.extension.toml | head -n 1)" ]; then
  add shopify-app
fi
if has_path 'layout/theme.liquid' || { has_path 'config/settings_schema.json' && has_path 'sections/'; } \
   || [ -n "$(files -name '*.liquid' -path '*/sections/*' | head -n 1)" ]; then
  add shopify-theme
fi

if [ -f "$ROOT/config/defines.inc.php" ] \
   || { [ -n "$(grep_files 'extends[[:space:]]+(Module|PaymentModule|CarrierModule|ModuleGrid|ModuleGraph)\b' -name '*.php')" ] \
        && [ -n "$(grep_files '(_PS_VERSION_|Tools::getValue|Configuration::(get|updateValue)|Db::getInstance)' -name '*.php')" ]; }; then
  add prestashop
fi

if [ -f "$ROOT/system/startup.php" ] && [ -d "$ROOT/admin/controller" ] \
   || [ -n "$(grep_files 'namespace[[:space:]]+Opencart\\' -name '*.php')" ] \
   || [ -n "$(grep_files '\$this->load->(model|language|controller)\(' -name '*.php')" ]; then
  add opencart
fi

if [ -n "$(grep_files '"shopware-platform-plugin"' -name composer.json)" ] \
   || [ -n "$(grep_files 'shopware/(platform|app-system)' -name manifest.xml)" ] \
   || [ -d "$ROOT/vendor/shopware/core" ]; then
  add shopware
fi

if [ -f "$ROOT/core/lib/Drupal.php" ] || [ -f "$ROOT/web/core/lib/Drupal.php" ] \
   || [ -n "$(grep_files '^core_version_requirement:' -name '*.info.yml')" ]; then
  add drupal
fi

if [ -n "$(grep_files '@bigcommerce/catalyst' -name package.json)" ]; then
  add bigcommerce-catalyst
fi
if { has_path 'templates/layout/base.html' || has_path 'templates/pages/home.html'; } && { [ -f "$ROOT/schema.json" ] || [ -f "$ROOT/config.json" ]; }; then
  add bigcommerce-stencil
fi

if [ ${#found[@]} -eq 0 ]; then
  echo "unknown"
else
  echo "${found[@]}"
fi
