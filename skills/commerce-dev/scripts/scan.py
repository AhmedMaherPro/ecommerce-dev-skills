#!/usr/bin/env python3
"""Pattern scan for dangerous constructs and platform-convention breaks in store code.

Usage: scan.py [--platform NAME] [--json] [--no-fail] PATH [PATH ...]
Exit code 1 when a critical or high finding is reported (unless --no-fail).
"""
import argparse
import json
import os
import re
import sys

SKIP_DIRS = {'vendor', 'node_modules', '.git', 'generated', 'var', 'pub/static', 'dist', 'build', '.next', 'coverage'}
MAX_LINE = 2000
SEVERITY_ORDER = {'critical': 0, 'high': 1, 'medium': 2, 'low': 3}

PHP = ('.php', '.phtml', '.module', '.inc', '.install', '.theme', '.profile')
JS = ('.js', '.mjs', '.cjs', '.jsx', '.ts', '.tsx', '.vue')
ALL_CODE = PHP + JS + ('.liquid', '.html', '.hbs', '.twig', '.tpl', '.xml', '.yml', '.yaml', '.json', '.env')

SUPERGLOBAL = r'\$_(?:GET|POST|REQUEST|COOKIE)'
STR = r'(?:"[^"]*"|\'[^\']*\')'
SQL = r'(?i)(\bselect\b.+\bfrom\b|\binsert\s+into\b|\bupdate\s+\S+\s+set\b|\bdelete\s+from\b|\breplace\s+into\b)'
SAFE_SQL_PART = r'(quoteIdentifier|quoteInto|->quote\(|escapeField|escapeTable|escapeAlias|getTableName|\(int\)|\(float\)|intval\(|absint\(|DB_PREFIX|_DB_PREFIX_)'
CODE_ONLY = {'PHP-EVAL', 'PHP-SHELL', 'PHP-BACKTICK', 'PHP-UNSERIALIZE', 'PHP-CREATE-FUNCTION', 'PHP-DEBUG', 'JS-EVAL',
             'MAGENTO-OBJECT-MANAGER', 'DRUPAL-DB-QUERY', 'JS-DOCUMENT-WRITE'}
STRING_LITERAL = re.compile(r'"(?:\\.|[^"\\])*"|\'(?:\\.|[^\'\\])*\'')

RULES = [
    # id, severity, platforms (None = all), extensions, regex, must_not_match_on_line, message, fix
    ('PHP-EVAL', 'critical', None, PHP, r'(?<![\w>:$])eval\s*\(', None,
     'eval() executes a string as PHP code.', 'Remove it. There is always a structured alternative.'),
    ('PHP-PREG-E', 'critical', None, PHP, r'preg_replace\s*\(\s*([\'"]).*/[a-zA-Z]*e[a-zA-Z]*\1', None,
     'preg_replace with the /e modifier evaluates code.', 'Use preg_replace_callback.'),
    ('PHP-CREATE-FUNCTION', 'high', None, PHP, r'\b(create_function|assert)\s*\(\s*[\'"]', None,
     'String code evaluation (create_function / assert with a string).', 'Use a closure.'),
    ('PHP-SHELL', 'high', None, PHP, r'(?<![\w>:$])(shell_exec|exec|system|passthru|popen|proc_open|pcntl_exec)\s*\(', None,
     'Shell execution from PHP.', 'Avoid it; if unavoidable use Symfony Process with an argument array and never request data.'),
    ('PHP-BACKTICK', 'high', None, PHP, r'=\s*`[^`]*\$', None,
     'Backtick shell execution with a variable.', 'Remove shell execution.'),
    ('PHP-UNSERIALIZE', 'high', None, PHP, r'(?<![\w>:$])unserialize\s*\(', r'allowed_classes',
     'unserialize() on data that may be untrusted allows PHP object injection.',
     "Use JSON, or unserialize($x, ['allowed_classes' => false]) for trusted legacy data."),
    ('PHP-SQL-SUPERGLOBAL', 'critical', None, PHP, SQL + r'.*' + SUPERGLOBAL, None,
     'SQL built with request data.', 'Use bound parameters through the platform query API.'),
    ('PHP-SQL-REQUEST', 'critical', None, PHP,
     SQL + r'.*(\$request->(get|query->get|request->get|getParam|getPost)\s*\(|->getRequest\(\)->(getParam|getPost)\s*\()', SAFE_SQL_PART,
     'SQL built with request data read through the framework request object.', 'Use bound parameters through the platform query API.'),
    ('PHP-ECHO-SUPERGLOBAL', 'high', None, PHP, r'\b(echo|print)\b[^;]*' + SUPERGLOBAL, r'(?i)(esc_|escape|htmlspecialchars|intval|\(int\))',
     'Request data printed without escaping (reflected XSS).', 'Escape for the output context with the platform escaper.'),
    ('PHP-TLS-OFF', 'high', None, PHP, r"(CURLOPT_SSL_VERIFY(PEER|HOST)\s*(=>|,)\s*(false|0)\b)|(['\"](verify|sslverify)['\"]\s*=>\s*false)", None,
     'TLS certificate verification is disabled.', 'Keep verification on; fix the CA bundle instead.'),
    ('PHP-WEAK-PASSWORD-HASH', 'high', None, PHP, r'\b(md5|sha1)\s*\(\s*\$\w*pass', None,
     'Password hashed with md5/sha1.', 'Use password_hash()/password_verify() or the platform encryptor.'),
    ('PHP-DEBUG', 'low', None, PHP, r'(?<![\w>:$])(var_dump|debug_print_backtrace|xdebug_break)\s*\(', None,
     'Debug output left in code.', 'Remove before shipping.'),
    ('SECRET-KEY', 'critical', None, ALL_CODE,
     r'(AKIA[0-9A-Z]{16})|(sk_live_[0-9A-Za-z]{20,})|(shp(at|ss|ca|pa)_[a-fA-F0-9]{32})|(ghp_[A-Za-z0-9]{36})|(xox[abpr]-[0-9A-Za-z-]{10,})|(-----BEGIN (RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----)', None,
     'A secret key or token is committed in code.', 'Revoke it, then load it from encrypted config or the environment.'),
    ('JS-EVAL', 'high', None, JS, r'(?<![\w.$])(eval\s*\(|new\s+Function\s*\()', None,
     'Dynamic code evaluation in JavaScript.', 'Remove it.'),
    ('JS-INNERHTML', 'medium', None, JS, r'\.(innerHTML|outerHTML)\s*\+?=\s*(?![\'"`]\s*;)', r'(DOMPurify|sanitize)',
     'HTML assigned from a variable (DOM XSS if it carries user data).', 'Use textContent, or sanitize with an allowlist.'),
    ('JS-DANGEROUS-HTML', 'medium', None, JS, r'dangerouslySetInnerHTML', r'(DOMPurify|sanitize)',
     'React raw HTML injection.', 'Render as text, or sanitize with an allowlist first.'),
    ('JS-DOCUMENT-WRITE', 'medium', None, JS, r'document\.write(ln)?\s*\(', None,
     'document.write with dynamic content.', 'Build DOM nodes instead.'),

    ('MAGENTO-OBJECT-MANAGER', 'medium', ('magento',), PHP, r'ObjectManager::getInstance\s*\(', None,
     'Direct ObjectManager use bypasses dependency injection.', 'Inject the dependency in the constructor (use a Proxy if it is heavy).'),
    ('MAGENTO-BLOCK-ACL', 'high', ('magento',), ('.xml',), r'<block\b[^>]*\sacl\s*=', None,
     'The "acl" attribute on a layout <block> is not enforced, so the block renders for every admin.',
     'Use aclResource="Vendor_Module::resource" on the block, and enforce ACL in the controller.'),
    ('MAGENTO-NEW-FRAMEWORK-API', 'medium', ('magento',), PHP, r'Magento\\Framework\\ObjectManager\\ResetAfterRequestInterface|use\s+Monolog\\LogRecord\b|\bLogRecord\s+\$record', None,
     'API that only exists in Magento 2.4.7+ (ResetAfterRequestInterface) or Monolog 3 (LogRecord, Magento 2.4.8+): fatal error on older 2.4.x stores.',
     'If the module supports older 2.4.x releases, drop the interface, or write the log processor as an untyped __invoke($record) that works with arrays and LogRecord.'),
    ('MAGENTO-UNCACHEABLE', 'medium', ('magento',), ('.xml',), r'cacheable\s*=\s*"false"', None,
     'cacheable="false" disables full-page cache for every page using this layout handle.',
     'Load private data through customer-data sections or AJAX instead.'),
    ('MAGENTO-FRONT-ACTION-IN-ADMIN', 'critical', ('magento',), ('.php',), r'extends\s+\\?Magento\\Framework\\App\\Action\\Action\b', None,
     'Controller extends the storefront Action base. Under Controller/Adminhtml this skips admin authentication.',
     'Admin controllers must extend \\Magento\\Backend\\App\\Action and define ADMIN_RESOURCE.'),
    ('MAGENTO-RAW-SQL-CONCAT', 'medium', ('magento',), PHP, r'->(query|fetchAll|fetchOne|fetchRow|fetchCol|fetchPairs)\s*\(\s*' + STR + r'\s*\.\s*\$', SAFE_SQL_PART,
     'SQL string concatenated with a variable: safe only if the variable can never carry input.', 'Use $connection->select()->where("col = ?", $value) or bind parameters.'),

    ('WP-SQL-NO-PREPARE', 'medium', ('wordpress', 'woocommerce'), PHP, r'\$wpdb->(query|get_results|get_var|get_row|get_col)\s*\(\s*("[^"]*\$|' + STR + r'\s*\.)', r'->prepare\s*\(',
     'Query built with variables without $wpdb->prepare(): safe only if every variable is a table name or already prepared.', 'Wrap the SQL in $wpdb->prepare() with %d/%s/%i placeholders.'),
    ('WP-REST-PUBLIC', 'medium', ('wordpress', 'woocommerce'), PHP, r"['\"]permission_callback['\"]\s*=>\s*['\"]__return_true['\"]", None,
     'REST route is public.', 'Fine for public read-only data; any write or private data needs a capability check.'),
    ('WP-NOPRIV-AJAX', 'medium', ('wordpress', 'woocommerce'), PHP, r"wp_ajax_nopriv_", None,
     'Unauthenticated AJAX handler.', 'Verify a nonce, validate input, and never expose another user\'s data.'),
    ('WOO-HPOS-POSTMETA', 'medium', ('woocommerce',), PHP, r'(get|update|add|delete)_post_meta\s*\(\s*\$\w*order', None,
     'Order data accessed through post meta breaks with HPOS (custom order tables).',
     'Use the WC_Order API: $order->get_meta(), $order->update_meta_data(), $order->save().'),
    ('WOO-HPOS-POSTTYPE', 'medium', ('woocommerce',), PHP, r"['\"]post_type['\"]\s*=>\s*['\"]shop_order['\"]", None,
     'Querying orders as posts breaks with HPOS.', 'Use wc_get_orders() / WC_Order_Query.'),

    ('PS-SQL-GETVALUE', 'critical', ('prestashop',), PHP, r'Tools::getValue\s*\(', r'(pSQL|bqSQL|\(int\)|\(float\)|intval|Validate::)',
     None, None),
    ('PS-NOFILTER', 'medium', ('prestashop',), ('.tpl',), r'\bnofilter\b', None,
     'Smarty output with escaping turned off (nofilter).', 'Only for HTML you generated and trust; otherwise escape.'),

    ('OC-REQUEST-IN-SQL', 'critical', ('opencart',), PHP, SQL + r'.*\$this->request->(get|post|cookie|server)\[', r'(->escape\(|\(int\)|\(float\))',
     'Request data inside SQL without $this->db->escape() or a cast.', 'Cast numbers with (int); escape strings with $this->db->escape().'),

    ('DRUPAL-DB-QUERY', 'high', ('drupal',), PHP, r'(?<![\w>:$])db_query\s*\(', None,
     'db_query() was removed in Drupal 9.', 'Inject the database service and use placeholders.'),
    ('DRUPAL-SQL-CONCAT', 'medium', ('drupal',), PHP, r'->query\s*\(\s*' + STR + r'\s*\.\s*\$', SAFE_SQL_PART,
     'SQL concatenated with a variable: safe only if the variable can never carry input.', 'Use :placeholders with an arguments array, or the query builder.'),
    ('DRUPAL-STATIC-SERVICE', 'low', ('drupal',), ('.php',), r'\\Drupal::(service|entityTypeManager|database|currentUser|config|request|messenger|logger)\s*\(', None,
     'Static service call inside a class.', 'Inject the service through the constructor / create() method.'),

    ('SHOPWARE-SQL-CONCAT', 'medium', ('shopware',), PHP, r'->(executeQuery|executeStatement|fetchAllAssociative|fetchAssociative|fetchOne|fetchFirstColumn)\s*\(\s*' + STR + r'\s*\.\s*\$', SAFE_SQL_PART,
     'DBAL query concatenated with a variable: safe only if the variable can never carry input.', 'Bind parameters, or use the DAL with a Criteria.'),
    ('TWIG-RAW', 'medium', ('shopware', 'drupal', 'opencart'), ('.twig',), r'\|\s*raw\b', None,
     'Twig output with escaping turned off (|raw).', 'Only for markup you built and trust; otherwise remove |raw.'),

    ('LIQUID-UNESCAPED-INPUT', 'medium', ('shopify-theme',), ('.liquid',), r'{{-?\s*search\.terms\b(?![^}]*\|\s*(escape|json|url_encode|escape_once))', None,
     'search.terms is raw visitor input and Liquid does not auto-escape it (Shopify\'s reference theme always escapes it).', 'Add | escape.'),
    ('STENCIL-TRIPLE-STASH', 'medium', ('bigcommerce-stencil',), ('.html', '.hbs'), r'{{{\s*[^}]*\b(query|search_query|search_terms|url|request|params|referer|forms\.\w+\.values?)\b', r'\b(sanitize|JSONstringify|json|encodeHtmlEntities|strip)\b',
     'Handlebars triple-stash renders unescaped HTML from a request-derived value.', 'Use {{ }} for anything that comes from the URL, a search or a form.'),
]

PS_SQL_RULE_MSG = ('Tools::getValue() used in SQL without pSQL()/(int).', 'Cast numbers with (int); wrap strings with pSQL().')


def walk(paths, with_root=False):
    for p in paths:
        if os.path.isfile(p):
            yield (p, os.path.dirname(p) or '.') if with_root else p
            continue
        for root, dirs, files in os.walk(p):
            rel = os.path.relpath(root, p)
            dirs[:] = [d for d in dirs if d not in SKIP_DIRS and os.path.join(rel, d).replace('\\', '/') not in SKIP_DIRS]
            for f in files:
                yield (os.path.join(root, f), p) if with_root else os.path.join(root, f)


def rule_applies(rule, platform, path):
    _, _, platforms, exts, *_ = rule
    if platforms is not None and (platform is None or platform not in platforms):
        return False
    if path.endswith(('.min.js', '.min.css', '.map')):
        return False
    return path.endswith(exts)


def wp_sql_has_unsafe_var(line):
    names = re.findall(r'\{?\$(\w+)((?:->|::)\w+)?', line.split('$wpdb->', 2)[-1] if line.count('$wpdb->') else line)
    return any(not (name == 'wpdb' or name == 'this' and member) for name, member in names)


def scan_file(path, platform, rules, findings, base='.'):
    try:
        with open(path, encoding='utf-8', errors='replace') as fh:
            lines = fh.readlines()
    except OSError:
        return
    rel = os.path.relpath(path, base).replace('\\', '/')
    in_test = bool(re.search(r'(^|/)(Test|Tests|tests|test|spec|__tests__)/', rel))
    for rule in rules:
        if not rule_applies(rule, platform, path):
            continue
        rid, sev, _, _, rx, neg, msg, fix = rule
        if rid == 'PS-SQL-GETVALUE':
            msg, fix = PS_SQL_RULE_MSG
        pattern = re.compile(rx)
        negative = re.compile(neg) if neg else None
        for no, line in enumerate(lines, 1):
            if len(line) > MAX_LINE:
                continue
            target = STRING_LITERAL.sub('""', line) if rid in CODE_ONLY else line
            if not pattern.search(target):
                continue
            if rid == 'WP-SQL-NO-PREPARE' and not wp_sql_has_unsafe_var(line):
                continue
            if 'commerce-scan: ignore' in line:
                continue
            if negative and negative.search(line):
                continue
            if rid == 'PS-SQL-GETVALUE' and not re.search(SQL + r'|\bwhere\b|Db::getInstance', line):
                continue
            stripped = line.lstrip()
            if stripped.startswith(('//', '#', '*', '/*')):
                continue
            severity = 'low' if in_test else sev
            findings.append({'rule': rid, 'severity': severity, 'file': path, 'line': no,
                             'message': msg, 'fix': fix, 'code': line.strip()[:200]})


def structural(platform, roots, findings):
    def add(rid, sev, path, msg, fix, line=1, code=''):
        findings.append({'rule': rid, 'severity': sev, 'file': path, 'line': line, 'message': msg, 'fix': fix, 'code': code[:200]})

    for root in roots:
        if not os.path.isdir(root):
            continue
        if platform == 'magento':
            for path in walk([root]):
                norm = path.replace('\\', '/')
                if re.search(r'/layout/[^/]+\.xml$', norm) and not re.search(r'/view/(frontend|adminhtml|base)/(page_)?layout/', norm):
                    add('MAGENTO-MISPLACED-LAYOUT', 'high', path,
                        'Layout XML outside view/<area>/layout/: Magento never reads it, so the page renders blank.',
                        'Move it to view/adminhtml/layout/ (admin) or view/frontend/layout/ (storefront).')
                if norm.endswith('.phtml') and not re.search(r'/view/(frontend|adminhtml|base)/templates/', norm):
                    add('MAGENTO-MISPLACED-TEMPLATE', 'high', path,
                        'PHTML template outside view/<area>/templates/: Magento cannot resolve it.',
                        'Move it to view/<area>/templates/ and reference it as Vendor_Module::path/file.phtml.')
                if '/Controller/Adminhtml/' in norm and norm.endswith('.php'):
                    src = open(path, encoding='utf-8', errors='replace').read()
                    if re.search(r'\bclass\s+\w+', src) and not re.search(r'\babstract\s+class\b', src) and 'ADMIN_RESOURCE' not in src and '_isAllowed' not in src:
                        add('MAGENTO-ADMIN-NO-ACL', 'high', path,
                            'Admin controller without ADMIN_RESOURCE: any logged-in admin role can run it.',
                            "Add public const ADMIN_RESOURCE = 'Vendor_Module::resource'; and declare it in etc/acl.xml.")
            virtual, plugins = set(), []
            for path in walk([root]):
                if not path.replace('\\', '/').endswith('/di.xml'):
                    continue
                src = open(path, encoding='utf-8', errors='replace').read()
                virtual.update(re.findall(r'<virtualType\b[^>]*\bname="\\?([^"]+)"', src))
                for m in re.finditer(r'<plugin\b[^>]*\btype="\\?([^"]+)"', src):
                    plugins.append((path, src.count('\n', 0, m.start()) + 1, m.group(1), m.group(0)))
            for path, line, cls, code in plugins:
                if cls in virtual:
                    add('MAGENTO-VIRTUALTYPE-PLUGIN', 'high', path,
                        'Plugin type is a virtualType. setup:di:compile fails on Magento 2.4.4 to 2.4.7 with "get_class_methods(): Argument #1 must be an object or a valid class name".',
                        'Create a real class that extends the base plugin class, and pass the arguments with <type name="..."><arguments>.', line, code)
        elif platform == 'prestashop':
            for dirpath, dirs, files in os.walk(root):
                dirs[:] = [d for d in dirs if d not in SKIP_DIRS]
                if 'index.php' not in files and any(f.endswith(('.php', '.tpl', '.js', '.css')) for f in files):
                    add('PS-INDEX-PHP', 'low', dirpath, 'Folder without index.php (the PrestaShop validator expects one in every folder).',
                        'Add the standard index.php that redirects/exits.')
                for f in files:
                    if f.endswith('.php') and f != 'index.php':
                        p = os.path.join(dirpath, f)
                        head = open(p, encoding='utf-8', errors='replace').read(3000)
                        if '_PS_VERSION_' not in head and not re.search(r'^\s*(namespace|declare)\b', head, re.M):
                            add('PS-VERSION-GUARD', 'medium', p, "PHP file without the if (!defined('_PS_VERSION_')) { exit; } guard.",
                                'Add the guard right after the opening tag/licence header.')
        elif platform in ('wordpress', 'woocommerce'):
            for path in walk([root]):
                if not path.endswith('.php'):
                    continue
                src = open(path, encoding='utf-8', errors='replace').read()
                if re.search(r'register_rest_route\s*\(', src):
                    for m in re.finditer(r'register_rest_route\s*\(', src):
                        line_start = src.rfind('\n', 0, m.start()) + 1
                        line_text = src[line_start:src.find('\n', m.start())].strip()
                        if line_text.startswith(('*', '//', '#', '/*')):
                            continue
                        block = src[m.end():m.end() + 1500]
                        if 'callback' in block and 'permission_callback' not in block:
                            add('WP-REST-NO-PERMISSION', 'high', path, 'register_rest_route() without permission_callback.',
                                'Add a permission_callback that checks current_user_can() (or __return_true for public read-only data).',
                                src[:m.start()].count('\n') + 1, line_text)
                if platform == 'woocommerce' and re.search(r'^\s*\*?\s*Plugin Name:', src, re.M):
                    if 'WC requires at least' in src or 'woocommerce' in src.lower():
                        if 'custom_order_tables' not in src and not any(
                                'custom_order_tables' in open(p, encoding='utf-8', errors='replace').read()
                                for p in walk([os.path.dirname(path)]) if p.endswith('.php')):
                            add('WOO-HPOS-UNDECLARED', 'medium', path,
                                'WooCommerce plugin does not declare HPOS (custom_order_tables) compatibility.',
                                "After auditing order access, declare it on before_woocommerce_init with FeaturesUtil::declare_compatibility('custom_order_tables', __FILE__, true).")
        elif platform == 'opencart':
            for path in walk([root]):
                norm = path.replace('\\', '/')
                if re.search(r'(/admin/controller/extension/|/extension/[^/]+/admin/controller/)', norm) and norm.endswith('.php'):
                    src = open(path, encoding='utf-8', errors='replace').read()
                    if re.search(r'function\s+(save|edit|delete|install|uninstall)\s*\(', src) and 'hasPermission' not in src:
                        add('OC-ADMIN-NO-PERMISSION', 'high', path,
                            "Admin controller changes data without $this->user->hasPermission('modify', ...).",
                            "Check hasPermission('modify', 'extension/...') before saving and return an error otherwise.")
        elif platform == 'drupal':
            for path in walk([root]):
                if path.endswith('.routing.yml'):
                    text = open(path, encoding='utf-8', errors='replace').read()
                    for m in re.finditer(r'^([\w.]+):\s*$', text, re.M):
                        nxt = re.search(r'^[\w.]+:\s*$', text[m.end():], re.M)
                        body = text[m.end(): m.end() + (nxt.start() if nxt else len(text))]
                        if 'requirements' not in body:
                            add('DRUPAL-ROUTE-NO-ACCESS', 'high', path, f'Route {m.group(1)} has no requirements (access check).',
                                'Add requirements: _permission, _entity_access or a custom _custom_access.',
                                text[:m.start()].count('\n') + 1)
                        elif re.search(r"_access:\s*'?TRUE'?", body):
                            add('DRUPAL-ROUTE-OPEN', 'medium', path, f'Route {m.group(1)} is open to everyone (_access: TRUE).',
                                'Fine for public pages; anything that changes data needs a permission.', text[:m.start()].count('\n') + 1)
        elif platform == 'shopify-app':
            sources = [p for p in walk([root]) if p.endswith(JS + ('.rb', '.php', '.py'))]
            webhook_files = [p for p in sources if re.search(r'webhooks?', os.path.basename(p), re.I)]
            if webhook_files:
                joined = ''.join(open(p, encoding='utf-8', errors='replace').read() for p in webhook_files)
                if not re.search(r'(?i)(hmac|authenticate\.webhook|verifyWebhook|webhooks\.validate|shopify\.webhooks)', joined):
                    add('SHOPIFY-WEBHOOK-HMAC', 'high', webhook_files[0], 'Webhook handler without visible HMAC verification.',
                        'Verify X-Shopify-Hmac-Sha256 against the raw body (authenticate.webhook in the Shopify app template) before acting.')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--platform')
    ap.add_argument('--json', action='store_true')
    ap.add_argument('--no-fail', action='store_true')
    ap.add_argument('--max-per-rule', type=int, default=10)
    ap.add_argument('paths', nargs='+')
    args = ap.parse_args()
    platform = args.platform
    if platform == 'woocommerce':
        rules = [r for r in RULES if r[2] is None or 'wordpress' in r[2] or 'woocommerce' in r[2]]
    else:
        rules = RULES
    findings = []
    for path, base in walk(args.paths, with_root=True):
        scan_file(path, platform, rules, findings, base)
    structural(platform, args.paths, findings)
    findings.sort(key=lambda f: (SEVERITY_ORDER[f['severity']], f['file'], f['line']))
    counts = {s: sum(1 for f in findings if f['severity'] == s) for s in SEVERITY_ORDER}
    if args.json:
        print(json.dumps({'findings': findings, 'counts': counts}, indent=2))
    else:
        shown = {}
        for f in findings:
            shown[f['rule']] = shown.get(f['rule'], 0) + 1
            if shown[f['rule']] > args.max_per_rule:
                continue
            print(f"{f['severity'].upper():8} {f['rule']:30} {f['file']}:{f['line']}")
            print(f"         {f['message']} Fix: {f['fix']}")
            if f['code']:
                print(f"         > {f['code']}")
        for rule, n in shown.items():
            if n > args.max_per_rule:
                print(f"         ... {n - args.max_per_rule} more {rule} findings (use --json or --max-per-rule to see all)")
        print(f"\nscan: {counts['critical']} critical, {counts['high']} high, {counts['medium']} medium, {counts['low']} low")
    if not args.no_fail and (counts['critical'] or counts['high']):
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
