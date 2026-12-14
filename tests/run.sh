#!/usr/bin/env bash
# Self-test for the detector and the scanner. Run from anywhere: bash tests/run.sh
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S="$ROOT/skills/commerce-dev/scripts"
F="$ROOT/tests/fixtures"
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
pass=0; fail=0
ok() { pass=$((pass+1)); echo "  ok   $1"; }
ko() { fail=$((fail+1)); echo "  FAIL $1"; }

echo "detect_platform.sh"
expect_detect() {
  local got; got="$(bash "$S/detect_platform.sh" "$F/$1")"
  [[ " $got " == *" $2 "* ]] && ok "$1 -> $2" || ko "$1 -> expected $2, got '$got'"
}
expect_detect magento-bad magento
expect_detect magento-good magento
expect_detect woo-bad wordpress
expect_detect woo-bad woocommerce
expect_detect ps-bad prestashop
expect_detect ps-good prestashop
expect_detect oc-bad opencart
expect_detect drupal-bad drupal
expect_detect shopify-bad shopify-theme
expect_detect shopify-app-bad shopify-app
expect_detect shopware-bad shopware
expect_detect stencil-bad bigcommerce-stencil
got="$(bash "$S/detect_platform.sh" "$TMP")"; [ "$got" = "unknown" ] && ok "empty dir -> unknown" || ko "empty dir -> got '$got'"

echo "scan.py: findings on bad fixtures"
expect_rules() {
  local platform="$1" dir="$2"; shift 2
  local out; out="$(python3 "$S/scan.py" --platform "$platform" --json "$dir")"
  for rule in "$@"; do
    echo "$out" | grep -q "\"rule\": \"$rule\"" && ok "$platform: $rule" || ko "$platform: $rule not reported"
  done
  python3 "$S/scan.py" --platform "$platform" "$dir" >/dev/null; [ $? -eq 1 ] && ok "$platform: exit 1 on bad code" || ko "$platform: expected exit 1"
}
expect_rules magento "$F/magento-bad" MAGENTO-MISPLACED-LAYOUT MAGENTO-FRONT-ACTION-IN-ADMIN MAGENTO-ADMIN-NO-ACL MAGENTO-OBJECT-MANAGER PHP-SQL-SUPERGLOBAL MAGENTO-BLOCK-ACL MAGENTO-UNCACHEABLE PHP-TLS-OFF PHP-SHELL PHP-UNSERIALIZE MAGENTO-VIRTUALTYPE-PLUGIN MAGENTO-NEW-FRAMEWORK-API
expect_rules woocommerce "$F/woo-bad" WP-REST-NO-PERMISSION WP-SQL-NO-PREPARE WP-NOPRIV-AJAX PHP-ECHO-SUPERGLOBAL WOO-HPOS-POSTMETA WOO-HPOS-POSTTYPE WOO-HPOS-UNDECLARED PHP-TLS-OFF
expect_rules prestashop "$F/ps-bad" PS-SQL-GETVALUE PS-VERSION-GUARD PS-INDEX-PHP
expect_rules opencart "$F/oc-bad" OC-REQUEST-IN-SQL OC-ADMIN-NO-PERMISSION
expect_rules drupal "$F/drupal-bad" DRUPAL-ROUTE-NO-ACCESS DRUPAL-SQL-CONCAT DRUPAL-STATIC-SERVICE
expect_rules shopware "$F/shopware-bad" SHOPWARE-SQL-CONCAT PHP-SQL-REQUEST TWIG-RAW
out="$(python3 "$S/scan.py" --platform bigcommerce-stencil --json "$F/stencil-bad")"
echo "$out" | grep -q '"rule": "STENCIL-TRIPLE-STASH"' && ok "bigcommerce-stencil: STENCIL-TRIPLE-STASH" || ko "bigcommerce-stencil: STENCIL-TRIPLE-STASH not reported"
python3 "$S/scan.py" --platform bigcommerce-stencil "$F/stencil-bad" >/dev/null && ok "bigcommerce-stencil: medium-only findings do not fail the run" || ko "bigcommerce-stencil: medium finding failed the run"

mkdir -p "$TMP/app/routes"; cp "$F/shopify-app-bad/shopify.app.toml" "$TMP/"
cp "$F/shopify-app-bad/app/routes/webhooks.orders.jsx" "$TMP/app/routes/"
printf 'const token = "%s";\n' "shp""at_0123456789abcdef0123456789abcdef" >> "$TMP/app/routes/webhooks.orders.jsx"
expect_rules shopify-app "$TMP" SHOPIFY-WEBHOOK-HMAC SECRET-KEY JS-INNERHTML

out="$(python3 "$S/scan.py" --platform shopify-theme --json "$F/shopify-bad")"
n="$(echo "$out" | grep -c '"rule": "LIQUID-UNESCAPED-INPUT"')"
[ "$n" = "1" ] && ok "shopify-theme: unescaped search.terms flagged once, escaped one ignored" || ko "shopify-theme: expected 1 LIQUID finding, got $n"

echo "scan.py: no blocking findings on good fixtures"
for pair in magento:magento-good woocommerce:woo-good prestashop:ps-good; do
  p="${pair%%:*}"; d="${pair#*:}"
  python3 "$S/scan.py" --platform "$p" "$F/$d" >/dev/null && ok "$p: $d clean" || { ko "$p: $d reported critical/high"; python3 "$S/scan.py" --platform "$p" "$F/$d"; }
done

echo "scan.py: known false positives stay quiet"
FP="$F/false-positives"
quiet() {
  local platform="$1" path="$2" rule="$3" label="$4"
  python3 "$S/scan.py" --platform "$platform" --json "$path" | grep -q "\"rule\": \"$rule\"" && ko "$label" || ok "$label"
}
quiet magento "$F/magento-good" MAGENTO-VIRTUALTYPE-PLUGIN "a virtualType used as a plugin argument is not flagged"
quiet magento "$FP/php" PHP-EVAL "eval( inside strings is not flagged"
quiet magento "$FP/php" PHP-SHELL "system( inside strings is not flagged"
quiet magento "$FP/php" PHP-BACKTICK "backticks inside strings are not flagged"
quiet magento "$FP/php" PHP-SQL-SUPERGLOBAL "\$_GET['delete'] is not treated as SQL"
quiet wordpress "$FP/wp" WP-SQL-NO-PREPARE "{\$wpdb->prefix} table names are safe"
quiet wordpress "$FP/wp" WP-REST-NO-PERMISSION "register_rest_route in a doc comment is ignored"
quiet magento "$FP/magento/Model.php" MAGENTO-RAW-SQL-CONCAT "quoteIdentifier() concatenation is safe"
quiet bigcommerce-stencil "$FP/stencil" STENCIL-TRIPLE-STASH "sanitize/JSONstringify/stylesheet triple-stash is safe"
sev="$(python3 "$S/scan.py" --platform magento --json "$FP/magento" | python3 -c "import json,sys;print(sorted({f['severity'] for f in json.load(sys.stdin)['findings'] if f['rule']=='PHP-SHELL'}))")"
[ "$sev" = "['low']" ] && ok "findings inside Test/ folders are downgraded to low" || ko "test-folder downgrade: got $sev"

echo "skill files: every referenced path exists"
for md in "$ROOT"/skills/*/SKILL.md; do
  dir="$(dirname "$md")"
  while IFS= read -r ref; do
    [ -e "$dir/$ref" ] && ok "$(basename "$dir"): $ref" || ko "$(basename "$dir"): missing $ref"
  done < <(grep -oE '(\.\./commerce-dev/[A-Za-z0-9_./-]+|references/[A-Za-z0-9_.-]+\.md|assets/[A-Za-z0-9_.-]+|scripts/[A-Za-z0-9_.-]+\.(sh|py))' "$md" | sed 's/[.,)]*$//' | sort -u)
  head -n 5 "$md" | grep -q '^name: ' && head -n 5 "$md" | grep -q '^description: ' && ok "$(basename "$dir"): frontmatter" || ko "$(basename "$dir"): frontmatter"
done

echo "verify.sh usage"
bash "$S/verify.sh" >/dev/null 2>&1; [ $? -eq 2 ] && ok "no args -> exit 2" || ko "no args exit code"
bash "$S/verify.sh" nosuch "$F/magento-good" >/dev/null 2>&1; [ $? -eq 2 ] && ok "unknown platform -> exit 2" || ko "unknown platform exit code"

echo; echo "passed: $pass  failed: $fail"
[ $fail -eq 0 ]
