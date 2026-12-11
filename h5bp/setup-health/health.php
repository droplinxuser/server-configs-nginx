<?php
// setup-health (1.7.22): an uptime-monitor endpoint for PHP sites.
//
// Served only as /setup-health.php by h5bp/setup-health/location.conf, which
// the XenForo, WordPress, Chevereto and Flarum includes (h5bp/php_xf.conf,
// php_wp.conf, php_chev_cache.conf, php_flarum.conf) add to their server.
// nginx passes DOCUMENT_ROOT and SETUP_HEALTH_APP (xf, wp, chev or flarum);
// nothing a client sends is read.
//
// 200 "setup-health: OK" when PHP-FPM ran this script, the site's own
// database answered `SELECT 1` with the site's own credentials (read from
// its configuration file, kept in memory only), and Valkey, where
// setup.sh installed it, answered PING on its socket.  503
// "setup-health: FAIL" names the check that failed, never a host, user or
// error text.  A check that cannot run (no readable configuration, no MySQL
// extension, credentials that are not plain strings, no Valkey on the host)
// reports "skip" and does not fail the page.
//
// Never cached: Cache-Control no-store here, `fastcgi_cache off` in the
// location, and $xf_nocache_uri (http.d/fastcgi_cache.conf) keeps the
// XenForo proxy cache (h5bp/xf_proxy_pass.conf) out of the way.

declare(strict_types=1);

ob_start();
header('Content-Type: text/plain; charset=utf-8');
header('Cache-Control: no-store, max-age=0');
header('X-Robots-Tag: noindex, nofollow');

const SETUP_HEALTH_TIMEOUT      = 3;
const SETUP_HEALTH_VALKEY       = '/run/valkey/valkey.sock';
const SETUP_HEALTH_VALKEY_UNIT  = '/etc/systemd/system/valkey-server.service';

$t0   = hrtime(true);
$app  = (string) ($_SERVER['SETUP_HEALTH_APP'] ?? '');
$root = rtrim((string) ($_SERVER['DOCUMENT_ROOT'] ?? ''), '/');

// The database settings of the site: [host, port, socket, user, pass, name]
// or null when none were found.  Each configuration file is read the way the
// application reads it, inside a function so its variables stay local.
function setup_health_db(string $app, string $root): ?array
{
    if ($root === '' || $root[0] !== '/') {
        return null;
    }
    $parent = dirname($root);
    try {
        switch ($app) {
            case 'xf':
                $file = $root . '/src/config.php';
                if (!is_file($file)) {
                    return null;
                }
                $db = (static function (string $file): array {
                    $config = [];
                    include $file;
                    return is_array($config['db'] ?? null) ? $config['db'] : [];
                })($file);
                return setup_health_norm(
                    $db['host'] ?? 'localhost', $db['port'] ?? null, $db['socket'] ?? null,
                    $db['username'] ?? '', $db['password'] ?? '', $db['dbname'] ?? ''
                );

            case 'wp':
                // wp-config.php ends by loading WordPress, so it is parsed,
                // not included.  WordPress itself looks in the root and one
                // level up; a stub in the root without the DB_* constants
                // (one that requires a file elsewhere) falls through to it.
                foreach ([$root . '/wp-config.php', $parent . '/wp-config.php'] as $file) {
                    if (!is_file($file)) {
                        continue;
                    }
                    $v = setup_health_wp_defines((string) file_get_contents($file));
                    if ($v === null) {
                        return null;          // a DB_* constant that is not a plain string
                    }
                    if (!isset($v['DB_NAME'], $v['DB_USER'])) {
                        continue;
                    }
                    [$host, $port, $socket] = setup_health_wp_host($v['DB_HOST'] ?? 'localhost');
                    return setup_health_norm($host, $port, $socket, $v['DB_USER'], $v['DB_PASSWORD'] ?? '', $v['DB_NAME']);
                }
                return null;

            case 'chev':
                // Chevereto 4: app/env.php returns the CHEVERETO_DB_* array.
                // Chevereto 3: app/settings.php fills $settings['db_*'].
                foreach ([$root, $parent] as $dir) {
                    $file = $dir . '/app/env.php';
                    if (is_file($file)) {
                        $env = (static function (string $file) {
                            return include $file;
                        })($file);
                        if (is_array($env) && isset($env['CHEVERETO_DB_NAME'])) {
                            return setup_health_norm(
                                $env['CHEVERETO_DB_HOST'] ?? 'localhost', $env['CHEVERETO_DB_PORT'] ?? null, null,
                                $env['CHEVERETO_DB_USER'] ?? '', $env['CHEVERETO_DB_PASS'] ?? '', $env['CHEVERETO_DB_NAME']
                            );
                        }
                    }
                    $file = $dir . '/app/settings.php';
                    if (is_file($file)) {
                        $s = (static function (string $file): array {
                            $settings = [];
                            include $file;
                            return is_array($settings) ? $settings : [];
                        })($file);
                        if (isset($s['db_name'])) {
                            return setup_health_norm(
                                $s['db_host'] ?? 'localhost', $s['db_port'] ?? null, null,
                                $s['db_user'] ?? '', $s['db_pass'] ?? '', $s['db_name']
                            );
                        }
                    }
                }
                return null;

            case 'flarum':
                // config.php returns an array; it sits next to public/.
                foreach ([$parent . '/config.php', $root . '/config.php'] as $file) {
                    if (!is_file($file)) {
                        continue;
                    }
                    $cfg = (static function (string $file) {
                        return include $file;
                    })($file);
                    $db = is_array($cfg) && is_array($cfg['database'] ?? null) ? $cfg['database'] : null;
                    if ($db === null) {
                        return null;
                    }
                    return setup_health_norm(
                        $db['host'] ?? 'localhost', $db['port'] ?? null, $db['unix_socket'] ?? null,
                        $db['username'] ?? '', $db['password'] ?? '', $db['database'] ?? ''
                    );
                }
                return null;
        }
    } catch (\Throwable $e) {
        return null;
    }
    return null;
}

// The DB_* constants a wp-config.php defines with plain string literals, read
// with PHP's own tokenizer: comments never count, and the first define of a
// name wins, as at run time.  null when a DB_* constant is defined from an
// expression (getenv(), a concatenation): its value is unknown here.
function setup_health_wp_defines(string $src): ?array
{
    $t = [];
    foreach (token_get_all($src) as $tok) {
        if (is_array($tok) && in_array($tok[0], [T_WHITESPACE, T_COMMENT, T_DOC_COMMENT, T_OPEN_TAG, T_CLOSE_TAG], true)) {
            continue;
        }
        $t[] = $tok;
    }
    $want = ['DB_NAME' => 1, 'DB_USER' => 1, 'DB_PASSWORD' => 1, 'DB_HOST' => 1];
    $v = [];
    $n = count($t);
    for ($i = 0; $i + 3 < $n; $i++) {
        $prev = $t[$i - 1] ?? null;
        if (!is_array($t[$i]) || !setup_health_is_define($t[$i])
            || $t[$i + 1] !== '(' || !is_array($t[$i + 2]) || $t[$i + 2][0] !== T_CONSTANT_ENCAPSED_STRING
            || (is_array($prev) && in_array($prev[0], [T_OBJECT_OPERATOR, T_DOUBLE_COLON, T_FUNCTION], true))) {
            continue;
        }
        $name = setup_health_php_string($t[$i + 2][1]);
        if ($name === null || !isset($want[$name]) || isset($v[$name])) {
            continue;
        }
        if ($t[$i + 3] !== ',' || !isset($t[$i + 4], $t[$i + 5]) || !is_array($t[$i + 4])
            || $t[$i + 4][0] !== T_CONSTANT_ENCAPSED_STRING || $t[$i + 5] !== ')') {
            return null;
        }
        $val = setup_health_php_string($t[$i + 4][1]);
        if ($val === null) {
            return null;
        }
        $v[$name] = $val;
    }
    return $v;
}

// `define` or `\define` (PHP 8 reads the second as one name token).
function setup_health_is_define(array $tok): bool
{
    if ($tok[0] === T_STRING) {
        return strcasecmp($tok[1], 'define') === 0;
    }
    return defined('T_NAME_FULLY_QUALIFIED') && $tok[0] === T_NAME_FULLY_QUALIFIED
        && strcasecmp($tok[1], '\\define') === 0;
}

// The value of a PHP string literal token: single quotes unescape only \\
// and \', double quotes the escapes PHP knows; a double-quoted string with a
// variable in it is not a constant (null).
function setup_health_php_string(string $lit): ?string
{
    $q = $lit[0] ?? '';
    $body = substr($lit, 1, -1);
    if ($q === "'") {
        return preg_replace('/\\\\([\\\\\'])/', '$1', $body);
    }
    if ($q === '"') {
        if (preg_match('/(?<!\\\\)(?:\\\\\\\\)*\$/', $body)) {
            return null;
        }
        return stripcslashes(str_replace('\\$', '$', $body));
    }
    return null;
}

// DB_HOST as wpdb::parse_db_host reads it: an optional "p:" (persistent)
// prefix, then host, [IPv6], host:port, host:/socket or host:port:/socket.
function setup_health_wp_host(string $h): array
{
    if (strncasecmp($h, 'p:', 2) === 0) {
        $h = substr($h, 2);
    }
    $socket = null;
    $pos = strpos($h, ':/');
    if ($pos !== false) {
        $socket = substr($h, $pos + 1);
        $h = substr($h, 0, $pos);
    }
    $port = null;
    if (preg_match('/^\[([^\]]+)\](?::(\d+))?$/', $h, $m)) {
        $h = $m[1];
        $port = $m[2] ?? null;
    } elseif (preg_match('/^([^:]+):(\d+)$/', $h, $m)) {
        [$h, $port] = [$m[1], $m[2]];
    }
    return [$h === '' ? 'localhost' : $h, $port, $socket];
}

function setup_health_norm($host, $port, $socket, $user, $pass, $name): ?array
{
    if (!is_scalar($user) || !is_scalar($name) || !is_scalar($pass) || !is_scalar($host ?? '')) {
        return null;
    }
    $user = (string) $user;
    $name = (string) $name;
    if ($user === '' || $name === '') {
        return null;
    }
    $port = ($port === null || $port === '' || !is_numeric($port)) ? null : (int) $port;
    $socket = ($socket === null || $socket === '' || !is_string($socket)) ? null : $socket;
    return [(string) ($host ?: 'localhost'), $port, $socket, $user, (string) $pass, $name];
}

// 'ok', 'down' or 'skip'.
function setup_health_db_check(?array $db): string
{
    if ($db === null) {
        return 'skip';
    }
    [$host, $port, $socket, $user, $pass, $name] = $db;
    if (extension_loaded('mysqli')) {
        mysqli_report(MYSQLI_REPORT_OFF);
        $m = mysqli_init();
        if ($m === false) {
            return 'down';
        }
        $m->options(MYSQLI_OPT_CONNECT_TIMEOUT, SETUP_HEALTH_TIMEOUT);
        if (defined('MYSQLI_OPT_READ_TIMEOUT')) {
            $m->options(MYSQLI_OPT_READ_TIMEOUT, SETUP_HEALTH_TIMEOUT);
        }
        // A socket is used when one is set, whatever the host says (as the
        // applications' PDO DSNs do); mysqli takes it only with "localhost".
        $ok = @$m->real_connect($socket !== null ? 'localhost' : $host, $user, $pass, $name, $port ?? 0, $socket);
        if (!$ok) {
            return 'down';
        }
        $r = $m->query('SELECT 1');
        $row = $r instanceof \mysqli_result ? $r->fetch_row() : null;
        $m->close();
        return (is_array($row) && (string) ($row[0] ?? '') === '1') ? 'ok' : 'down';
    }
    if (extension_loaded('pdo_mysql')) {
        $dsn = 'mysql:dbname=' . $name . ';'
            . ($socket !== null ? 'unix_socket=' . $socket : 'host=' . $host . ($port !== null ? ';port=' . $port : ''));
        try {
            $pdo = new \PDO($dsn, $user, $pass, [
                \PDO::ATTR_TIMEOUT => SETUP_HEALTH_TIMEOUT,
                \PDO::ATTR_ERRMODE => \PDO::ERRMODE_EXCEPTION,
            ]);
            $ok = (string) $pdo->query('SELECT 1')->fetchColumn() === '1';
            $pdo = null;
            return $ok ? 'ok' : 'down';
        } catch (\Throwable $e) {
            return 'down';
        }
    }
    return 'skip';
}

// 'ok' (PONG, or an authentication error: the server answered), 'down' or
// 'skip'.  Valkey is expected where setup.sh installed its unit: there a
// missing socket means it is stopped or failing (it removes the socket on a
// clean stop and never creates it when it cannot start).  Without the unit
// a socket is still checked when one exists.
function setup_health_valkey(): string
{
    $expected = file_exists(SETUP_HEALTH_VALKEY_UNIT);
    if (!file_exists(SETUP_HEALTH_VALKEY)) {
        return $expected ? 'down' : 'skip';
    }
    $s = @stream_socket_client('unix://' . SETUP_HEALTH_VALKEY, $errno, $errstr, SETUP_HEALTH_TIMEOUT);
    if ($s === false) {
        // EACCES: this pool's user may not open the socket; nothing learned.
        return $errno === 13 ? 'skip' : 'down';
    }
    stream_set_timeout($s, SETUP_HEALTH_TIMEOUT);
    $line = (@fwrite($s, "PING\r\n") === 6) ? @fgets($s, 128) : false;
    fclose($s);
    if ($line === false) {
        return 'down';
    }
    return ($line === "+PONG\r\n" || strncmp($line, '-NOAUTH', 7) === 0 || strncmp($line, '-NOPERM', 7) === 0
            || strncmp($line, '-WRONGPASS', 10) === 0)
        ? 'ok' : 'down';
}

$checks = [
    'php'    => 'ok',
    'db'     => setup_health_db_check(setup_health_db($app, $root)),
    'valkey' => setup_health_valkey(),
];
$fail = in_array('down', $checks, true);

// Whatever an included configuration file printed is dropped.
while (ob_get_level() > 0) {
    ob_end_clean();
}
http_response_code($fail ? 503 : 200);
$out = 'setup-health: ' . ($fail ? 'FAIL' : 'OK') . "\n";
foreach ($checks as $k => $v) {
    $out .= $k . ': ' . $v . "\n";
}
$out .= 'time: ' . (int) round((hrtime(true) - $t0) / 1e6) . " ms\n";
header('Content-Length: ' . strlen($out));
if (($_SERVER['REQUEST_METHOD'] ?? 'GET') !== 'HEAD') {
    echo $out;
}
