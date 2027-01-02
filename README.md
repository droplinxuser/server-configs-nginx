# [Nginx Server Configs](https://github.com/h5bp/server-configs-nginx)

nginx configuration for speed, security and correct content types, forked
from h5bp and adapted for the source-built nginx that
[`droplinxuser/ubuntu-setup-script`](https://github.com/droplinxuser/ubuntu-setup-script)
installs.

- This repository holds **nginx configuration only**. PHP-FPM, system,
  MariaDB, Valkey and Elasticsearch config, the deployer and the tuning all
  live in ubuntu-setup-script.
- `setup.sh` compiles nginx mainline (binary under
  `/usr/local/lib/setup-nginx`, unit `nginx.service`), syncs this tree into
  `/etc/nginx` and scales it to the host's CPU, RAM, disk and storage class.
  `--optimize` re-applies the same profile on an existing host.
- One branch, `main`, which setup.sh downloads by default
  (`CONFIG_REPO_REF=main`; `CONFIG_SOURCE_DIR=/path` deploys a local
  checkout). The `nginx` and `angie-final` tags are history only.

Release notes are in [`CHANGELOG.md`](CHANGELOG.md).

## Layout on a host

- `/etc/nginx/nginx.conf` is the main file; `pid /run/nginx.pid`, errors in
  `/var/www/logs/nginx/error.log`.
- `fastcgi.conf` and `fastcgi_params` are shipped here (a source build
  installs only the binary). `SERVER_SOFTWARE` is `nginx` with no version,
  and `nginx/<version>` only on XenForo's `admin.php`
  (`http.d/server_software.conf`). `scgi_params` and `uwsgi_params` are not
  shipped: those modules are not built.
- Brotli is compiled in statically (filter module only). setup.sh renders
  `http.d/brotli_conf` to `http.d/brotli.conf`; there is no `load_module`.
  It also writes `snippets/brotli_css.conf`, a higher level for `/css.php` only.
- Compression is on the fly only: no `gzip_static` or `brotli_static` (CI
  refuses one). The `pre-compressed_content_*` snippets are empty so old
  includes still load.
- File-descriptor and umask limits are in the `nginx.service` unit setup.sh
  writes (`LimitNOFILE=524288`, `UMask=0027`).
- `scripts/cloudflare.sh` (cron) validates both Cloudflare IP lists, writes
  `http.d/cloudflare.conf` atomically, tests it with
  `/usr/local/lib/setup-nginx/sbin/nginx -t` and reloads only if the test
  passes. A failed download keeps the previous file. It also writes
  `http.d/cloudflare_ranges_conf` (the ranges only) for a server block that
  lists its own `set_real_ip_from` and so replaces the http-level list:
  `include http.d/cloudflare_ranges_conf;` after its own lines.
- TLS: the default and catch-all servers use the host's self-signed origin
  certificate in `/etc/nginx/ssl/default` (Cloudflare Full mode).
- No HTTP/3: nginx is built without it.

## What differs from upstream h5bp

**Tuning and connections**
- setup.sh sizes worker connections, FastCGI buffers, TLS session cache,
  open-file caches, limit zones and cache sizes per host.
  `worker_connections` is capped at 65k per worker and lower on small hosts.
- `resolver` is only the systemd-resolved stub `127.0.0.53`, with the
  records' own TTLs.
- No global `limit_rate`; set limits per vhost.
- No FastCGI upstream keepalive, and `fastcgi_keep_conn off`: an idle kept
  connection pins a PHP-FPM worker and can stall requests.
- `h5bp/php*.conf` uses 128×32k FastCGI buffers and sets `PATH_TRANSLATED`
  so PHP-FPM does not answer "Access denied".
- TLS session tickets are off; 0-RTT early data is never enabled.

**Request limits** (each answers `429`; loopback exempt; IPv6 counted per /64)
- 403/404 limiter (`h5bp/errors/limit_req_errors.conf`, in every
  `h5bp/basic*.conf`): 403s and 404s nginx itself produces, 20 a minute after
  a burst of 10, separate buckets. PHP's own error pages don't count.
- Credential limiter: login, registration, password reset, WooCommerce's
  `/my-account/` and `/checkout/` forms, XenForo `POST /search/search` and
  `POST /misc/contact`, 20 a minute after a burst of 10.  WooCommerce accepts
  a login on any address, which nginx cannot see: a shop also needs a login
  limiter inside WordPress.  Add a renamed or translated account page to
  `$req_login_key_raw` in `http.d/limit_req.conf`.
- Health-endpoint limiter (`limit_req_health`, `h5bp/setup-health`):
  `/setup-health.php`, 60 a minute after a burst of 30.
- GET-search limiter (`limit_req_search` in `h5bp/php_xf_handler.conf`):
  XenForo searches sent as GET (`/search/search?keywords=...`,
  `/search/member`, `/search/N/older`, and the same routes as
  `index.php?search/search&...` or `_xfRoute=`), same rate, own bucket. Result pages (`/search/N/`)
  and other GETs are never limited.
- No generic per-IP limits and no `limit_conn`. The opt-in
  `h5bp/location/xf_uss_token.conf` (USS Accelerator token route) is not
  included by any template.

**Caches**
- Enabled as real `.conf` files: FastCGI cache, XenForo
  proxy/WebSocket/cache, proxy cache, the credential limiter and the referer
  map.
- `h5bp/wordpress_cache.conf`: 60 s guest page cache for WordPress, bypassed
  for logged-in users, POSTs, admin, cron and REST (decided with `map` in
  `http.d/wordpress_cache_map.conf`).
- Guest caches (WordPress, XenForo, Chevereto, Flarum) deny by cookie:
  `$guest_cookie_unlisted` in `http.d/fastcgi_cache.conf` lets through only
  analytics/consent, CDN/bot and the apps' own page-neutral guest cookies.
  Any other cookie means PHP renders the page and it is never stored.
- An answer meant for one visitor is never stored: 403 and 429 (XenForo,
  Chevereto, Flarum), and the empty page or redirect XenForo gives a
  discouraged address (`$xf_upstream_unfinished`).

**Anubis challenge** (optional, off by default: `setup.sh --nginx anubis=on`
or `--optimize anubis=on`)
- Gates uncached PHP pages of XenForo, WordPress, Chevereto and generic PHP
  sites (not Flarum). setup.sh copies `h5bp/anubis/available/` into
  `h5bp/anubis/enabled/`; while that is empty the tree serves as if the gate
  did not exist.
- The first uncached PHP page of a visitor without a pass cookie gets the
  proof-of-work page (`429`) at once (1.7.20; no per-minute counter).
  Solving it sets the signed
  `uss_pass-auth` cookie (IPv6: `uss_pass-auth6`, 1.7.31; 7 days, bound to the
  address or IPv6 /64), checked
  by `auth_request`; a valid verdict is cached 5 minutes (`anubis_pass`,
  `/home/anubis_cache`).
- Never challenged: guest-cache hits, static files, WebSockets, `/job.php`,
  loopback, search-engine crawler ranges (`h5bp/anubis/seo-bots.geo`,
  refreshed daily), credential POSTs (login, register, search, contact;
  `limit_req_login` still applies), and each app's resources (XenForo
  attachments, XFMG full media, RSS, oEmbed, embeds, the service worker,
  payment callbacks; WordPress feeds, sitemaps, embeds, `wc-api` with a value,
  10 a second per address after a burst of 600; Chevereto oEmbed); robots.txt,
  favicon.ico (on WordPress without a query only) and `/.well-known/` on every
  site.
- An expired guest-cache entry is served as is (STALE) to a visitor without
  a pass cookie instead of the challenge.  On XenForo (1.7.33) that visit
  also renews it, with one background request: at most one per page every 10
  seconds and 2 a second per address after a burst of 30.  On WordPress and
  Chevereto only pass holders, loopback and crawlers renew it.
- Limited instead, without a pass cookie: AJAX (`X-Requested-With`) and
  the app's own API routes (`/api/`, CORS preflights; WordPress `/wp-json/`,
  `admin-ajax.php`, `wc-ajax`; Shlink `/rest/vN/`) to 30 a minute after a
  burst of 60 per address
  (`anubis_aux`); form POSTs and uploads to 60 a minute after 200
  (`anubis_post`). Over it, the challenge.  XenForo's threads, forums, posts,
  profiles and tags get the challenge at once unless the request is a POST
  (1.7.40).
- If Anubis is down, pages are served unchecked (2 a second after a burst
  of 30 per address); a request over a limit gets 429.
- Behind a CDN: the pass cookie arrives on a 302 from
  `/.within.website/x/cmd/anubis/api/pass-challenge`.  A CDN cache rule
  that stores it (Cloudflare with an Edge TTL that ignores `no-store`)
  strips the cookie and every visitor loops on the challenge: bypass the
  cache for `/.within.website/x/cmd/anubis/api/`.  `uss-cdn-probe` there
  answers like a solved challenge so setup.sh can test this.
- Needs nginx with `auth_request` (setup.sh build recipe 9). CI keeps the
  gate's cache locations in step with the guest caches and runs `nginx -t`
  with the gate on.

**Health endpoint** (`h5bp/setup-health`, 1.7.22)
- `/setup-health.php` on every XenForo, WordPress, Chevereto
  (`php_chev_cache.conf`) and Flarum site: 200 `setup-health: OK` when
  PHP-FPM, the site's own database and Valkey (where setup.sh installed it)
  answer; 503 `setup-health: FAIL` naming the check.  Never cached or
  challenged; GET/HEAD only, not logged.  Point an uptime monitor at it with
  keyword `setup-health: OK`.

**Anubis monitor** (`h5bp/anubis/locations.conf`, 1.7.23; dashboard 1.7.24)
- `/setup-anubis-metrics` on every site with the Anubis gate: a dashboard of
  Anubis's counters (`h5bp/anubis/metrics-ui.html`; challenges, solve rate
  and time, gate decisions, CPU and memory) behind basic auth
  (`htpasswd/anubis-metrics`, written by setup.sh).  It reads
  `/setup-anubis-metrics/data`.  Never cached or challenged; GET/HEAD only,
  not logged, 60 a minute per address after 30.

**Centrifugo** (USS Accelerator realtime, `setup.sh --centrifugo`)
- `upstream xf_centrifugo` (loopback 8000) and `xf_centrifugo_b` (8002, used
  while setup.sh's `active-b` file exists) in `http.d/xf_centrifugo.conf`
  and `h5bp/location/xf_centrifugo.conf` (`/connection/websocket`, GET only,
  and `/connection/http_stream`, POST only), proxied with
  `h5bp/proxy_ws_centrifugo.conf` (8k tunnel buffers, only the headers
  Centrifugo reads; no cookies). The HTTP API is never proxied.

**Templates and deploy**
- `conf.d/templates/`: `example.com.conf` plus `sample_*.conf` for XenForo,
  WordPress, Chevereto, Flarum, generic PHP/Lychee, Node, plain proxy and
  other apps. `example.com.conf` uses the embedded self-signed certificate;
  replace it with your real one.
- `snippets/fastcgi-php.conf` is included (a source build lacks it).
- The deployer creates the `/home/*_cache` directories (owner `www-data`),
  removes stale setup.sh filenames, tests and reloads.

## Repository structure

```text
./
├── conf.d/          server blocks; every *.conf not starting with a dot loads
│   └── templates/   per-site templates to copy into conf.d/
├── h5bp/            snippets to include; basic.conf is the recommended set
│   └── location/    location blocks for the server context
├── http.d/          http-context settings
├── snippets/        fastcgi-php.conf
├── scripts/         cloudflare.sh and helpers
├── custom.d/        (create it) your own main-context *.conf, loaded by nginx.conf
├── mime.types
└── nginx.conf
```

## Usage

With ubuntu-setup-script, setup.sh deploys and tunes the tree; nothing else
is needed. To use it without setup.sh, check `user`, `error_log`, `pid` and
`access_log` in `nginx.conf` first, then:

```shell
nginx -t           # test the config
nginx -s reload    # apply it
```

Manage sites in `/etc/nginx/conf.d`:

```bash
cd /etc/nginx/conf.d
cp templates/example.com.conf .actual-hostname.conf          # create (disabled)
sed -i 's/example.com/actual-hostname/g' .actual-hostname.conf
mv .actual-hostname.conf actual-hostname.conf                # enable
mv actual-hostname.conf .actual-hostname.conf                # disable
nginx -s reload
```

## Support

- nginx mainline 1.27.4+ as built by ubuntu-setup-script (needs
  `ssl_certificate_cache`, threads, http_v2, realip, auth_basic,
  auth_request, limit_req and the static ngx_brotli filter). CI builds that
  exact binary with the setup repository's `tools/nginx-build.sh` at the ref
  in `scripts/uss-ref` and runs `nginx -t` on the tree and every template.
- Distribution and nginx.org packages are not supported: they lack Brotli or
  `ssl_certificate_cache`.

## Acknowledgements

[Nginx Server Configs](https://github.com/h5bp/server-configs-nginx) exists
thanks to all its
[contributors](https://github.com/h5bp/server-configs-nginx/graphs/contributors).

## License

The code is available under the [MIT license](LICENSE.txt).
