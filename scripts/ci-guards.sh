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
#     duplicate fails nginx -t); upstreams xf_centrifugo and xf_centrifugo_b are loopback 8000/8002 and
#     only h5bp/location/xf_centrifugo.conf proxies to it, from the exact
#     locations /connection/websocket (GET) and /connection/http_stream
#     (POST), with no URI and no proxy_set_header of its own; no other /connection location and nothing proxies to
#     loopback 8000-8003 (Centrifugo's API is never public);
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
#  8. 1.7.17: no bracketed IPv6 key in a map on $realip_remote_addr (nginx
#     writes "::1"); the XenForo front-proxy cache refreshes in the
#     background, stores on the second use, keys on $cache_request_uri and
#     never stores a tracking URL, and lists every request-side no_cache
#     variable of @xf_guest_cache; Chevereto guest-caches /index.php only
#     (also through the Anubis lookup); session tickets sit in their own
#     include; the merged map regexes stay one entry each; and every exact
#     Content-Type entry of a response-header map equals what its regex
#     list gives.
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
  # Two loopback slots, each the other's backup, nothing else (1.7.44).
  cf_servers() { # upstream-name -> its server lines, joined with |
    sed -e 's/#.*//' "$c" | sed -nE "/^[[:space:]]*upstream[[:space:]]+$1[[:space:]]*\{/,/\}/p" \
      | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//' | grep '^server ' | paste -sd'|' - || true
  }
  [[ $(cf_servers xf_centrifugo) == 'server 127.0.0.1:8000 max_fails=0;|server 127.0.0.1:8002 max_fails=0 backup;' ]] \
    || bad "$c: upstream xf_centrifugo must be 127.0.0.1:8000 with 127.0.0.1:8002 as backup, both max_fails=0 (Centrifugo listens on loopback only)"
  [[ $(cf_servers xf_centrifugo_b) == 'server 127.0.0.1:8002 max_fails=0;|server 127.0.0.1:8000 max_fails=0 backup;' ]] \
    || bad "$c: upstream xf_centrifugo_b must be 127.0.0.1:8002 with 127.0.0.1:8000 as backup, both max_fails=0"
fi
l=h5bp/location/xf_centrifugo.conf
if [[ ! -f $l ]]; then
  bad "$l is missing"
else
  body=$(sed -e 's/#.*//' "$l")
  grep -qE '^[[:space:]]*location[[:space:]]+=[[:space:]]+/connection/websocket[[:space:]]*\{' <<<"$body" \
    || bad "$l: needs the exact 'location = /connection/websocket'"
  # Each location answers one method; any other gets a 405 that logs nothing
  # (limit_except with deny all logs an error for each such request).
  ws=$(sed -nE '/^[[:space:]]*location[[:space:]]+=[[:space:]]+\/connection\/websocket[[:space:]]*\{/,/^\}/p' <<<"$body")
  grep -qE '^[[:space:]]*if[[:space:]]+\(\$request_method != GET\)[[:space:]]*\{[[:space:]]*return 405;[[:space:]]*\}' <<<"$ws" \
    || bad "$l: 'location = /connection/websocket' must be GET only, with 'return 405'"
  # HTTP streaming: POST only, its request body capped.
  st=$(sed -nE '/^[[:space:]]*location[[:space:]]+=[[:space:]]+\/connection\/http_stream[[:space:]]*\{/,/^\}/p' <<<"$body")
  if ! grep -qE '^[[:space:]]*if[[:space:]]+\(\$request_method != POST\)[[:space:]]*\{[[:space:]]*return 405;[[:space:]]*\}' <<<"$st" \
    || ! grep -qE '^[[:space:]]*client_max_body_size[[:space:]]+16k;' <<<"$st"; then
    bad "$l: needs the exact 'location = /connection/http_stream', POST only, client_max_body_size 16k"
  fi
  if grep -nE '(^|[;{[:space:]])(proxy_set_header|more_set_input_headers)[[:space:]]' <<<"$body"; then
    bad "$l: proxy_set_header in the location (h5bp/proxy_ws_centrifugo.conf sets the headers; one here would drop them all)"
  fi
  grep -qE '^[[:space:]]*include[[:space:]]+h5bp/proxy_ws_centrifugo\.conf;' <<<"$body" \
    || bad "$l: must include h5bp/proxy_ws_centrifugo.conf"
  # The slot choice, the same in both locations and never through the open
  # file cache (a switch would be seen up to 30 s late; 1.7.44).
  for cf_line in 'open_file_cache off;' 'proxy_pass http://xf_centrifugo;' \
    'if (-e /usr/local/lib/setup-centrifugo/active-b) { proxy_pass http://xf_centrifugo_b; }'; do
    for cf_loc in "$ws" "$st"; do
      grep -qxF -- "    $cf_line" <<<"$cf_loc" || bad "$l: a location lacks '$cf_line' (setup.sh switches Centrifugo's slot with it)"
    done
  done
fi
for f in "${files[@]}"; do
  [[ $f == *.conf || $f == *_conf ]] || continue
  [[ -f $f ]] || continue
  body=$(sed -e 's/#.*//' "$f")
  # Any location naming /connection other than the two exact ones
  # (a prefix would expose /connection/sse, uni_* and emulation).
  if grep -nE '^[[:space:]]*location[[:space:]].*/connection' <<<"$body" \
    | grep -vE ':[[:space:]]*location[[:space:]]+=[[:space:]]+/connection/(websocket|http_stream)[[:space:]]*\{'; then
    bad "$f: a /connection location other than 'location = /connection/websocket' and '/connection/http_stream'"
  fi
  # Only these two locations may reach Centrifugo, without a URI part
  # (proxy_pass http://xf_centrifugo/api would publish the API).
  if grep -qE 'proxy_pass[[:space:]]+https?://\$?xf_centrifugo' <<<"$body"; then
    if [[ $f != "$l" ]] || grep -nE 'proxy_pass[[:space:]]+https?://\$?xf_centrifugo' <<<"$body" \
      | grep -vE ':[[:space:]]*(if \(-e [a-z/-]+\) \{ )?proxy_pass[[:space:]]+http://xf_centrifugo(_b; \}|;)[[:space:]]*$'; then
      bad "$f: proxy_pass to xf_centrifugo outside $l, or with a URI"
    fi
  fi
  # Nothing else names Centrifugo's loopback ports: a direct proxy_pass would
  # bypass the exact location, and 8001 and 8003 are its internal API.
  hits=$(grep -nE '(proxy_pass[[:space:]]+https?://|^[[:space:]]*server[[:space:]]+)(127\.0\.0\.1|localhost|\[::1\]):800[0-3]([^0-9]|$)' <<<"$body" || true)
  if [[ $f == "$c" ]]; then
    hits=$(grep -vE '^[0-9]+:[[:space:]]*server[[:space:]]+127\.0\.0\.1:800[02] max_fails=0( backup)?;[[:space:]]*$' <<<"$hits" || true)
  fi
  [[ -z $hits ]] || bad "$f: names loopback 8000-8003 (Centrifugo; only the two upstreams in $c may): ${hits}"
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

# Centrifugo's own include: the lean one with fewer headers (1.7.45).
wc=h5bp/proxy_ws_centrifugo.conf
if [[ ! -f $wc ]]; then
  bad "$wc is missing"
else
  ws_plain() { sed -e 's/#.*//' -e 's/[[:space:]][[:space:]]*/ /g' -e 's/^ //' -e 's/ $//' "$1" | grep -vE '^$|^proxy_set_header '; }
  diff <(ws_plain "$wl") <(ws_plain "$wc") || bad "$wc: directives other than the headers differ from $wl"
  # shellcheck disable=SC2016 # nginx variables
  for cf_line in 'Host $php_http_host;' 'X-Real-IP $remote_addr;' 'Upgrade $http_upgrade;' 'Connection $connection_upgrade;' \
    'Cookie "";' 'X-Forwarded-For "";' 'CF-Connecting-IP "";' 'True-Client-IP "";' 'Client-IP "";' 'X-Cluster-Client-IP "";'; do
    sed -e 's/[[:space:]][[:space:]]*/ /g' "$wc" | grep -qxF -- "proxy_set_header $cf_line" || bad "$wc: lacks proxy_set_header $cf_line"
  done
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
# GET searches run a query: rate-limited in their own zone (1.7.15), keyed on
# the route in every URL form and applied in the one uncached handler; the
# guest cache never takes them, or they would skip it (1.7.30).
grep -q 'limit_req_zone \$xf_search_key zone=limit_req_search:' http.d/limit_req.conf \
  || bad "http.d/limit_req.conf: limit_req_search zone missing"
grep -qx 'limit_req zone=limit_req_search burst=10 nodelay;' h5bp/php_xf_handler.conf \
  || bad "h5bp/php_xf_handler.conf: limit_req_search is missing"
[[ $(grep -oF 'search/(?:search|member|[0-9]+/older)' http.d/fastcgi_cache.conf | wc -l) -eq 2 ]] \
  || bad "http.d/fastcgi_cache.conf: \$xf_nocache_uri must list the search routes in both URL forms"
grep -qF '(?:(?<=\+|%20)|[_.]|%5f|%2e)(?:x|%[57]8)' http.d/fastcgi_cache.conf \
  || bad "http.d/fastcgi_cache.conf: \$xf_nocache_uri must match every spelling of _xfRoute"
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


# 1.7.35: the site itself may record voice messages; other sites' frames may not.
pp_map=$(sed -n '/ \$permissions_policy {/,/^  }/p' nginx.conf)
[[ $(grep -c ',microphone=(self),' <<<"$pp_map") == 4 && $(grep -o 'microphone=' <<<"$pp_map" | wc -l) -eq 4 ]] \
  || bad 'nginx.conf: $permissions_policy must allow microphone=(self) for every document type'
# 1.7.32: popups keep their opener; the value is invalid for CORP, where a
# browser would drop the whole header.
coop_map=$(sed -n '/ \$coop_policy {/,/^  }/p' nginx.conf)
corp_map=$(sed -n '/ \$corp_policy {/,/^  }/p' nginx.conf)
[[ $(grep -c '"same-origin-allow-popups";' <<<"$coop_map") == 4 && $coop_map != *'"same-origin";'* ]] \
  || bad 'nginx.conf: $coop_policy must be same-origin-allow-popups for every document type'
[[ $(grep -c '"same-origin";' <<<"$corp_map") == 4 && $corp_map != *allow-popups* ]] \
  || bad 'nginx.conf: $corp_policy must stay same-origin'

# 6. Anubis: the gate's cache locations track @xf_guest_cache.
# 1.7.31: the pass cookie follows the address family, and Anubis is told by
# nginx, never by the client.
grep -qx 'proxy_set_header X-Pass-Family $anubis_pass_family;' h5bp/anubis/proxy.conf \
  || bad 'h5bp/anubis/proxy.conf must set X-Pass-Family from $anubis_pass_family'
sed -n '/^map $anubis_pass_family $anubis_pass_cookie {/,/^}/p' h5bp/anubis/available/http.conf | grep -qE '^    6 +\$anubis_pass_v6;$' \
  || bad 'h5bp/anubis/available/http.conf: an IPv6 client'"'"'s pass must come from $anubis_pass_v6'
# 1.7.34: an IPv4 pass never stands in for an IPv6 client's (it is refused and
# stays, so every POST of an open page met the challenge).
sed -n '/^map $http_cookie $anubis_pass_v6 {/,/^}/p' h5bp/anubis/available/http.conf | grep -qxF '    default "";' \
  || bad 'h5bp/anubis/available/http.conf: $anubis_pass_v6 must be empty without uss_pass-auth6'
ax=h5bp/anubis/available/xf_server.conf
if [[ ! -f $ax ]]; then
  bad "$ax is missing"
else
  xf_cache_dirs() { sed -e 's/#.*//' -e 's/[[:space:]][[:space:]]*/ /g' -e 's/^ //' -e 's/ $//' \
    | grep -vE '^$|^fastcgi_pass |^fastcgi_cache_(lock|background_update|use_stale|min_uses) '; }
  want=$(sed -n '/^location @xf_guest_cache {/,/^}/p' "$x" | sed '1d;$d' | xf_cache_dirs)
  [[ -n $want ]] || bad "$x: no location @xf_guest_cache"
  for loc in xf_guest_cache_lookup xf_guest_cache_stale xf_guest_cache_limited xf_guest_cache_refresh anubis_gate_xf_cache anubis_open_xf_cache; do
    got=$(sed -n "/^location @${loc} {/,/^}/p" "$ax" | sed '1d;$d' | xf_cache_dirs \
      | grep -vE '^(if |fastcgi_next_upstream |error_log |recursive_error_pages |error_page |limit_req |limit_req_status |limit_req_log_level |auth_request )')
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
  for loc in chev_guest_cache_lookup chev_guest_cache_stale chev_guest_cache_limited anubis_gate_chev_cache anubis_open_chev_cache; do
    got=$(sed -n "/^location @${loc} {/,/^}/p" "$as" | sed '1d;$d' | xf_cache_dirs | grep -vE "$gate_extra")
    [[ -n $got ]] || { bad "$as: no location @${loc}"; continue; }
    diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") >&2 \
      || bad "$as: @${loc} differs from @chev_guest_cache in $c (copy the change over)"
  done
  want=$(xf_cache_dirs < h5bp/php_wp_handler.conf)
  for loc in wp_guest_cache_lookup wp_guest_cache_stale; do
    got=$(sed -n "/^location @${loc} {/,/^}/p" "$as" | sed '1d;$d' | xf_cache_dirs | grep -vE "$gate_extra")
    [[ -n $got ]] || { bad "$as: no location @${loc}"; continue; }
    diff <(printf '%s\n' "$want") <(printf '%s\n' "$got") >&2 \
      || bad "$as: @${loc} differs from h5bp/php_wp_handler.conf (copy the change over)"
  done
  # 1.7.20: a visitor the gate would challenge gets an expired entry first
  for loc in xf_guest_cache_stale chev_guest_cache_stale wp_guest_cache_stale; do
    sed -n "/^location @${loc} {/,/^}/p" h5bp/anubis/available/*server.conf | grep -qxF '    fastcgi_cache_use_stale error;' \
      || bad "h5bp/anubis: @${loc} must serve an expired entry (fastcgi_cache_use_stale error)"
    sed -n "/^location @${loc} {/,/^}/p" h5bp/anubis/available/*server.conf | grep -qxF '    fastcgi_pass anubis_cache_only;' \
      || bad "h5bp/anubis: @${loc} must never reach PHP (fastcgi_pass anubis_cache_only)"
  done
  # 1.7.33: an expired XenForo page is renewed by the visitor who gets the old
  # copy, only when the lookup found an entry, and behind both limits.
  rf=$(sed -n '/^location @xf_guest_cache_refresh {/,/^}/p' "$ax")
  for d in 'fastcgi_pass local_php;' 'fastcgi_cache_background_update on;' \
           'fastcgi_cache_use_stale error timeout invalid_header updating http_503;' \
           'limit_req zone=anubis_open burst=30 nodelay;' 'limit_req zone=anubis_refresh;' \
           'limit_req_status 440;' 'error_page 440 = @xf_guest_cache_stale;'; do
    grep -qxF "    $d" <<<"$rf" || bad "$ax: @xf_guest_cache_refresh needs '$d'"
  done
  sed -n '/^location @xf_guest_cache_limited {/,/^}/p' "$ax" | grep -oE '^    if \(\$[a-z_]+\)' | tr -d ' \n' \
    | grep -qxF 'if($anubis_pass_gate_xf)if($anubis_refresh_xf)if($anubis_challenge_xf)' \
    || bad "$ax: @xf_guest_cache_limited must test the pass, then the refresh, then the challenge"
  sed -n '/ \$anubis_refresh_xf {/,/^}/p' h5bp/anubis/available/http.conf | grep -E '[[:space:]]1;$' | tr -s ' ' \
    | grep -qxF ' "1:0:EXPIRED" 1;' \
    || bad 'h5bp/anubis/available/http.conf: $anubis_refresh_xf must be 1 only for "1:0:EXPIRED"'
  # Every status a counter raises is mapped at the server level, and every
  # counter is included where it belongs (and never in wp-cron.php).
  for pl in h5bp/anubis/available/*_page_limit.conf; do
    grep -qx 'recursive_error_pages on;' "$pl" || bad "$pl: recursive_error_pages on is required"
    # 1.7.20: every include sends $anubis_challenge to the gate, right after
    # the pass cookie, and limits AJAX/API reads (anubis_aux) and writes
    # (anubis_post).
    grep -qE '^if \(\$anubis_challenge_(xf|wp|chev|php)\) \{ return 4[0-9][0-9]; \}$' "$pl" || bad "$pl: if (\$anubis_challenge_<app>) { return 4xx; } is missing"
    # a cacheable request must take the cache lookup before the gate
    awk '/_anubis_cacheable\) / { c = NR } /^if \(\$anubis_challenge_/ { g = NR } END { exit !(c == 0 || c < g) }' "$pl" || bad "$pl: the cache lookup test must come before the challenge"
    grep -qx 'limit_req zone=anubis_aux burst=60 nodelay;' "$pl" || bad "$pl: limit_req zone=anubis_aux is missing"
    grep -qx 'limit_req zone=anubis_post burst=200 nodelay;' "$pl" || bad "$pl: limit_req zone=anubis_post is missing"
    if [[ $pl == */wp_page_limit.conf ]]; then
      grep -qx 'limit_req zone=anubis_res_wp burst=600 nodelay;' "$pl" || bad "$pl: limit_req zone=anubis_res_wp is missing (feeds and wc-api skip the challenge)"
    fi
    if [[ $pl == */xf_page_limit.conf ]]; then
      grep -qx 'limit_req zone=anubis_res burst=600 nodelay;' "$pl" || bad "$pl: limit_req zone=anubis_res is missing (attachments and feeds skip the challenge)"
    fi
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
# 1.7.20: the per-minute page counter is gone; each *_limited cache
# location sends $anubis_challenge to its gate.
grep -rqE 'zone=anubis_page[ ;]|anubis_page\b[^_]' h5bp/anubis/available/*_page_limit.conf h5bp/anubis/available/*server.conf \
  && bad "h5bp/anubis: zone anubis_page is gone (1.7.20); use \$anubis_challenge"
for l in xf_guest_cache_limited chev_guest_cache_limited wp_guest_cache_limited; do
  sed -n "/^location @${l} {/,/^}/p" h5bp/anubis/available/*server.conf | grep -qE '^    if \(\$anubis_challenge_(xf|wp|chev)\) \{ return 4[0-9][0-9]; \}$' \
    || bad "h5bp/anubis: @${l} must send \$anubis_challenge_<app> to the gate"
done
# 1.7.21: setup.sh's CDN probe answers like a solved challenge (302,
# no-store, a cookie) with its marker; without one of them the check
# cannot tell a CDN that drops the pass cookie.
probe=$(sed -n '/^location = \/\.within\.website\/x\/cmd\/anubis\/api\/uss-cdn-probe {/,/^}/p' h5bp/anubis/locations.conf)
for want in 'add_header Cache-Control "no-store" always;' 'add_header Set-Cookie "uss_cdn_probe=1;' 'add_header X-Uss-Cdn-Probe "1" always;' 'return 302 /;'; do
  grep -qF "$want" <<<"$probe" || bad "h5bp/anubis/locations.conf: the uss-cdn-probe location needs: $want"
done
# A credential POST reaches a gate only after limit_req_login rejected it;
# the gate answers 429 (else a pass holder would pass the limit).
for l in anubis_gate_xf anubis_gate_php anubis_gate_chev_plain anubis_gate_chev anubis_gate_wp; do
  sed -n "/^location @${l} {/,/^}/p" h5bp/anubis/available/*server.conf | grep -qxF '    if ($anubis_login_post) { return 429; }' \
    || bad "h5bp/anubis: @${l} must answer 429 to a credential POST"
done
# limit_req runs once per request: a fail-open location refuses what a gated
# location already rejected.
for l in $(grep -ohE '^location @anubis_open_[a-z_]+' h5bp/anubis/available/*server.conf | sed 's/.*@//'); do
  sed -n "/^location @${l} {/,/^}/p" h5bp/anubis/available/*server.conf | grep -qxF '    if ($limit_req_status = REJECTED) { return 429; }' \
    || bad "h5bp/anubis: @${l} must refuse a request a limit already rejected"
done
# Fail open (1.7.11): every auth_request 500 goes to a location limited by
# anubis_open.  A pass cookie skips the challenge, so an unlimited
# fail-open location served PHP to any junk cookie while Anubis was slow.
for l in $(sed -e 's/#.*//' h5bp/anubis/available/*.conf | awk '$1 == "error_page" && $2 == "500" { sub(/;$/, "", $4); sub(/^@/, "", $4); print $4 }' | sort -u); do
  sed -n "/^location @${l} {/,/^}/p" h5bp/anubis/available/*.conf | grep -q 'limit_req zone=anubis_open ' \
    || bad "h5bp/anubis: fail-open location @${l} needs limit_req zone=anubis_open"
done
# 1.7.40: nothing a visitor sends may make Anubis answer an error: nginx takes
# it for an outage and serves the page.  The check gets the pass alone.
chk=$(sed -n '/^location = \/\.within\.website\/x\/cmd\/anubis\/api\/check {/,/^}/p' h5bp/anubis/locations.conf)
for want in 'proxy_pass_request_headers off;' 'proxy_set_header Cookie "uss_pass-auth$anubis_pass_family=$anubis_pass_cookie";'; do
  grep -qxF "    $want" <<<"$chk" || bad "h5bp/anubis/locations.conf: the check needs: $want"
done
for want in 'X-Original-Uri' 'X-Forwarded-Uri'; do
  grep -qxF "proxy_set_header $want \"\";" h5bp/anubis/proxy.conf || bad "h5bp/anubis/proxy.conf must clear $want"
done
[[ $(grep -cE 'uss_pass-auth6?=\(\?<anubis_pass_value6?>\[A-Za-z0-9\._-\]\+\)' h5bp/anubis/available/http.conf) -eq 2 ]] \
  || bad 'h5bp/anubis/available/http.conf: a pass cookie may hold only the characters of a signed token'
# 1.7.42: a named location gets the decoded path in the query (try_files), and
# nginx forwards it as it is; one that asks Anubis sends a fixed address.
while read -r l; do
  b=$(sed -n "/^location @${l} {/,/^}/p" h5bp/anubis/locations.conf h5bp/anubis/available/*.conf)
  grep -q '^    include h5bp/anubis/proxy.conf;' <<<"$b" || continue
  grep -qxF '    rewrite ^ /index.php? break;' <<<"$b" || bad "h5bp/anubis: @${l} must send Anubis a fixed address"
done < <(grep -ohE '^location @[a-z_]+' h5bp/anubis/locations.conf h5bp/anubis/available/*.conf | sed 's/.*@//' | sort -u)
# 1.7.40: WordPress's routes exempt nothing on another app, and a request for
# a XenForo page skips the challenge only as a POST.
for a in xf php; do
  sed -n "/ \$anubis_api_\(route\|match\)_$a {/,/^}/p" h5bp/anubis/available/http.conf | grep -qE 'wp-|wc-ajax|rest_route' \
    && bad "h5bp/anubis/available/http.conf: \$anubis_api_match_$a must not hold WordPress's routes"
  grep -qxF "    1       \$anubis_api_match_$a;" h5bp/anubis/available/http.conf \
    || bad "h5bp/anubis/available/http.conf: \$anubis_api_route_$a must ask \$anubis_api_match_$a"
done
for want in '    1       $anubis_route_match;' '    000     0;' '    "~^[01]:POST:" 0;' '    "~^.{4000}" 1;'; do
  grep -qxF "$want" h5bp/anubis/available/http.conf || bad "h5bp/anubis/available/http.conf: the XenForo page maps need: $want"
done
grep -qF '$anubis_resource_xf$anubis_script_xf" $anubis_challenge_xf {' h5bp/anubis/available/http.conf \
  || bad 'h5bp/anubis/available/http.conf: $anubis_challenge_xf must read $anubis_script_xf'
sed -n '/ \$anubis_script_xf {/,/^}/p' h5bp/anubis/available/http.conf | grep -qxF '    default $anubis_script_part_xf;' \
  && sed -n '/^map \$anubis_page_xf \$anubis_script_part_xf {/,/^}/p' h5bp/anubis/available/http.conf | grep -qE '^    1 +0;$' \
  || bad 'h5bp/anubis/available/http.conf: $anubis_script_xf must be 0 on a page ($anubis_page_xf)'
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
    grep -qxF -- "$d" <<<"$body" || [[ $d == *CF-Connecting-IP* && $'\n'$body$'\n' == *$'\nproxy_set_header CF-Connecting-IP "";\n'* ]] \
      || bad "$f: sets X-Real-IP but not '$d' (client-address headers; \"\" will do for CF-Connecting-IP)"
  done
done

# 8. 1.7.17.
# nginx writes an IPv6 peer without brackets: a "[::1]" key never matched,
# so a local terminator on ::1 got HTTPS off and untrusted headers.
for f in "${files[@]}"; do
  [[ $f == *.conf && -f $f ]] || continue
  hits=$(awk '/^[ \t]*map[ \t]+"?\$realip_remote_addr([":]|[ \t])/ { m = 1; next }
    m && /^[ \t]*\}/ { m = 0; next }
    m { l = $0; sub(/#.*/, "", l); if (l ~ /^[ \t]*include[ \t]/) next; if (index(l, "[")) print FNR ": " l }' "$f")
  [[ -z $hits ]] || bad "$f: bracketed key in a map on \$realip_remote_addr (nginx writes ::1, not [::1]): ${hits}"
done
# shellcheck disable=SC2016  # nginx variables, not shell expansions
grep -qF '"::1:https"' http.d/https_map.conf && grep -qF '"::1"' http.d/https_map.conf \
  || bad 'http.d/https_map.conf: the IPv6 loopback entries ("::1:https", "::1") are missing'

# The XenForo front-proxy cache matches the origin's guest cache.
xp=h5bp/xf_proxy_pass.conf
xpb=$(norm "$xp")
for d in 'proxy_cache_background_update on;' 'proxy_cache_min_uses 2;'; do
  grep -qxF -- "$d" <<<"$xpb" || bad "$xp: missing '$d' (as in h5bp/php_xf.conf)"
done
# shellcheck disable=SC2016  # nginx variables, not shell expansions
grep -qF 'proxy_cache_key "$scheme|$host|$cache_request_uri|' <<<"$xpb" \
  || bad "$xp: proxy_cache_key must use \$cache_request_uri (tracking parameters stored one entry per click)"
xp_nc=$(sed -n 's/^proxy_no_cache //p' <<<"$xpb" | tr -d ';')
xf_nc=$(sed -n '/^location @xf_guest_cache {/,/^}/p' h5bp/php_xf.conf | sed -e 's/#.*//' \
  | sed -nE 's/^[[:space:]]*fastcgi_no_cache[[:space:]]+//p' | tr -d ';')
[[ -n $xp_nc && -n $xf_nc ]] || bad "$xp or h5bp/php_xf.conf: no *_no_cache line"
# $xf_upstream_session is FastCGI-only: the proxy cache honours Set-Cookie.
for v in $xf_nc; do
  [[ $v == "\$xf_upstream_session" ]] && continue
  [[ " $xp_nc " == *" $v "* ]] || bad "$xp: proxy_no_cache lacks $v (h5bp/php_xf.conf @xf_guest_cache has it)"
done

# Chevereto: only the front controller is guest-cached (same rule as
# XenForo 1.22.41 and WordPress 1.7.16).
c=h5bp/php_chev_cache.conf
rx_loc=$(awk '$0 == "location ~ [^/]\\.php$ {" { f = 1 } f { print } f && /^}/ { exit }' "$c")
if [[ -z $rx_loc ]]; then
  bad "$c: no 'location ~ [^/]\\.php\$' block"
elif grep -qE 'return 41[0-9]|chev_guest_cacheable' <<<"$rx_loc"; then
  bad "$c: the regex PHP location must not hand guests to @chev_guest_cache (a script's side effects ran once for every guest)"
fi
[[ $(grep -c 'if ($chev_guest_cacheable) { return 418; }' "$c") == 1 ]] \
  || bad "$c: exactly one guest-cache hand-off (in location = /index.php)"
pl=h5bp/anubis/available/chev_page_limit.conf
if grep -q 'chev_guest_cacheable' "$pl" || ! grep -qxF 'if ($chev_anubis_cacheable) { return 445; }' "$pl"; then
  bad "$pl: the cache lookup must test \$chev_anubis_cacheable (front controller only)"
fi
# shellcheck disable=SC2016  # nginx variables, not shell expansions
if ! grep -qF 'map "$chev_guest_cacheable:$uri" $chev_anubis_cacheable {' h5bp/anubis/available/http.conf \
   || ! grep -qF '"1:/index.php" 1;' h5bp/anubis/available/http.conf; then
  bad 'h5bp/anubis/available/http.conf: map $chev_anubis_cacheable must key on $uri (only /index.php takes the lookup)'
fi

# Session tickets: one swappable include, never set in ssl_engine.conf.
st=h5bp/tls/session_tickets.conf
if [[ ! -f $st ]]; then
  bad "$st is missing (h5bp/tls/ssl_engine.conf includes it)"
else
  [[ $(sed -e 's/#.*//' "$st" | grep -cE '^[[:space:]]*ssl_session_tickets[[:space:]]+(on|off);') == 1 ]] \
    || bad "$st: needs exactly one 'ssl_session_tickets on|off;'"
  if sed -e 's/#.*//' "$st" | grep -nE 'ssl_session_ticket_key|ssl_early_data'; then
    bad "$st: no static ticket key (it disables rotation) and no 0-RTT"
  fi
fi
grep -qx 'include h5bp/tls/session_tickets.conf;' h5bp/tls/ssl_engine.conf \
  || bad "h5bp/tls/ssl_engine.conf: include h5bp/tls/session_tickets.conf is missing"
if sed -e 's/#.*//' h5bp/tls/ssl_engine.conf | grep -nE '^[[:space:]]*ssl_session_tickets[[:space:]]'; then
  bad "h5bp/tls/ssl_engine.conf: ssl_session_tickets belongs in $st (one file an A/B can swap)"
fi

# Merged map regexes (1.7.17): one PCRE call per lookup.  A map tries its
# regexes one by one, so a second entry with the same value brings back a
# call per request that matches none (the common case).
map_regexes() { # file, $variable -> that map's regex entries
  awk -v v="$2" '$1 == "map" && $(NF - 1) == v && $NF == "{" { f = 1; next }
    f && /^[ \t]*\}/ { exit } f && /^[ \t]*"?~/ { print }' "$1"
}
# shellcheck disable=SC2016  # nginx variables, not shell expansions
for mv in 'http.d/fastcgi_cache.conf $req_encoded_path' 'http.d/fastcgi_cache.conf $xf_guest_cookie' \
          'http.d/fastcgi_cache_chev.conf $chev_guest_cookie' 'http.d/fastcgi_cache_flarum.conf $flarum_guest_cookie' \
          'http.d/wordpress_cache_map.conf $wp_cache_bypass_cookie'; do
  n=$(map_regexes "${mv% *}" "${mv#* }" | grep -c . || true)
  [[ $n == 1 ]] || bad "${mv% *}: map ${mv#* } needs exactly one regex entry (found ${n}; join the alternatives)"
done

# Exact Content-Type entries in the response-header maps (1.7.17): exact
# strings are a hash lookup tried before any regex, so each one must hold
# the value the regex list gives for it, or the fast path changes a header.
# Exact keys are case-insensitive, so every regex must be "~*" for that to
# hold; nginx runs no regex on an empty value, so the "" entry is its own.
# A map without regexes ($svg_sandbox_csp) is an exact list by design.
ct_maps=()
for f in "${files[@]}"; do
  [[ $f == *.conf && -f $f ]] || continue
  grep -qE '^[[:space:]]*map[[:space:]]+\$sent_http_content_type[[:space:]]' "$f" && ct_maps+=("$f")
done
if (( ${#ct_maps[@]} )); then
  awk '
    function unq(s) { if (s ~ /^".*"$/) s = substr(s, 2, length(s) - 2); return s }
    function flush(   i, j, got) {
      if (nr == 0) return
      for (i = 1; i <= ne; i++) {
        got = dflt
        for (j = 1; j <= nr; j++) if (tolower(ek[i]) ~ rp[j]) { got = rv[j]; break }
        if (got != ev[i]) { printf "%s: map %s: \"%s\" gives \"%s\", its regex list \"%s\"\n", FILENAME, var, ek[i], ev[i], got; bad = 1 }
      }
    }
    /^[ \t]*map[ \t]+\$sent_http_content_type[ \t]+\$[A-Za-z0-9_]+[ \t]*\{/ { inmap = 1; var = $3; ne = 0; nr = 0; dflt = ""; next }
    inmap && /^[ \t]*\}/ { flush(); inmap = 0; next }
    inmap {
      line = $0; sub(/^[ \t]+/, "", line)
      if (line ~ /^#/ || line == "") next
      sub(/;[ \t]*(#.*)?$/, "", line)
      if (line ~ /^"/) { key = substr(line, 2); p = index(key, "\""); val = substr(key, p + 1); key = substr(key, 1, p - 1) }
      else { key = line; sub(/[ \t].*$/, "", key); val = substr(line, length(key) + 1) }
      sub(/^[ \t]+/, "", val); sub(/[ \t]+$/, "", val); val = unq(val)
      if (key == "default") { dflt = val; next }
      if (key ~ /^~/) {
        if (key !~ /^~\*/ || key ~ /\(\?|\\[A-Za-z0-9]/) { printf "%s: map %s: %s is not a plain ~* pattern (the exact entries rely on one)\n", FILENAME, var, key; bad = 1; next }
        pat = tolower(substr(key, 3)); gsub(/\\\//, "/", pat)
        nr++; rp[nr] = pat; rv[nr] = val; next
      }
      if (key == "") next
      ne++; ek[ne] = key; ev[ne] = val
    }
    END { exit bad }
  ' "${ct_maps[@]}" >&2 || bad "response-header maps: an exact Content-Type entry differs from its regex list (see above)"
fi
for mv in cache_control x_frame_options content_security_policy permissions_policy referrer_policy coop_policy corp_policy cors; do
  sed -n "/^[[:space:]]*map \$sent_http_content_type \$${mv} {/,/^[[:space:]]*}/p" nginx.conf | grep -qF '"text/html; charset=utf-8"' \
    || bad "nginx.conf: map \$${mv} lost its exact \"text/html; charset=utf-8\" entry (every cached page ran its regexes)"
done
sed -n '/^map \$sent_http_content_type \$expires {/,/^}/p' h5bp/web_performance/cache_expiration.conf | grep -qF '"text/html; charset=utf-8"' \
  || bad "h5bp/web_performance/cache_expiration.conf: map \$expires lost its exact \"text/html; charset=utf-8\" entry"
# shellcheck disable=SC2016  # nginx variables, not shell expansions
grep -qE '^[[:space:]]*"br, gzip"[[:space:]]+gzip;' http.d/fastcgi_cache.conf \
  || bad 'http.d/fastcgi_cache.conf: $guest_cache_enc lost its exact "br, gzip" entry (Cloudflare)'

# 1.7.41: a location that stores XenForo pages gives PHP one fixed Accept and
# never stores its 406 (an image, for a request that accepts images only) or 429.
for f in h5bp/php_xf.conf h5bp/php_xf_proxy.conf h5bp/anubis/available/xf_server.conf; do
  n=$(grep -cE '^[[:space:]]*fastcgi_cache_key[[:space:]]' "$f" || true)
  a=$(grep -cE '^[[:space:]]*fastcgi_param[[:space:]]+HTTP_ACCEPT "text/html' "$f" || true)
  v=$(grep -cE '^[[:space:]]*fastcgi_cache_valid[[:space:]]+403 406 429[[:space:]]+0s;' "$f" || true)
  [[ $n -gt 0 && $a == "$n" && $v == "$n" ]] || bad "$f: $n cache locations, $a with a fixed HTTP_ACCEPT, $v that never store a 406 or 429"
done
grep -qE '^proxy_cache_valid[[:space:]]+403 406 429 0s;' h5bp/xf_proxy_pass.conf || bad "h5bp/xf_proxy_pass.conf: a 406 must not be stored"

# 1.7.43: an answer XenForo did not finish (the empty page or redirect for a
# discouraged address) is never stored.  $xf_upstream_unfinished must not go
# into h5bp/php_xf_proxy.conf: no controller runs there, and /sitemap.php sends
# neither header.  Check 6 compares the gate's copies, check 8 the proxy cache.
grep -qF 'map "$upstream_http_expires$upstream_http_cache_control|$upstream_status|$upstream_http_content_type" $xf_upstream_unfinished {' http.d/fastcgi_cache.conf \
  || bad 'http.d/fastcgi_cache.conf: map $xf_upstream_unfinished is missing'
grep -qE '^fastcgi_no_cache .*\$xf_upstream_unfinished[ ;]' h5bp/php_xf.conf \
  || bad 'h5bp/php_xf.conf: fastcgi_no_cache must include $xf_upstream_unfinished'
# A ban or flood notice answers one visitor: never stored, ahead of "any".
for f in h5bp/php_chev_cache.conf h5bp/php_flarum.conf h5bp/anubis/available/server.conf; do
  awk '/^[ \t]*fastcgi_cache_key[ \t]/ { k++ } /^[ \t]*fastcgi_cache_valid[ \t]+401 403 429 0s;/ { v++; s = 1 }
    /^[ \t]*fastcgi_cache_valid[ \t]+any[ \t]/ { if (!s) b = 1; s = 0 } END { exit !(k > 0 && k == v && !b) }' "$f" \
    || bad "$f: every guest cache needs 'fastcgi_cache_valid 401 403 429 0s;' before 'any'"
done
# WooCommerce's login pages meet the credential limit; its Store API does not.
[[ $(grep -cF '"~*^POST:(?![^?]*/wp-json/)[^?]*/(?:my-account|checkout(?!/+order-received))(?:[/?]|$)" $limit_req_login_key;' http.d/limit_req.conf) -eq 1 ]] \
  || bad "http.d/limit_req.conf: the line for my-account and checkout (WooCommerce's login form) is missing"
# What skips the challenge on WordPress is limited per address.
ah=h5bp/anubis/available/http.conf
sed -n '/^map "[^"]*\$anubis_resource_wp" \$anubis_res_wp_key {/,/^}/p' "$ah" | grep -qE '^    0001 +\$limit_req_login_key;$' \
  && grep -qx 'limit_req_zone $anubis_res_wp_key zone=anubis_res_wp:10m rate=10r/s;' "$ah" \
  || bad "$ah: WordPress's resources need their own limit (anubis_res_wp)"
sed -n '/^location @wp_guest_cache_limited {/,/^}/p' h5bp/anubis/available/server.conf | grep -qxF '    limit_req zone=anubis_res_wp burst=600 nodelay;' \
  || bad "h5bp/anubis/available/server.conf: @wp_guest_cache_limited needs limit_req zone=anubis_res_wp"
# X-Frame-Options: left out only on an answer WordPress marks as its embed.
# shellcheck disable=SC2016  # nginx variables, not shell expansions
grep -qx 'add_header X-Frame-Options $wp_frame_options always;' h5bp/basic_headers.conf \
  || bad 'h5bp/basic_headers.conf: X-Frame-Options must be $wp_frame_options (post embeds)'
sed -n '/^map \$upstream_http_x_wp_embed \$wp_frame_options {/,/^}/p' http.d/wordpress_embed.conf | grep -qx '    default $x_frame_options;' \
  || bad 'http.d/wordpress_embed.conf: $wp_frame_options must default to $x_frame_options'

# Filename revving (commented out by default): $1 is the decoded path, so the
# pattern takes the usual asset names and no white space, control character
# or "?" (see the file).
fb=h5bp/location/web_performance_filename-based_cache_busting.conf
perl -e '
  my ($re) = <STDIN> =~ /^location ~\* (\S+) {$/ or exit 1;
  my %ok = ("/a.1.css" => "/a.css", "/d/a.min.99.js" => "/d/a.min.js", "/a b/x.1.css" => "",
    "/\xc3\xa9.v2.PNG" => "/\xc3\xa9.PNG", "/.1.css" => "/.css", "/a.css" => "", "/a.1.txt" => "",
    "/a\nb.1.css" => "", "/a.1.css\n" => "", "/a\rb.1.css" => "", "/a\tb.1.css" => "", "/a\x7fb.1.css" => "", "/a?b.1.css" => "");
  for (keys %ok) { exit 1 if ($_ =~ /$re/i ? "$1.$2" : "") ne $ok{$_} }
' < <(grep '^location ' "$fb") || bad "$fb: the pattern must match asset names only, without white space, control characters or '?'"

if [[ $fail != 0 ]]; then exit 1; fi
echo "guards OK"
