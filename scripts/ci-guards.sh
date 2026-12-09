#!/usr/bin/env bash
# Static guards for the nginx tree (no root, no binary needed).
#
#  1. fastcgi.conf and fastcgi_params each set SERVER_SOFTWARE exactly once,
#     from $fastcgi_server_software (http.d/server_software.conf): "nginx"
#     by default (WordPress's $is_nginx / got_url_rewrite() need the name;
#     permalinks lose /index.php otherwise) and "nginx/$nginx_version" only
#     for admin.php (XenForo's Server environment report).  No
#     $nginx_version in the FastCGI files.
#  2. The layout ubuntu-setup-script 1.22 expects: nginx.conf (not the old
#     main file), pid /run/nginx.pid (the unit's PIDFile=), logs under
#     /var/www/logs/nginx, and no load_module / modules-enabled (Brotli is
#     static), and no gzip_static / brotli_static directive: the build
#     compiles neither static module since ubuntu-setup-script 1.22.1, so
#     either directive would fail nginx -t on an updated host.  No HTTP/3
#     either (ubuntu-setup-script 1.22.47 builds without it): no `listen
#     ... quic`, no http3* or quic_* directive and no Alt-Svc header.
#  3. scripts/uss-ref names the ubuntu-setup-script ref CI builds nginx from:
#     a 40-hex commit SHA or a v* tag.
#  4. Centrifugo (ubuntu-setup-script --centrifugo): every upstream, map/geo
#     variable and limit_req zone in the http context is defined once (a
#     duplicate fails nginx -t); upstream xf_centrifugo is loopback 8000 and
#     only h5bp/location/xf_centrifugo.conf proxies to it, from the exact
#     location /connection/websocket, with no URI and no proxy_set_header
#     of its own; no other /connection location and nothing proxies to
#     loopback 8000/8001 (Centrifugo's API is never public);
#     h5bp/proxy_ws_lean.conf matches h5bp/proxy_ws.conf except its 8k
#     tunnel buffer; h5bp/location/xf_uss_token.conf is not included by
#     default.
#  5. Guest caches (1.7.9): a fastcgi_cache_key without $request_method needs
#     `fastcgi_param REQUEST_METHOD $guest_cache_php_method` in the same file
#     (PHP renders a HEAD with an empty body, which would be stored for GET);
#     a proxy_cache_key without it needs proxy_cache_convert_head left on.
#     @xf_guest_cache gives PHP only the key cookies (HTTP_COOKIE), so a
#     stored page never carries a visitor's xf_csrf token.
#  6. Anubis (h5bp/anubis, 1.7.10): the four guest-cache locations in
#     available/xf_server.conf repeat @xf_guest_cache from h5bp/php_xf.conf
#     directive for directive, except fastcgi_pass, the lock, background
#     update, stale and min_uses lines they change on purpose; the http
#     file is the only one with upstreams, maps or zones; nothing under
#     h5bp/anubis/ (enabled/ is setup.sh's) or a seo-bots geo is shipped;
#     every auth_request URI has an exact location that asks with GET and
#     no body; the counted PHP locations set recursive_error_pages on.
#  7. Client-address headers (1.7.12): PHP gets CF-Connecting-IP from
#     $php_cf_connecting_ip (a trusted forwarder's header, else
#     $remote_addr) and empty True-Client-IP, Client-IP and
#     X-Cluster-Client-IP; every proxy header set (a file with
#     proxy_set_header X-Real-IP) overrides the same four.
set -Eeuo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."
fail=0
bad() { printf 'GUARD: %s\n' "$*" >&2; fail=1; }

if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  mapfile -t files < <(git ls-files)
else
  mapfile -t files < <(find . -path ./.git -prune -o -type f -print | sed 's#^\./##')
fi

# 1. SERVER_SOFTWARE
for f in fastcgi.conf fastcgi_params; do
  if [[ ! -f $f ]]; then bad "$f is missing (a source build installs no package copy)"; continue; fi
  n_ok=$(grep -cE '^[[:space:]]*fastcgi_param[[:space:]]+SERVER_SOFTWARE[[:space:]]+\$fastcgi_server_software;[[:space:]]*$' "$f" || true)
  n_all=$(grep -cE '^[[:space:]]*fastcgi_param[[:space:]]+SERVER_SOFTWARE[[:space:]]' "$f" || true)
  [[ $n_ok == 1 && $n_all == 1 ]] || bad "$f: need exactly one 'fastcgi_param SERVER_SOFTWARE \$fastcgi_server_software;' (found ${n_ok} of ${n_all} SERVER_SOFTWARE lines)"
  if grep -niE '\$nginx_version' "$f"; then
    bad "$f: \$nginx_version present"
  fi
done
# The map: bare "nginx" by default, the version on admin.php only.
m=http.d/server_software.conf
if [[ ! -f $m ]]; then
  bad "$m is missing (fastcgi.conf and fastcgi_params use \$fastcgi_server_software)"
else
  grep -qE '^[[:space:]]*map[[:space:]]+\$uri[[:space:]]+\$fastcgi_server_software[[:space:]]*\{' "$m" || bad "$m: no 'map \$uri \$fastcgi_server_software'"
  grep -qE '^[[:space:]]*default[[:space:]]+nginx;[[:space:]]*$' "$m" || bad "$m: the default must be 'nginx' (no version)"
  if [[ $(grep -cF 'nginx_version' "$m") != 1 ]] || ! grep -qF '"~(?:^|/)admin\.php$"   nginx/$nginx_version;' "$m"; then
    bad "$m: \$nginx_version only on the admin.php line"
  fi
fi

# 2. Layout.
[[ -f nginx.conf ]] || bad "nginx.conf is missing"
for f in "${files[@]}"; do
  [[ $f == *.conf || $f == *_conf ]] || continue
  [[ -f $f ]] || continue
  if grep -nH -E '^[[:space:]]*(load_module|include[[:space:]]+[^;]*modules-enabled)' "$f"; then
    bad "$f: load_module/modules-enabled (Brotli is a static module in the 1.22 build)"
  fi
  if grep -nH -E '^[[:space:]]*(gzip_static|brotli_static)([[:space:]]|;)' "$f"; then
    bad "$f: gzip_static/brotli_static (neither static module is compiled in since ubuntu-setup-script 1.22.1)"
  fi
  if grep -nH -E '^[[:space:]]*(listen[[:space:]][^;#]*[[:space:]]quic([[:space:];]|$)|(http3|quic)_?[a-z_]*[[:space:]]|add_header[[:space:]]+Alt-Svc)' "$f"; then
    bad "$f: HTTP/3 (QUIC) directive (the HTTP/3 module is not compiled in since ubuntu-setup-script 1.22.47)"
  fi
done
grep -qE '^[[:space:]]*pid[[:space:]]+/run/nginx\.pid;' nginx.conf || bad "nginx.conf: pid must be /run/nginx.pid (nginx.service PIDFile=, --pid-path)"
grep -qE '^[[:space:]]*error_log[[:space:]]+/var/www/logs/nginx/' nginx.conf || bad "nginx.conf: error_log must be under /var/www/logs/nginx"

# 3. Pinned ubuntu-setup-script ref.
if [[ ! -s scripts/uss-ref ]]; then
  bad "scripts/uss-ref is missing or empty"
else
  # An immutable ref only: a full commit SHA or a release tag (v*).  A branch
  # moves under CI, so a green run would not say which build was tested.
  # The workflow strips all whitespace; only surrounding whitespace is
  # tolerated here, so "v1.22 x" cannot pass as the tag "v1.22x".
  uss_ref=$(grep -m1 . scripts/uss-ref)
  uss_ref=${uss_ref#"${uss_ref%%[![:space:]]*}"}
  uss_ref=${uss_ref%"${uss_ref##*[![:space:]]}"}
  if [[ $(grep -c . scripts/uss-ref) != 1 ]]; then
    bad "scripts/uss-ref must hold exactly one ref on one line"
  elif ! [[ $uss_ref =~ ^[0-9a-f]{40}$ || $uss_ref =~ ^v[0-9][A-Za-z0-9._-]*$ ]]; then
    bad "scripts/uss-ref must be a 40-character commit SHA or a v* release tag (found '${uss_ref}')"
  fi
fi

# 4. Centrifugo.
# Names in the http context (nginx.conf and http.d): an upstream, a map or geo
# variable or a limit_req zone defined twice fails nginx -t on every host.
http_files=(nginx.conf)
for f in "${files[@]}"; do
  [[ $f == http.d/*.conf && -f $f ]] && http_files+=("$f")
done
dups=$(sed -e 's/#.*//' "${http_files[@]}" | {
  sed -nE \
    -e 's/^[[:space:]]*upstream[[:space:]]+([A-Za-z0-9_.-]+)[[:space:]]*\{.*/upstream \1/p' \
    -e 's/^[[:space:]]*(map|geo)[[:space:]].*(\$[A-Za-z0-9_]+)[[:space:]]*\{.*/variable \2/p' \
    -e 's/^[[:space:]]*limit_req_zone[[:space:]].*zone=([A-Za-z0-9_]+):.*/limit_req_zone \1/p'
} | sort | uniq -d)
[[ -z $dups ]] || bad "http context: defined more than once: $(tr '\n' ' ' <<<"$dups")"
if [[ $(sed -e 's/#.*//' "${http_files[@]}" | grep -cE '^[[:space:]]*map[[:space:]]+\$http_upgrade[[:space:]]+\$connection_upgrade[[:space:]]*\{') != 1 ]]; then
  bad "http context: need exactly one 'map \$http_upgrade \$connection_upgrade' (h5bp/proxy_ws*.conf use it)"
fi
c=http.d/xf_centrifugo.conf
if [[ ! -f $c ]]; then
  bad "$c is missing (h5bp/location/xf_centrifugo.conf proxies to upstream xf_centrifugo)"
else
  up=$(sed -e 's/#.*//' "$c" | sed -nE '/^[[:space:]]*upstream[[:space:]]+xf_centrifugo[[:space:]]*\{/,/\}/p')
  [[ -n $up ]] || bad "$c: no 'upstream xf_centrifugo'"
  if [[ $(grep -cE '^[[:space:]]*server[[:space:]]' <<<"$up") != 1 ]] \
    || ! grep -qE '^[[:space:]]*server[[:space:]]+127\.0\.0\.1:8000;[[:space:]]*$' <<<"$up"; then
    bad "$c: upstream xf_centrifugo must have the one server 127.0.0.1:8000 (Centrifugo listens on loopback only)"
  fi
fi
l=h5bp/location/xf_centrifugo.conf
if [[ ! -f $l ]]; then
  bad "$l is missing"
else
  body=$(sed -e 's/#.*//' "$l")
  grep -qE '^[[:space:]]*location[[:space:]]+=[[:space:]]+/connection/websocket[[:space:]]*\{' <<<"$body" \
    || bad "$l: needs the exact 'location = /connection/websocket'"
  if grep -nE '(^|[;{[:space:]])(proxy_set_header|more_set_input_headers)[[:space:]]' <<<"$body"; then
    bad "$l: proxy_set_header in the location (h5bp/proxy_ws_lean.conf sets the headers; a duplicate Host breaks the handshake)"
  fi
  grep -qE '^[[:space:]]*include[[:space:]]+h5bp/proxy_ws_lean\.conf;' <<<"$body" \
    || bad "$l: must include h5bp/proxy_ws_lean.conf"
fi
for f in "${files[@]}"; do
  [[ $f == *.conf || $f == *_conf ]] || continue
  [[ -f $f ]] || continue
  body=$(sed -e 's/#.*//' "$f")
  # Any location naming /connection other than the exact WebSocket one
  # (a prefix would expose /connection/sse, uni_* and emulation).
  if grep -nE '^[[:space:]]*location[[:space:]].*/connection' <<<"$body" \
    | grep -vE ':[[:space:]]*location[[:space:]]+=[[:space:]]+/connection/websocket[[:space:]]*\{'; then
    bad "$f: a /connection location other than 'location = /connection/websocket'"
  fi
  # Only the WebSocket location may reach Centrifugo, without a URI part
  # (proxy_pass http://xf_centrifugo/api would publish the API).
  if grep -qE 'proxy_pass[[:space:]]+https?://xf_centrifugo' <<<"$body"; then
    if [[ $f != "$l" ]] || grep -nE 'proxy_pass[[:space:]]+https?://xf_centrifugo' <<<"$body" \
      | grep -vE ':[[:space:]]*proxy_pass[[:space:]]+http://xf_centrifugo;[[:space:]]*$'; then
      bad "$f: proxy_pass to xf_centrifugo outside $l, or with a URI"
    fi
  fi
  # Nothing else names Centrifugo's loopback ports: a direct proxy_pass would
  # bypass the exact location, and 8001 is its internal API.
  hits=$(grep -nE '(proxy_pass[[:space:]]+https?://|^[[:space:]]*server[[:space:]]+)(127\.0\.0\.1|localhost|\[::1\]):800[01]([^0-9]|$)' <<<"$body" || true)
  if [[ $f == "$c" ]]; then
    hits=$(grep -vE '^[0-9]+:[[:space:]]*server[[:space:]]+127\.0\.0\.1:8000;[[:space:]]*$' <<<"$hits" || true)
  fi
  [[ -z $hits ]] || bad "$f: names loopback 8000/8001 (Centrifugo; only upstream xf_centrifugo in $c may): ${hits}"
  if grep -nE '^[[:space:]]*include[[:space:]]+h5bp/location/xf_uss_token\.conf' <<<"$body"; then
    bad "$f: includes h5bp/location/xf_uss_token.conf (opt-in: its key is the default xf_session cookie)"
  fi
done
# The lean WebSocket include: proxy_ws.conf's directives, 8k tunnel buffer.
w=h5bp/proxy_ws.conf
wl=h5bp/proxy_ws_lean.conf
if [[ ! -f $w || ! -f $wl ]]; then
  bad "$w or $wl is missing"
else
  ws_directives() { sed -e 's/#.*//' -e 's/[[:space:]][[:space:]]*/ /g' -e 's/^ //' -e 's/ $//' "$1" \
    | grep -vE '^$|^proxy_(buffer_size|buffers|busy_buffers_size) '; }
  if ! diff <(ws_directives "$w") <(ws_directives "$wl"); then
    bad "$wl: directives differ from $w (only the tunnel buffer may differ)"
  fi
  [[ $(grep -cE '^[[:space:]]*proxy_buffer_size[[:space:]]+8k;' "$wl") == 1 ]] || bad "$wl: needs exactly one 'proxy_buffer_size 8k;'"
  if grep -nE '^[[:space:]]*proxy_(buffers|busy_buffers_size)[[:space:]]' "$wl"; then
    bad "$wl: proxy_buffers/proxy_busy_buffers_size (unused with buffering off)"
  fi
fi

# 5. Guest caches: HEAD shares the GET entry only when it is rendered as GET.
for f in "${files[@]}"; do
  [[ $f == *.conf && -f $f ]] || continue
  body=$(sed -e 's/#.*//' "$f")
  if grep -qE '^[[:space:]]*fastcgi_cache_key[[:space:]]' <<<"$body" \
     && ! grep -qE '^[[:space:]]*fastcgi_cache_key[[:space:]].*\$request_method' <<<"$body" \
     && ! grep -qE '^[[:space:]]*fastcgi_param[[:space:]]+REQUEST_METHOD[[:space:]]+\$guest_cache_php_method;' <<<"$body"; then
    bad "$f: fastcgi_cache_key without \$request_method needs fastcgi_param REQUEST_METHOD \$guest_cache_php_method (a HEAD would store an empty body for GET)"
  fi
  if grep -qE '^[[:space:]]*proxy_cache_key[[:space:]]' <<<"$body" \
     && ! grep -qE '^[[:space:]]*proxy_cache_key[[:space:]].*\$request_method' <<<"$body" \
     && grep -qE '^[[:space:]]*proxy_cache_convert_head[[:space:]]+off' <<<"$body"; then
    bad "$f: proxy_cache_key without \$request_method needs proxy_cache_convert_head on"
  fi
done
x=h5bp/php_xf.conf
if ! sed -n '/^location @xf_guest_cache/,/^}/p' "$x" | grep -qE '^fastcgi_param HTTP_COOKIE "\$xf_php_cookie_style\$xf_php_cookie_variation\$xf_php_cookie_language";'; then
  bad "$x: @xf_guest_cache must give PHP only the key cookies (fastcgi_param HTTP_COOKIE ...)"
fi
# The shared endpoints (/proxy.php, /css.php...) are guest-cached too (1.7.11).
grep -qx 'fastcgi_param HTTP_COOKIE $xf_proxy_php_cookie;' h5bp/php_xf_proxy.conf \
  || bad "h5bp/php_xf_proxy.conf: a stored guest response must get only the key cookies (\$xf_proxy_php_cookie)"
# Another letter case of .php is denied ahead of every PHP location (1.7.11).
for f in h5bp/location/security_backup_files.conf h5bp/location/security_wp.conf \
         h5bp/location/security_chev.conf h5bp/location/security_flarum.conf; do
  grep -q '^[[:space:]]*include h5bp/location/security_php_case.conf;' "$f" \
    || bad "$f: include h5bp/location/security_php_case.conf (.PHP was sent as source)"
done
grep -qF '(?-i:\.(?!php$)[Pp][Hh][Pp]$)' h5bp/location/security_xf.conf \
  || bad "h5bp/location/security_xf.conf: the deny regex must refuse .PHP/.Php"
# XenForo's private trees are denied at any depth (subdirectory boards, 1.7.15).
grep -qF '/src/(?:XF|addons|vendor)/.*\.[^/]+$|/internal_data/.*\.[^/]+$|' h5bp/location/security_xf.conf \
  || bad "h5bp/location/security_xf.conf: src/ and internal_data/ files below the root must be denied"
# GET searches run a query: rate-limited in their own zone (1.7.15).
grep -q 'limit_req_zone \$limit_req_login_key zone=limit_req_search:' http.d/limit_req.conf \
  || bad "http.d/limit_req.conf: limit_req_search zone missing"
[[ $(grep -c 'limit_req zone=limit_req_search burst=10 nodelay;' h5bp/xf2.conf) -eq 3 ]] \
  || bad "h5bp/xf2.conf: /search/search, /search/member and /search/N/older must use limit_req_search"
# SVG served as a file carries the sandbox policy (1.7.11).
for f in h5bp/location/xf_static_assets.conf conf.d/templates/sample_chev.conf; do
  grep -q 'include h5bp/security/svg-sandbox.conf;' "$f" \
    || bad "$f: include h5bp/security/svg-sandbox.conf (SVG scripts ran on the site's origin)"
done
# Every server-level header set carries the SVG sandbox (1.7.16): an SVG a
# location without its own add_header serves gets the policy too.
for f in h5bp/basic.conf h5bp/basic_headers.conf h5bp/basic_flarum.conf h5bp/basic_flarum_headers.conf \
         h5bp/basic_xf.conf h5bp/basic_xf_headers.conf; do
  grep -q '^[[:space:]]*include h5bp/security/svg-sandbox.conf;' "$f" \
    || bad "$f: include h5bp/security/svg-sandbox.conf (an uploaded SVG ran script on the site's origin)"
done
# WordPress: only the front controller reads the guest cache (1.7.16).
perl -0ne 'exit(/location ~ \[\^\/\]\\\.php\$ \{[^}]*?fastcgi_cache off;/s ? 0 : 1)' h5bp/php_wp.conf \
  || bad "h5bp/php_wp.conf: the regex PHP location must set fastcgi_cache off (wp-login.php/wp-cron.php were served from the cache)"
grep -qF '"0:/index.php" 1;' h5bp/anubis/available/http.conf \
  || bad 'h5bp/anubis/available/http.conf: $wp_anubis_cacheable must key on $uri (only /index.php takes the cache lookup)'
# Flarum: a login response with the remember cookie is never stored (1.7.16).
grep -q '^map \$upstream_http_set_cookie \$flarum_upstream_login {' http.d/fastcgi_cache_flarum.conf \
  || bad 'http.d/fastcgi_cache_flarum.conf: map $flarum_upstream_login is missing'
grep -q 'fastcgi_no_cache .*\$flarum_upstream_login;' h5bp/php_flarum.conf \
  || bad 'h5bp/php_flarum.conf: fastcgi_no_cache must include $flarum_upstream_login'
# The Centrifugo token route is limited per address, not only per cookie (1.7.11).
grep -q 'limit_req zone=uss_acc_rt_addr ' h5bp/location/xf_uss_token.conf \
  || bad "h5bp/location/xf_uss_token.conf: limit_req zone=uss_acc_rt_addr (the session cookie is the client's choice)"


# 6. Anubis: the gate's cache locations track @xf_guest_cache.
ax=h5bp/anubis/available/xf_server.conf
if [[ ! -f $ax ]]; then
  bad "$ax is missing"
else
  xf_cache_dirs() { sed -e 's/#.*//' -e 's/[[:space:]][[:space:]]*/ /g' -e 's/^ //' -e 's/ $//' \
    | grep -vE '^$|^fastcgi_pass |^fastcgi_cache_(lock|background_update|use_stale|min_uses) '; }
  want=$(sed -n '/^location @xf_guest_cache {/,/^}/p' "$x" | sed '1d;$d' | xf_cache_dirs)
  [[ -n $want ]] || bad "$x: no location @xf_guest_cache"
  for loc in xf_guest_cache_lookup xf_guest_cache_limited anubis_gate_xf_cache anubis_open_xf_cache; do
    got=$(sed -n "/^location @${loc} {/,/^}/p" "$ax" | sed '1d;$d' | xf_cache_dirs \
      | grep -vE '^(if |fastcgi_next_upstream |error_log |recursive_error_pages |error_page |limit_req |limit_req_status |auth_request )')
    [[ -n $got ]] || { bad "$ax: no location @${loc}"; continue; }
    diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") >&2 \
      || bad "$ax: @${loc} differs from @xf_guest_cache in $x (copy the change over)"
  done
fi
# 6b. Anubis (1.7.14): the shared gate's cache locations track their sources.
as=h5bp/anubis/available/server.conf
if [[ ! -f $as ]]; then
  bad "$as is missing"
else
  gate_extra='^(if |fastcgi_next_upstream |error_log |recursive_error_pages |error_page |limit_req |limit_req_status |auth_request )'
  c=h5bp/php_chev_cache.conf
  want=$(sed -n '/^location @chev_guest_cache {/,/^}/p' "$c" | sed '1d;$d' | xf_cache_dirs)
  [[ -n $want ]] || bad "$c: no location @chev_guest_cache"
  for loc in chev_guest_cache_lookup chev_guest_cache_limited anubis_gate_chev_cache anubis_open_chev_cache; do
    got=$(sed -n "/^location @${loc} {/,/^}/p" "$as" | sed '1d;$d' | xf_cache_dirs | grep -vE "$gate_extra")
    [[ -n $got ]] || { bad "$as: no location @${loc}"; continue; }
    diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") >&2 \
      || bad "$as: @${loc} differs from @chev_guest_cache in $c (copy the change over)"
  done
  want=$(xf_cache_dirs < h5bp/php_wp_handler.conf)
  got=$(sed -n '/^location @wp_guest_cache_lookup {/,/^}/p' "$as" | sed '1d;$d' | xf_cache_dirs | grep -vE "$gate_extra")
  diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") >&2 \
    || bad "$as: @wp_guest_cache_lookup differs from h5bp/php_wp_handler.conf (copy the change over)"
  # Every status a counter raises is mapped at the server level, and every
  # counter is included where it belongs (and never in wp-cron.php).
  for pl in h5bp/anubis/available/*_page_limit.conf; do
    grep -qx 'recursive_error_pages on;' "$pl" || bad "$pl: recursive_error_pages on is required"
    [[ $pl == */xf_page_limit.conf ]] && continue
    for st in $(sed -e 's/#.*//' "$pl" | grep -oE 'return 4[0-9][0-9];|limit_req_status 4[0-9][0-9];' | grep -oE '4[0-9][0-9]' | grep -v '^404$' | sort -u); do
      grep -qE "^error_page $st = @" "$as" || bad "$as: no server-level error_page for $st ($pl)"
    done
  done
  grep -q 'include h5bp/anubis/enabled/php_page_limit\*.conf;' h5bp/php.conf || bad "h5bp/php.conf: the Anubis counter include is missing"
  grep -q 'include h5bp/anubis/enabled/chev_plain_page_limit\*.conf;' h5bp/php_chev.conf || bad "h5bp/php_chev.conf: the Anubis counter include is missing"
  [[ $(grep -c 'include h5bp/anubis/enabled/chev_page_limit\*.conf;' h5bp/php_chev_cache.conf) -eq 2 ]] || bad "h5bp/php_chev_cache.conf: both PHP locations need the Anubis counter"
  [[ $(grep -c 'include h5bp/anubis/enabled/wp_page_limit\*.conf;' h5bp/php_wp.conf) -eq 2 ]] || bad "h5bp/php_wp.conf: /index.php and the PHP regex location need the Anubis counter"
  sed -n '/^location = \/wp-cron\.php {/,/^}/p' h5bp/php_wp.conf | grep -q page_limit \
    && bad "h5bp/php_wp.conf: wp-cron.php must never reach the gate (its allow/deny would be skipped)"
  for b in h5bp/basic.conf h5bp/basic_headers.conf; do
    grep -qx 'include h5bp/anubis/enabled/server\*.conf;' "$b" || bad "$b: include h5bp/anubis/enabled/server*.conf is missing"
  done
  for b in h5bp/basic_xf.conf h5bp/basic_xf_headers.conf; do
    grep -q 'anubis/enabled/server' "$b" && bad "$b: XenForo has its own gate (xf_server.conf); server.conf would repeat its locations"
  done
fi
for f in h5bp/anubis/*.conf h5bp/anubis/available/*.conf; do
  [[ $f == h5bp/anubis/available/http.conf ]] && continue
  if sed -e 's/#.*//' "$f" | grep -nE '^[[:space:]]*(upstream|map|geo|limit_req_zone|proxy_cache_path)[[:space:]]'; then
    bad "$f: http-level directive outside h5bp/anubis/available/http.conf"
  fi
done
# Every auth_request URI has an exact location that asks with GET and drops
# the body: the subrequest keeps the page's method and Content-Length, so
# Anubis waited for a POST body that never came, the check timed out and
# the gate failed open for every POST.
for u in $(sed -e 's/#.*//' h5bp/anubis/available/*.conf | awk '$1 == "auth_request" { sub(/;$/, "", $2); print $2 }' | sort -u); do
  blk=$(awk -v l="location = $u {" '$0 == l { p = 1 } p { print } p && /^}/ { exit }' h5bp/anubis/locations.conf)
  for d in 'internal;' 'proxy_method GET;' 'proxy_pass_request_body off;' 'proxy_set_header Content-Length "";'; do
    grep -qF -- "$d" <<<"$blk" || bad "h5bp/anubis/locations.conf: location = $u needs '$d' (auth_request subrequest)"
  done
done
# The counted PHP locations raise the chain's first internal status (418,
# 449): with recursive_error_pages off there, nginx ignores every later
# location's error_page and the chain stops at the first hop.
grep -qx 'recursive_error_pages on;' h5bp/anubis/available/xf_page_limit.conf \
  || bad "h5bp/anubis/available/xf_page_limit.conf: recursive_error_pages on is required"
# Fail open (1.7.11): every auth_request 500 goes to a location limited by
# anubis_open.  A pass cookie skips the 4-a-minute counter, so an unlimited
# fail-open location served PHP to any junk cookie while Anubis was slow.
for l in $(sed -e 's/#.*//' h5bp/anubis/available/*.conf | awk '$1 == "error_page" && $2 == "500" { sub(/;$/, "", $4); sub(/^@/, "", $4); print $4 }' | sort -u); do
  sed -n "/^location @${l} {/,/^}/p" h5bp/anubis/available/*.conf | grep -q 'limit_req zone=anubis_open ' \
    || bad "h5bp/anubis: fail-open location @${l} needs limit_req zone=anubis_open"
done
grep -q 'limit_req zone=anubis_api ' h5bp/anubis/locations.conf \
  || bad "h5bp/anubis/locations.conf: the public /.within.website/ endpoints need limit_req zone=anubis_api"
if compgen -G 'h5bp/anubis/enabled/*' >/dev/null || compgen -G 'h5bp/anubis/seo-bots*' >/dev/null; then
  bad "h5bp/anubis/enabled/ and seo-bots*.geo belong to setup.sh, not the tree"
fi

# 7. Client-address headers (1.7.12).
norm() { sed -e 's/#.*//' -e 's/[[:space:]][[:space:]]*/ /g' -e 's/^ //' -e 's/ $//' "$1"; }
fc=$(norm snippets/fastcgi-php-common.conf)
for d in 'fastcgi_param HTTP_CF_CONNECTING_IP $php_cf_connecting_ip;' 'fastcgi_param HTTP_TRUE_CLIENT_IP "";' \
         'fastcgi_param HTTP_CLIENT_IP "";' 'fastcgi_param HTTP_X_CLUSTER_CLIENT_IP "";'; do
  grep -qxF -- "$d" <<<"$fc" || bad "snippets/fastcgi-php-common.conf: missing '$d'"
done
# shellcheck disable=SC2016  # nginx variables, not shell expansions
grep -qF 'map "$trusted_forwarder:$http_cf_connecting_ip" $php_cf_connecting_ip {' http.d/https_map.conf \
  || bad 'http.d/https_map.conf: map $php_cf_connecting_ip is missing'
# A file that sets proxy_set_header X-Real-IP is a full proxy header set.
for f in "${files[@]}"; do
  [[ $f == *.conf && -f $f ]] || continue
  body=$(norm "$f")
  grep -q '^proxy_set_header X-Real-IP ' <<<"$body" || continue
  for d in 'proxy_set_header CF-Connecting-IP $php_cf_connecting_ip;' 'proxy_set_header True-Client-IP "";' \
           'proxy_set_header Client-IP "";' 'proxy_set_header X-Cluster-Client-IP "";'; do
    grep -qxF -- "$d" <<<"$body" || bad "$f: sets X-Real-IP but not '$d' (client-address headers)"
  done
done

if [[ $fail != 0 ]]; then exit 1; fi
echo "guards OK"
