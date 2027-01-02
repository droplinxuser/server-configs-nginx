### Local fork changes (January 2, 2027, 1.7.46)

* **`web_performance_filename-based_cache_busting.conf` (an optional include that
  is off everywhere) no longer matches names with an encoded space, line break or
  `?`.**  A line break in the address could reach a listed file type in a folder
  next to the document root.  Normal asset names match as before.

### Local fork changes (January 2, 2027, 1.7.45)

* **New Centrifugo connections cost no more than before 1.7.44.**  Looking up the
  active process added about 3 µs to each.  The lookup is cheaper now, and nginx
  forwards only the headers Centrifugo reads (new `h5bp/proxy_ws_centrifugo.conf`).
* **The board's cookies no longer reach Centrifugo**, which never used them.

### Local fork changes (January 2, 2027, 1.7.44)

* **Centrifugo can be updated without closing the open websockets.**  setup.sh
  1.22.104+ starts the new version on a second port (8002) and sends new
  connections there; `h5bp/location/xf_centrifugo.conf` looks up which one is
  active for every new connection, so no reload is needed.  Without the second
  process everything goes to port 8000, as before.
* **A Centrifugo that was restarted serves again at once.**  nginx used to keep it
  out for 10 seconds after a refused connection.

### Local fork changes (January 1, 2027, 1.7.43)

* **An empty page can no longer replace a stored XenForo page.**  XenForo gives
  an address on its "discouraged IPs" list an empty page or a redirect now and
  then.  When such a visitor renewed a guest page, every guest got that answer
  for up to five minutes, behind the Anubis gate and a front proxy too.  Answers
  that XenForo did not finish are not stored now.
* **A ban or "too many requests" answer (403, 429) is not stored** on Chevereto
  and Flarum; XenForo's rule now covers 429 as well.
* **WordPress behind Anubis: `wc-api=`, a robots.txt or a `/.well-known/` address
  added to a search no longer skips the challenge without limit.**  Feeds, embeds,
  payment callbacks and `/.well-known/` lookups work as before, up to 10 a second
  per address after a burst of 600.
* **The login limit counts WooCommerce's `/my-account/` and `/checkout/` forms.**
  Orders placed through AJAX or the Store API are not counted.  A shop still needs
  a login limiter inside WordPress, which accepts a login on any address.
* **Links to a WordPress post show their preview card on other sites again**: the
  post's embed page is sent without `X-Frame-Options`, every other page keeps it.

### Local fork changes (January 1, 2027, 1.7.42)

* **The address of a page no longer reaches Anubis when it shows the
  challenge.**  XenForo's `try_files` puts the decoded path into the query, and
  nginx forwarded it to Anubis unchanged.  An address with `%20` was answered
  with an error instead of the challenge, and one with `%0D%0A` could add
  headers, or a second request, to the one Anubis received.  Anubis is now asked
  for one fixed address; the browser returns to the page as before.

### Local fork changes (January 1, 2027, 1.7.41)

Four faults that one visitor could use against the others.

* **A stored XenForo page can no longer be replaced by an image.**  XenForo
  answers 406 with a PNG to a request that accepts images only.  Such a request
  could be the one that filled or renewed a guest page, and every guest then
  got the PNG.  PHP now sees one fixed `Accept` on every stored page, and a 406
  is never stored.
* **One long address or cookie no longer holds a worker.**  Two patterns grew
  with the square of the length or faster: a 31 KB address took 1.5 s, in which
  that worker served nobody.  Those and three milder ones are now linear.
* **The login limit counts addresses with thousands of slashes.**  Its pattern
  gave up on them, which nginx reads as no match.  It also counts `_xfRoute=` in
  the query for login, registration, lost password, search and contact.
  Searches in the admin panel stay uncounted.
* **`_index`, `-index`, `in_dex` and `?threads/x.1/.json` meet the challenge** on
  AJAX requests, like the page they are.
* `scripts/ci-regex-time-test.sh` times every map pattern on long hostile values
  in CI, and the other two test scripts check the rest.

### Local fork changes (December 31, 2026, 1.7.40)

Closes ways past the Anubis challenge.  Bots that solve it are not affected.

* **A request header can no longer open the gate.**  An `X-Original-Uri` or
  `X-Forwarded-Uri` that Anubis could not parse made its check answer 500,
  which nginx takes for "Anubis is down" and serves the page.  Both are now
  cleared, and the check gets none of the visitor's headers, only the pass
  cookie, which must consist of the characters of a signed token.
* **WordPress's routes count on WordPress only.**  On
  XenForo, `wc-ajax=` or `rest_route=` added to a `/?threads/...` or
  `/index.php?threads/...` address skipped the challenge, and so did an
  `/api/` address with `_xfRoute=`.
* **`X-Requested-With`, OPTIONS, PUT, PATCH and DELETE no longer skip the
  challenge on XenForo's threads, forums, posts, profiles and tags.**  Before,
  each address got 60 to 200 such pages at once.  Profile cards, previews and other
  AJAX parts, and every POST, work as before.  USS Accelerator's endless
  scrolling passes the check by itself.
* **No extra work on ordinary pages.**  The new patterns are looked at only when
  a request claims to be AJAX or an API call, or writes.  They stay fast on long
  addresses, and an address of 4,000 characters gets the challenge.
* `scripts/ci-guards.sh` and `scripts/ci-guest-refresh-test.sh` check all three.

### Local fork changes (December 27, 2026, 1.7.39)

For ubuntu-setup-script 1.22.96.

* **The Anubis monitor shows uptimes**: how long Anubis, nginx, PHP-FPM,
  MariaDB, Valkey and the operating system have been running, each with its start time.  An
  Anubis build that does not report them shows the page as before.
* **Its totals say since when they count.**  They now outlive a restart of
  Anubis, so a restart no longer clears the charts either.
* **Same colours as the challenge and error pages** (slate blue on grey, light
  and dark), no shadows, equal gaps, and no sideways scrolling on narrow
  phones.  Both CSP hashes are updated.

### Local fork changes (December 25, 2026, 1.7.38)

For ubuntu-setup-script 1.22.91.

* **Centrifugo: a request with the wrong method no longer fills the error
  log.**  `/connection/websocket` takes only GET and `/connection/http_stream`
  only POST.  `limit_except` with `deny all` refused anything else with a 403
  and logged "access forbidden by rule" at error level, for example each time
  something on a visitor's side opened the address again with GET.  Both
  locations now answer 405 with `return`, which logs nothing.  What they
  accept is unchanged.  These answers no longer count towards the limit of 20
  refused requests (403) a minute.  `scripts/ci-guards.sh` checks both.

### Local fork changes (December 24, 2026, 1.7.37)

For ubuntu-setup-script 1.22.89.

* **Style sheets (`/css.php`) may have a compression level of their own**:
  the location reads `snippets/brotli_css*.conf`, which setup.sh writes with
  Brotli level 5.  It applies to a sheet nginx compresses itself, not to a
  ready gzip copy.  Pages stay at level 1.  Without the file nothing changes.

### Local fork changes (December 23, 2026, 1.7.36)

For ubuntu-setup-script 1.22.88.

* **Centrifugo: `/connection/http_stream` is proxied too**, POST only, with a
  16 KB body.  USS Accelerator 1.23.11 and newer asks there once per page for
  the online numbers, so they no longer wait for the WebSocket.  Everything
  else under `/connection/` and the API stay unreachable from outside.
  `scripts/ci-guards.sh` checks both locations.

### Local fork changes (December 16, 2026, 1.7.35)

For ubuntu-setup-script 1.22.82.

* **Voice messages can be recorded.**  `Permissions-Policy` sent
  `microphone=()`, so the browser refused the microphone before asking the
  visitor and a recorder could not start.  It is now `microphone=(self)`:
  the site's own pages may ask, the visitor still has to agree, and frames
  of other sites stay denied.  The camera stays off.
* **CI:** `ci-guest-refresh-test.sh` failed about one run in ten.  In a burst
  on an expired page, the one visit allowed to renew it can find the entry
  marked as updating; the page is then renewed 10 seconds later.  The test
  now allows for that.

### Local fork changes (December 16, 2026, 1.7.34)

For ubuntu-setup-script 1.22.81.

* **Anubis: an open page keeps working when the browser moves to IPv6.**  An
  IPv6 visitor without an IPv6 pass was judged by the IPv4 one, which is
  bound to the IPv4 address and always refused.  Anubis then deleted
  `uss_pass-auth6`, not the refused cookie, so every POST and AJAX request
  of an open page (the shoutbox, the live connection's token) got the
  challenge until a new page was loaded and solved it.  Such a visitor now
  counts as having no pass: pages still get the challenge, POST and AJAX
  requests the limits for visitors without a pass.
  - Needs the Anubis build of ubuntu-setup-script 1.22.77 or newer.  An
    older one never sets `uss_pass-auth6`, so IPv6 visitors would be
    challenged on every uncached page.
  - `scripts/ci-guest-refresh-test.sh` covers it; it fails on 1.7.33.

### Local fork changes (December 16, 2026, 1.7.33)

For ubuntu-setup-script 1.22.80.

* **Anubis: an expired XenForo guest page is renewed by the guest who asks
  for it.**  Since 1.7.20 a visitor without a pass got the expired copy from
  a lookup that never reaches PHP, so only pass holders and crawlers renewed
  it.  Each such answer also restarted the cache's one-hour `inactive` timer,
  so a page with steady guest traffic could stay hours old instead of 5
  minutes.  The visitor still gets the old copy at once, and one background
  request now renews it (`@xf_guest_cache_refresh`); the next visitor gets
  the new page.
  - A page that is not stored still meets the challenge: only an entry the
    lookup found expired takes the new path (`$anubis_refresh_xf`).
  - A bot can cause one render per stored page when it expires, where it
    caused none before.  Two limits bound it: one renewal per page every 10
    seconds (`anubis_refresh`), which also covers a page whose new answer is
    not stored (403, 5xx), and 2 a second per address after 30
    (`anubis_open`).  Over a limit the visitor gets the old copy.
  - A link with a tracking parameter never renews: its answer is not stored.
  - WordPress and Chevereto still work as before.
  - `scripts/ci-guest-refresh-test.sh` runs the gate in a private nginx and
    checks the renewal, the challenge, 30 visitors at once and PHP being
    down.  It fails on 1.7.32.

### Local fork changes (December 16, 2026, 1.7.32)

For ubuntu-setup-script 1.22.79.

* **`Cross-Origin-Opener-Policy: same-origin-allow-popups`.**  With
  `same-origin` the browser cut the connection between a page and any window
  it opened on another site, so a payment or "Sign in with" window could not
  report back.  A site that opens ours is still isolated from it.
  `Cross-Origin-Resource-Policy` stays `same-origin`: the new value does not
  exist there, and a browser ignores the whole header when it sees it.

### Local fork changes (December 16, 2026, 1.7.31)

For ubuntu-setup-script 1.22.77.

* **Anubis: a pass per address family.**  The pass is bound to the client
  address, and a browser with both IPv4 and IPv6 changes between them with
  every new connection.  With one cookie each change was a new challenge
  whose pass replaced the other address's.  An IPv6 client's pass is now
  `uss_pass-auth6` (`$anubis_pass_family`, sent to Anubis as
  `X-Pass-Family`, which a client cannot set).  Without one, an IPv6
  client's `uss_pass-auth` is read as before, so the tree also works with
  an Anubis that does not know the header.

### Local fork changes (December 16, 2026, 1.7.30)

For ubuntu-setup-script 1.22.76.

* **The search limit covers every form of the address.**  XenForo reads the
  same route from `/search/search`, `/index.php?search/search&...`,
  `/?search/search&...` and `?_xfRoute=search/search`, but only the first
  was limited, so a client could run unlimited searches by changing the
  spelling.  The zone's key now names the search (`$xf_search_key`) and
  `h5bp/php_xf_handler.conf` applies it; the three prefix locations in
  `h5bp/xf2.conf` are gone.  Same 20 a minute after a burst of 10.
  Searches that run a query are no longer guest-cached (a one-minute
  redirect), or they would reach PHP past the limit.
* **An escaped `_xfRoute` is never cached.**  1.7.26 kept `?_xfRoute=` pages
  out of the guest cache, but only in that spelling; `%5FxfRoute=` and the
  other forms PHP reads as the same name were still stored, with their
  cookies removed.
* **Anubis: attachments and feeds have a limit.**  They skip the challenge,
  because an image or a feed reader cannot solve one, and nothing counted
  them.  Each address now gets 10 a second after a burst of 600
  (`anubis_res`), then the challenge.  Only numbered attachments
  (`/attachments/name.123/`) are exempt, no longer every path below
  `/attachments/`.
* **`scripts/cloudflare.sh` refuses an implausibly wide range.**  An entry
  under `/10` (IPv4) or `/20` (IPv6) drops the whole download and keeps the
  current list; `0.0.0.0/0` used to pass, and would have let any client
  choose the address nginx logs and limits.

### Local fork changes (December 16, 2026, 1.7.29)

For ubuntu-setup-script 1.22.75.

* **Error pages at `/setup-anubis-metrics` keep their style.**  The
  dashboard's Content-Security-Policy allows only the dashboard's own
  inline style and script, but was sent with `always`, so the 401 and
  403 pages at that address arrived with it and the browser dropped their
  inline style.  The header now goes only with the dashboard itself; the
  other security headers stay on every answer.

### Local fork changes (December 15, 2026, 1.7.28)

For ubuntu-setup-script 1.22.73.

* **Refused paths answer 404, and nothing reaches the error log.**  Every
  path rule (`h5bp/location/security_*.conf`, the PHP and Chevereto
  templates, `wp-cron.php` from the network) answered 403 through
  `deny all`, and nginx logs "access forbidden by rule" at error level for
  each one, so scanners filled the error logs.  They now `return 404`,
  which logs nothing and looks like a missing file to a scanner.  The 404
  limiter (`h5bp/errors/limit_req_errors.conf`) counts them, so refused
  and missing paths share one bucket of 20 a minute per address after 10.
* The per-app combined rules (XenForo, WordPress, Chevereto, Flarum) have
  one answer for every tier: the `*_deny_nf` captures and their `if`
  tests are gone.  The uploader accept-list rule (`/x/.aac,.png`) is
  folded into the dotfile rule, which answers the same 404.
* `wp-cron.php` stays loopback-only through the `$login_req_whitelist`
  geo (127.0.0.0/8, ::1) instead of `allow`/`deny`.
* Unchanged: method restrictions (`limit_except ... { deny all; }`) keep
  their 403, and so does the 403 limiter for them.

### Local fork changes (December 15, 2026, 1.7.27)

For ubuntu-setup-script 1.22.71.

* **The Anubis dashboard takes the Facebook palette**, with the challenge
  page and nginx's error pages (ubuntu-setup-script 1.22.71): blue
  `#1877F2` (`#2D88FF` in dark mode), green `#42B72A` (`#45BD62`) for the
  second series, grey `#F0F2F5`, text `#1C1E21` / `#65676B`, dark
  `#18191A` / `#242526`.  Amber still marks warnings.  The colour
  variables and classes are named for their role (`--accent`, `--second`,
  `c-accent`, `c-second`) instead of their old colour.  Both CSP hashes in
  `h5bp/anubis/locations.conf` follow.

### Local fork changes (December 15, 2026, 1.7.26)

For ubuntu-setup-script 1.22.70.

* **The Anubis dashboard shows every metric.**  A new "All metrics"
  section lists each family Anubis reports (its help text, type, total
  and every series with its labels), with a filter; histograms are
  grouped under their name.  The header adds the Anubis version (from a
  `*_build_info` metric when present) and its uptime.  The two CSP
  hashes in `h5bp/anubis/locations.conf` follow the new style and script.
* **One palette.**  The dashboard takes the colours of the challenge page
  and of nginx's error pages (ubuntu-setup-script 1.22.70): red `#C0392B`
  (`#E05A4B` in dark mode), charcoal `#1E1E1E`, off-white `#F8F9FA`,
  slate `#4A5568` / `#2C3E50`.  Amber still marks warnings.
* **The CDN canonical link keeps a safe URI only.**  `sample_proxy.conf`
  sent `Link: <$cdn_origin$request_uri>; rel="canonical"` with the
  request line as sent, so a crafted URL could put `>`, `,` or `;` into
  the header and add links of its own.  The new
  `http.d/cdn_canonical.conf` maps `$request_uri` to
  `$cdn_canonical_uri`, empty unless every byte is a letter, a digit or
  one of `/._~%!$&'()*+=:@?-` (no `<>`, `,`, `;`, quotes or spaces); the
  template uses it.  setup.sh rewrites
  the line in existing CDN vhosts.
* **`_xfRoute` skips the XenForo guest cache.**  A request that names its
  route in `?_xfRoute=` (or `&_xfRoute=`) is rendered by PHP like the
  other routed URLs instead of being served or stored as a guest page
  (`$xf_nocache_uri`, `http.d/fastcgi_cache.conf`).

### Local fork changes (December 12, 2026, 1.7.25)

For ubuntu-setup-script 1.22.69.

* **The Anubis dashboard is safe from CDN rewriting.**  Cloudflare's
  Rocket Loader renamed the page's script type and added its own loader,
  which the page's CSP blocks, so the page never ran.  The script is now
  `data-cfasync="false"` (its CSP hash is unchanged) and
  `h5bp/anubis/metrics-common.conf` sends `Cache-Control: no-store,
  no-transform`.

### Local fork changes (December 12, 2026, 1.7.24)

For ubuntu-setup-script 1.22.68.

* **`/setup-anubis-metrics` is a dashboard now, not raw counters.**  The
  URL serves `h5bp/anubis/metrics-ui.html`, one self-contained page in the
  style of a server monitor (light and dark): totals with per-minute
  rates, the solve rate, Anubis's memory against its limit, charts of
  challenges issued and solved, gate decisions, CPU, memory and goroutines
  over the time the page is open (kept across reloads), the time-to-solve
  histogram with median and 90th percentile, and the decisions by rule.
  It reads the counters from `/setup-anubis-metrics/data`, the location
  that now proxies to Anubis's socket; raw counters are no longer offered
  as a page.  Both locations share `h5bp/anubis/metrics-common.conf` (the
  login, GET only, the limit, not logged, `no-store`, `X-Accel-Expires 0`,
  the security headers).  The page loads nothing from anywhere else and
  puts every value in as text; its Content-Security-Policy allows only
  its own inline style and script, pinned by SHA-256, and fetches to the
  same site.  Refreshes every 10 s (5 s to 1 min, or paused) and stops
  while the tab is hidden.

### Local fork changes (December 11, 2026, 1.7.23)

For ubuntu-setup-script 1.22.67.

* **`/setup-anubis-metrics`: Anubis's Prometheus metrics in a browser.**
  `h5bp/anubis/locations.conf` (so every site with the Anubis gate enabled)
  adds `location = /setup-anubis-metrics`.  It proxies to Anubis's metrics
  socket `/run/anubis/metrics.sock` (ubuntu-setup-script 1.22.67 starts it)
  behind basic auth (`htpasswd/anubis-metrics`, written by setup.sh; the
  password stays in a root-only file outside the tree).  GET/HEAD only
  (`limit_except`), not access-logged, `Cache-Control: no-store` and
  `noindex`, never cached (`proxy_cache off`; `$xf_nocache_uri` lists it, so
  the XenForo proxy cache in front skips it; `X-Accel-Expires: 0` keeps a
  proxy on an older tree from storing it too), never challenged (an exact
  location, outside the PHP gate).  It shares the `limit_req_health` zone
  of `/setup-health.php`: 60 a minute per address after a burst of 30.  The
  credentials and cookies of the request are not passed to Anubis.  Without
  the metrics socket (an older setup.sh) the page answers 502.

### Local fork changes (December 11, 2026, 1.7.22)

For ubuntu-setup-script 1.22.66.

* **`/setup-health.php`, an uptime-monitor endpoint.**  `h5bp/php_xf.conf`,
  `php_wp.conf`, `php_chev_cache.conf` and `php_flarum.conf` add
  `location = /setup-health.php` (body in `h5bp/setup-health/location.conf`).
  It is not in `php_chev.conf` or `php.conf`, which may sit inside another
  location, so a Chevereto site on `php_chev.conf` (guest uploads) and plain
  PHP sites have none unless it is added by hand.  It runs
  `h5bp/setup-health/health.php` from this tree, not a file of the site:
  200 `setup-health: OK` when PHP-FPM runs, the site's database answers
  `SELECT 1` with the site's own credentials (XenForo `src/config.php`,
  WordPress `wp-config.php` defines read with PHP's tokenizer, Chevereto
  `app/env.php` or `app/settings.php`, Flarum `config.php`), and Valkey
  answers PING where setup.sh installed it (a missing socket then counts as
  down); 503 `setup-health: FAIL` naming the failed check, never a host or
  error text.  A check that cannot run reports `skip` (also when a DB_*
  constant is not a plain string).  `fastcgi_cache off`,
  `Cache-Control: no-store`, and `$xf_nocache_uri` now lists it, so the
  XenForo proxy cache never stores it; the Anubis gate never sees it (an
  exact location).  GET/HEAD only, not access-logged, and limited per
  address by a new zone, `limit_req_health` (60 a minute after a burst of
  30, `http.d/limit_req.conf`).
* **403/404 limiter comment:** PHP's own 404s are never counted;
  ubuntu-setup-script 1.22.66's nginx build answers them with its neutral
  page past the limiter's `error_page 404`.

### Local fork changes (December 11, 2026, 1.7.21)

For ubuntu-setup-script 1.22.64.

* **Anubis: a CDN probe.**  `/.within.website/x/cmd/anubis/api/uss-cdn-probe`
  (`h5bp/anubis/locations.conf`, only while the gate is on) answers like a
  solved challenge: 302, `Cache-Control: no-store`, a 60-second cookie
  scoped to its own path, and an `X-Uss-Cdn-Probe` marker.  Anubis is not
  asked.  setup.sh fetches it through each gated site's public name: the
  marker without the cookie means a CDN in front drops the pass cookie.
  Found on a live forum: a Cloudflare cache rule that ignored `no-store`
  stored the pass 302 and stripped its `Set-Cookie`, so every visitor
  looped on the challenge.  CI checks the probe's headers.

### Local fork changes (December 11, 2026, 1.7.20)

For ubuntu-setup-script 1.22.63.

* **Anubis: the challenge on the first uncached page, no counter.**  The
  per-address counter (`anubis_page`, 4 uncached PHP pages a minute, the
  5th challenged) is gone.  A request without a pass cookie that reaches
  PHP now gets the challenge at once, on XenForo, WordPress, Chevereto and
  generic PHP alike: the same rule per app, `$anubis_challenge_<app>` in
  `h5bp/anubis/available/http.conf`, read by every `*_page_limit.conf` and
  every `@*_guest_cache_limited` location.  Guest-cache hits and static
  files still never see Anubis.
  An expired guest-cache entry is served as is (STALE) to a visitor the
  gate would challenge, through one more cache-only lookup
  (`@*_guest_cache_stale`, never PHP); the challenge comes only when there
  is no entry at all.  Pass holders, loopback and crawlers refresh it as
  before.  Without this every expired page challenged cookie-less guests.
  - Never challenged: loopback, verified search-engine crawlers,
    `/job.php`; credential POSTs (`limit_req_login` still answers 429 over
    its limit, for pass holders too; a pass cookie is not checked on them,
    so an invalid one cannot drop a login form); and each app's own
    resources, which a page embeds, a feed reader polls or a payment
    provider calls.  XenForo: attachments, XFMG full media, RSS feeds
    (forums, featured, search forums, XFMG albums and categories),
    `oembed.php`, `embed.php`, the service worker's `sw/cache.json` and
    `sw/offline`, `payment_callback.php`.  WordPress: feeds and their types,
    core and SEO-plugin sitemaps, post embeds, WooCommerce `wc-api`.
    Chevereto: `/oembed/`.  Every app, generic PHP included: `robots.txt`,
    `favicon.ico` and `/.well-known/` when PHP answers them (WordPress
    generates robots.txt).  A query that overrides the
    route (`_xfRoute`, a `%` in a parameter name) is never a resource, and
    one app's routes never open another app's pages.
  - Limited instead of challenged, without a pass cookie: AJAX
    (`X-Requested-With: XMLHttpRequest`, exact and case-sensitive) and API
    reads (`/api/`, `/rest/vN/`, `/wp-json/`, `?rest_route=`,
    `admin-ajax.php`, `wc-ajax`, CORS preflights): `anubis_aux`, 30 a
    minute after a burst of 60 per address; POST, PUT, PATCH and DELETE
    (forms, uploads, AJAX writes): `anubis_post`, 60 a minute after 200.
    A challenge in their place would lose the request, and a guest who only
    read cached pages has no pass cookie.  Over the limit, the challenge.
  - With Anubis down, the fail-open locations now refuse (429) a request a
    limit already rejected: nginx runs limit_req once per request, so such a
    request used to pass `anubis_open` unchecked.
  - CI checks every include, cache location (the stale lookups too), gate
    and fail-open location for the rule.

### Local fork changes (December 11, 2026, 1.7.19)

For ubuntu-setup-script 1.22.62.

* **Migration leftovers removed.**  Every live host runs ubuntu-setup-script
  1.22.61, and none still has a vhost that includes `h5bp/tls/http3.conf`,
  so the empty stub kept for such vhosts since 1.7.7 is gone.  The
  `# setup.sh: static asset cache` marker in `h5bp/xf2.conf` existed only to
  stop the old `tune_xf_static_assets` rewrite, which 1.22.62 removes.  A
  vhost that a third-party server still carries with the http3 include is
  cleaned by `setup.sh --nginx`/`--optimize` before `nginx -t`, as before.

### Local fork changes (December 10, 2026, 1.7.18)

For ubuntu-setup-script 1.22.61.

* **`http.d/cloudflare_ranges_conf`: the Cloudflare ranges on their own.**
  nginx's `set_real_ip_from` list does not merge across levels, so a server
  block that trusts its own front proxy (`set_real_ip_from <proxy>;`) drops
  the http-level Cloudflare list.  When Cloudflare also reaches that origin
  directly, its visitors arrive as a Cloudflare address: one limit_req
  bucket and one challenge-gate client for everyone behind an edge.
  `scripts/cloudflare.sh` now writes the same ranges, without
  `real_ip_header`, to `http.d/cloudflare_ranges_conf` (no `.conf` suffix,
  so the `http.d/*.conf` glob does not load it twice) for such a block to
  `include`.  Both files are backed up, installed together and restored
  together when `nginx -t` fails; a first run that fails leaves neither.

### Local fork changes (December 10, 2026, 1.7.17)

For ubuntu-setup-script 1.22.60.

* **A local TLS terminator on IPv6 loopback is trusted.**  nginx writes
  `$realip_remote_addr` as `::1`, never `[::1]`, so the bracketed keys in
  `http.d/https_map.conf` never matched: a terminator or tunnel connecting
  over `::1` got `$app_https` empty (PHP saw HTTP: redirect loops, http://
  links, cookies without Secure) and `$trusted_forwarder` 0 (its
  X-Forwarded-For, X-Real-IP and CF-Connecting-IP replaced by `::1`).  The
  keys are now `"::1:https"` and `"::1"`, and the comments say IPv6 peers in
  `custom.d` are written without brackets.
* **The XenForo front-proxy cache matches the origin's guest cache.**
  `h5bp/xf_proxy_pass.conf` adds `proxy_cache_background_update on` (one
  request refreshes an expired page while the others get the stale copy,
  instead of a full origin round trip at every 5-minute boundary),
  `proxy_cache_min_uses 2` (a one-shot URL cannot evict the hot set), keys
  on `$cache_request_uri` (utm_*, fbclid, gclid ... share the clean entry;
  a URI without them gives the same key as before, so stored entries stay
  valid) and adds `$cache_uri_tracking` to `proxy_no_cache`.  No template
  includes the file; it serves operator-written front-proxy vhosts.
* **Chevereto: only `index.php` reads the guest cache.**  The regex PHP
  location of `h5bp/php_chev_cache.conf` handed every cookie-less GET to
  `@chev_guest_cache`, so a callback or a script dropped next to
  `index.php` was stored for an hour and replayed (the rule XenForo got in
  1.22.41 and WordPress in 1.7.16).  With Anubis on,
  `chev_page_limit.conf` now tests `$chev_anubis_cacheable` (new map in
  `h5bp/anubis/available/http.conf`, keyed on `$uri`), so only
  `/index.php` takes the cache lookup and any other script is counted at
  once.
* **Session tickets on, in `h5bp/tls/session_tickets.conf`.**  AWS-LC (the
  TLS library of the 1.22 build) resumes TLS 1.2 sessions from the shared
  `ssl_session_cache` but no TLS 1.3 session, so with tickets off every TLS
  1.3 reconnect paid a full handshake.  New-connection throughput with
  tickets on: +45 % (RSA-2048) / +15 % (ECDSA P-256) on the Xeon E-2236
  test host, +28 % (ECDSA) on the AMD EPYC 7401P host.  The old reason for
  off ("ticket keys are never rotated") has been wrong since nginx 1.23.2,
  which rotates them in the shared zone; no static `ssl_session_ticket_key`
  (it would stop the rotation) and no 0-RTT, both enforced by
  `scripts/ci-guards.sh`.  `h5bp/tls/ssl_engine.conf` includes the file, so
  an A/B swaps one line.
* **Fewer regular expressions per request, same results.**  nginx checks
  a map's exact strings first (one hash lookup) and then its regexes one
  PCRE call at a time, so an input that matches none (the common case)
  paid for every entry:
  * The response-header maps in `nginx.conf` (`$cache_control`,
    `$x_frame_options`, `$content_security_policy`, `$permissions_policy`,
    `$referrer_policy`, `$coop_policy`, `$corp_policy`, `$cors`) and
    `$expires` (`h5bp/web_performance/cache_expiration.conf`) start with
    exact entries for `text/html; charset=utf-8`, `text/html`, `text/css`,
    `text/javascript`, `image/webp`, `image/png`, `image/jpeg` and
    `font/woff2`, each holding the value the regex list gives (exact keys
    are case-insensitive and every regex there is `~*`).  A cached
    XenForo page ran 18 PCRE calls for its headers and now runs none.
  * `$req_encoded_path` (every guest-cache hit) is one pattern instead of
    two, and `$xf_guest_cookie` one instead of five; `$chev_guest_cookie`,
    `$flarum_guest_cookie` and `$wp_cache_bypass_cookie` join their
    percent-name test into the name test (one call instead of two for a
    visitor with any cookie).  Each joined pattern is the alternation of
    the old ones, all with the value 1.
  * `$guest_cache_enc` gets exact entries for `gzip, br` and `br, gzip`
    (Cloudflare's origin requests), which the regex already mapped to
    gzip.
  No cache key changed.  Whole-tree A/B against 1.7.16 (ubuntu-setup-script
  1.22.60 audit): cached guest home +6.3 % and cached guest thread +4.5 %
  on the AMD EPYC 7401P host, ranges apart; -0.7 to +0.6 % (noise) on the
  Xeon E-2236 test host; uncached tiers and Anubis within noise.
* CI guards (`scripts/ci-guards.sh`, section 8) check each change: no
  bracketed key in a map on `$realip_remote_addr`; the front-proxy cache
  directives, key and `proxy_no_cache` list (every request-side variable of
  `@xf_guest_cache`); no guest-cache hand-off in Chevereto's regex PHP
  location and the `$uri`-keyed Anubis map; the tickets include; one regex
  entry in each joined map; and every exact Content-Type entry recomputed
  from its map's regex list.  Each guard fails on 1.7.16.

### Local fork changes (December 10, 2026, 1.7.16)

For ubuntu-setup-script 1.22.58.

* **WordPress: only `index.php` reads the guest cache.**  The server-level
  `fastcgi_cache` of `h5bp/php_wp.conf` also applied in the regex PHP
  location, so a guest response of `wp-login.php`, `wp-cron.php` or a
  plugin's PHP endpoint could be stored and replayed.  That location sets
  `fastcgi_cache off`; `$wp_anubis_cacheable`
  (`h5bp/anubis/available/http.conf`) keys on `$uri`, so only
  `/index.php` takes the cache lookup ahead of the Anubis counter.
* **Every server-level header set carries the SVG sandbox.**  The six
  `h5bp/basic*.conf` files include `h5bp/security/svg-sandbox.conf`
  (`$svg_sandbox_csp` is empty for every other type), so an SVG served by
  a location without its own `add_header` (WordPress and Flarum uploads,
  generic PHP sites) answers `Content-Security-Policy: default-src 'none';
  style-src 'unsafe-inline'; img-src data:; sandbox` instead of running
  script on the site's origin.
* **Flarum: a response that sets the remember-me cookie is never
  stored.**  `http.d/fastcgi_cache_flarum.conf` adds
  `$flarum_upstream_login` (from `$upstream_http_set_cookie`), and
  `h5bp/php_flarum.conf` adds it to `fastcgi_no_cache`, so a page rendered
  on the auto-login request cannot be cached for guests.
* CI guards (`scripts/ci-guards.sh`) check all three; each guard fails on
  1.7.15.
* Measured on the Xeon E-2236 test host with ubuntu-setup-script 1.22.58
  (loopback `wrk`, 3 rounds, arm order rotated, clock pinned): no tier
  slower beyond the spread; details in ubuntu-setup-script's CHANGELOG.

### Local fork changes (December 9, 2026, 1.7.15)

For ubuntu-setup-script 1.22.57.

* **XenForo searches sent as a GET are rate-limited.**  `/search/search`
  with a query string, `/search/member` and `/search/N/older` ran a search
  on every request with no limit; only the POST form shared the credential
  limiter.  `http.d/limit_req.conf` adds `limit_req_search` (20 a minute,
  keyed on `$limit_req_login_key`: loopback exempt, IPv6 per /64), and
  `h5bp/xf2.conf` applies it with `burst=10 nodelay` in three locations
  nested in a new `location /search/` (same `try_files` as the root).
  Result pages (`/search/N/`) stay unlimited.  CI guards check the zone
  and the three locations.
* **`src/` and `internal_data/` stay private when XenForo is installed
  below the document root.**  Tier 2 of `h5bp/location/security_xf.conf`
  matched them at the root only, so `/forum/src/vendor/composer/installed.json`
  or `/forum/internal_data/attachments/...` were served as static files.
  The alternation now denies `/src/(XF|addons|vendor)/` and
  `/internal_data/` at any depth (files only); `src/` is matched by those
  three directories so an add-on's `js/.../src/x.js` is still served.  CI
  guards check the new alternation.
* Measured on the Xeon E-2236 test host (loopback `wrk`, 3 rounds, arm
  order rotated, clock pinned): no tier slower beyond the spread (cached
  guest home -0.7 %, cached thread +3.0 %, uncached and member tiers -0.3
  to +0.4 %, CPU per request equal); details in ubuntu-setup-script's
  CHANGELOG (1.22.57).

### Local fork changes (December 8, 2026, 1.7.14)

For ubuntu-setup-script 1.22.56.

* **The Anubis gate covers WordPress, Chevereto and generic PHP sites**
  (operator request).  Before, only XenForo's PHP locations counted; now
  every uncached PHP request of `h5bp/php_wp.conf`, `h5bp/php_chev.conf`,
  `h5bp/php_chev_cache.conf` and `h5bp/php.conf` (Polr, Shlink, SFS,
  Lychee, a basic PHP site) counts 4 a minute per address too.  Flarum is
  not gated.
  * Each PHP location includes a counter
    (`h5bp/anubis/enabled/{wp,chev,chev_plain,php}_page_limit*.conf`,
    empty while the gate is off).  It raises one internal status per
    application (441-447); `h5bp/anubis/available/server.conf` maps them
    at the server level to the gates.  That file is included by
    `h5bp/basic.conf` and `h5bp/basic_headers.conf`, so `php.conf` and
    `php_chev.conf` stay nestable (nginx allows no named location inside
    a location).  XenForo keeps its own gate (`xf_server.conf`; the
    `basic_xf*.conf` files do not include `server.conf`).
  * WordPress and Chevereto guests the cache may answer take a cache-only
    lookup first, as on XenForo: a HIT is never counted, a MISS is.  The
    Chevereto copies repeat `@chev_guest_cache` and the WordPress lookup
    repeats `h5bp/php_wp_handler.conf`; CI fails when they drift apart.
  * `wp-cron.php` is never counted or sent to the gate (its loopback-only
    `allow`/`deny` would not run in a named location).
  * The generic handler moved to `h5bp/php_handler.conf` and the plain
    Chevereto handler to `h5bp/php_chev_plain_handler.conf` (unchanged
    directives), so the gates can include them.
  * `http.conf`: `$wp_anubis_cacheable` from `$skip_cache`.

### Local fork changes (December 8, 2026, 1.7.13)

For ubuntu-setup-script 1.22.55.

* **403 and 404 answers are limited at the credential rate** (operator
  request).  `limit_req_403` and `limit_req_404` (`http.d/limit_req.conf`,
  `h5bp/errors/limit_req_errors.conf`) now allow 20 a minute per address
  after a burst of 10, like `limit_req_login`; each keeps its own bucket,
  so a scanner's misses never spend a visitor's login attempts.  Before:
  403 at 30 a minute after 20, 404 at 2 a second after 120.  A page that
  references more than about 10 missing images or avatars now gets 429
  for the rest; PHP's own 404 pages are still not counted.
* **The USS Accelerator token route is limited at the same rate** (operator
  request).  `uss_acc_rt_token` (per session, was 6 a minute) and
  `uss_acc_rt_addr` (per address, was 60 a minute after 60) are now 20 a
  minute after a burst of 10 each (`http.d/xf_centrifugo.conf`,
  `h5bp/location/xf_uss_token.conf`).  No template includes the route
  limit, so only a board that added the include by hand changes; members
  sharing one office or CGNAT address now share 20 token requests a
  minute, and the add-on backs off on 429.

### Local fork changes (December 8, 2026, 1.7.12)

For ubuntu-setup-script 1.22.53.

* **Client-address headers are nginx's verdict, never the sender's.**  A
  request that reached the origin (or a proxy in front of it) directly
  carried whatever `CF-Connecting-IP` its sender wrote, and PHP plugins or
  an origin's `real_ip_header` that trust it believed it.  PHP and every
  proxied backend now get `$php_cf_connecting_ip`
  (`http.d/https_map.conf`): a trusted forwarder's header passes, anyone
  else is `$remote_addr`.  `True-Client-IP`, `Client-IP` and
  `X-Cluster-Client-IP` have no consumer here and are blanked
  (`snippets/fastcgi-php-common.conf` and the seven proxy snippets).  CI
  guard: the FastCGI snippet and every file that sets `X-Real-IP` set all
  four.
* **Pingvin: `location = /5xx.html`** (`conf.d/templates/sample_pingvin.conf`).
  The prefix location on a file alias also matched `/5xx.html.bak` and
  other names that start the same way.
* **`/proxy.php` and the other cached PHP helpers never store a 403**
  (`fastcgi_cache_valid 403 0s` in `h5bp/php_xf_proxy.conf`), as on the
  page path: a permission or flood answer is for one visitor.

### Local fork changes (December 8, 2026, 1.7.11)

For ubuntu-setup-script 1.22.52.

* **The Anubis gate fails open with a limit.**  A request with any
  `uss_pass-auth` value skips the page counter and goes to the check, and
  when Anubis was down or slower than 2 s the page was served without any
  limit (`@anubis_open_xf`), so a junk cookie made the gate a no-op.  The
  fail-open locations (`@anubis_open_xf` and the new
  `@anubis_open_xf_cache`, which the cache path's 500 now reaches) count
  against `anubis_open`: 2 a second after a burst of 30 per address, then
  429.  `/.within.website/` (challenge pages, pass-challenge, static
  assets) counts against `anubis_api` (5 a second after 20), and the check
  location is `internal`: it answers only the `auth_request` subrequest,
  404 from outside.  CI guards: every gate's `error_page 500` target holds
  the `anubis_open` limit; `locations.conf` holds the `anubis_api` limit.
* **`/proxy.php`, `/css.php`, `/sitemap.php` and `/webmanifest.php` get the
  page cache's cookie rules** (`h5bp/php_xf_proxy.conf`).  PHP received
  the full Cookie header while the answer could be stored for every guest,
  so a guest's `xf_csrf` could reach a shared entry.  A guest whose answer
  may be stored now sends PHP only the key cookies
  (`$xf_proxy_php_cookie`, `http.d/fastcgi_cache.conf`); an unlisted
  cookie bypasses the cache as for pages, and a response that sets a
  session is never stored.  CI guard.
* **PHP file names in another letter case are denied**
  (`h5bp/location/security_php_case.conf`, folded into the XenForo deny
  regex).  `/x.PHP` or `/Config.Php` missed the lower-case PHP locations
  and was sent as source text.
* **SVG files get a sandbox Content-Security-Policy**
  (`http.d/svg_sandbox.conf`, `h5bp/security/svg-sandbox.conf`) in the
  XenForo `data/`, `js/` and `styles/` locations and Chevereto's
  `images/`.  An SVG with `<script>` opened directly ran on the site's
  origin; as an image it never runs scripts, so embedding pages see no
  change.  A hash map on the response type, no regex on the path.
* **The Centrifugo token route is limited per address too**
  (`uss_acc_rt_addr`, 60 a minute after 60).  Its key was the
  `xf_session` cookie, which a client can invent anew on every request.

Measured on the Xeon E-2236 test host (loopback wrk, clock pinned at 3.6
GHz): the cached and uncached tiers are within noise of 1.7.10 (see
ubuntu-setup-script `tests/stress-site/RESULTS.md`).  An ablation of every
map, regex location and `try_files` step on the cached path found none
costing more than the run-to-run spread, and a guest-cache HIT is served
as fast as a static file of the same size.

### Local fork changes (December 8, 2026, 1.7.10)

For ubuntu-setup-script 1.22.51.

* **Optional Anubis challenge for uncached XenForo PHP pages
  (`h5bp/anubis/`).**  Off unless setup.sh copies `available/` into
  `enabled/` (`--nginx anubis=on`, `--optimize anubis=on`); `nginx.conf`
  includes `enabled/http*.conf`, `h5bp/php_xf.conf` includes
  `enabled/xf_server*.conf` (before its `error_page 418`) and
  `enabled/xf_page_limit*.conf` in both PHP locations.  Empty, the tree
  serves exactly as 1.7.9.
  * Every uncached PHP request counts against `anubis_page` (4 a minute:
    one plus a burst of 3, keyed like the credential zone: IPv6 per /64,
    loopback exempt).  The 5th answers the internal status 449 and the
    gate serves Anubis's challenge in place of the page (429, no-store).
  * Guest-cache hits never count: `@xf_guest_cache_lookup` looks the page
    up with a cache-only upstream (`anubis_cache_only`, its one server
    marked `down`), so a hit is served there and a miss moves on to the
    counted `@xf_guest_cache_limited` (`fastcgi_cache_min_uses 3` in the
    later locations: the lookup already counted one use).
  * The pass cookie `uss_pass-auth` (signed by Anubis, bound to the
    address, an IPv6 client's /64, 7 days) is tested in the rewrite phase, before any counter:
    its requests go to the gate, where `auth_request` has Anubis verify
    it.  nginx runs `limit_req` once per request, so the gate's own
    credential limit still counts a pass holder's login POSTs.
  * Exempt: static files, WebSockets, `/job.php`, `/.within.website/`,
    loopback and the crawler ranges in `h5bp/anubis/seo-bots.geo` (written
    daily by setup.sh from the engines' published lists).  A missing
    `.php` file is answered 404 before the counter, so it meets only the
    404 limiter, as with the gate off.
  * Anubis unreachable or failing: the check answers 500 and the page is
    served (fail open, 2 s proxy timeouts).
  * Anubis's "valid" verdict is kept 5 minutes per cookie value and
    address (`proxy_cache anubis_pass`, `/home/anubis_cache`, 4 MB zone,
    about 8,000 verdicts per MB); a refusal is never stored and a request
    without the cookie never looks the cache up.  Measured on the Xeon
    E-2236 test host: the check answers 28k/s from Anubis and 111k/s from
    the cache, and a pass holder's uncached pages no longer trail the
    gate-off rate (3 % fewer at PHP saturation without it).
* **The gate's chain needs `recursive_error_pages on` where it starts.**
  nginx latches `r->error_page` after an `error_page` taken from a location
  where it is off, and every later location then ignores its own list; the
  counted PHP locations (`xf_page_limit.conf`) set it, and the 403/404
  limiter's named locations (`h5bp/errors/limit_req_errors.conf`) now set
  an `error_page` list of their own (status 599) so their answer stays
  final instead of re-entering the location.  Without the gate both behave
  as before.
* **The `auth_request` check asks with GET and no body.**  The subrequest
  inherits the page's method and `Content-Length`; Anubis waited for a POST
  body that never came, the check timed out and the gate failed open for
  every POST.  `location = /.within.website/x/cmd/anubis/api/check` sets
  `proxy_method GET`, `proxy_pass_request_body off` and an empty
  `Content-Length`.
* **`variables_hash_max_size 4096`** (was 2048, an upper bound: nginx still
  sizes the hash to the smallest that fits).  The gate's maps took a
  XenForo host past 2048 and nginx warned at every start and reload.
* `uss_pass-` joins the page-neutral cookie prefixes of
  `$guest_cookie_unlisted` (`http.d/fastcgi_cache.conf`): a pass holder
  still gets cached guest pages.
* CI: `scripts/ci-guards.sh` guard 6 keeps the three cache locations of the
  gate identical to `@xf_guest_cache`, the http-level directives in
  `available/http.conf`, nothing under `enabled/` or a crawler list in the
  tree, the check location's GET/no-body lines and `recursive_error_pages
  on` in the counted locations.  `scripts/ci-config-test.sh` runs `nginx
  -t` with the gate enabled (when the binary has `auth_request`) and fails
  on a hash-size warning.

### Local fork changes (December 8, 2026, 1.7.9)

For ubuntu-setup-script 1.22.50.

* **XenForo guest cache: the page no longer carries one visitor's CSRF
  token.**  `@xf_guest_cache` passed the visitor's whole Cookie header to
  PHP, so the stored page held a token derived from the first guest's
  `xf_csrf` cookie.  PHP now receives only the cookies the key carries
  (`xf_style_id`, `xf_style_variation`, `xf_language_id`; maps
  `$xf_php_cookie_*` in `http.d/fastcgi_cache.conf`).
* **HEAD and GET share one cache entry; a HEAD never stores an empty
  page.**  The cached FastCGI locations (`php_xf.conf`,
  `php_xf_proxy.conf`) send `REQUEST_METHOD GET` for a HEAD
  (`$guest_cache_php_method`), and the XenForo FastCGI and proxy keys no
  longer carry `$request_method`.  `xf_proxy_pass.conf` documents that
  `proxy_cache_convert_head` must stay on.  `scripts/ci-guards.sh` guard 5
  fails a method-less key without the override and an `@xf_guest_cache`
  without the cookie line.
* **Archives are denied at any depth on XenForo** (`security_xf.conf`):
  `.zip`, `.tar`, `.tgz`, `.7z`, `.rar`, `.wpress` and `.tar.gz/.bz2/.xz/
  .zst`.
* **403 and 404 answers are rate-limited per address.**
  `h5bp/errors/limit_req_errors.conf` (included from every
  `h5bp/basic*.conf`) sends each 403 and 404 nginx itself produces
  through `@limit_req_403` / `@limit_req_404`, zones `limit_req_403`
  (30r/m, burst 20) and `limit_req_404` (2r/s, burst 120) in
  `http.d/limit_req.conf`, keyed like the credential zone (IPv6 per /64,
  loopback exempt); past the limit the answer is 429.  PHP's own error
  pages are not affected (`fastcgi_intercept_errors off`).  The named
  locations answer with `deny all` and `try_files ... =404`, not `return`:
  `error_page = @name` re-enters at the rewrite phase, so a `return` would
  answer before `limit_req` ran.
* `conf.d/templates/example.com.conf` comments out the `custom_errors`
  include: its `error_page 403/404` lines came first and would have
  bypassed the limiter.


### Local fork changes (December 2, 2026, 1.7.8)

For ubuntu-setup-script 1.22.48.

* **Centrifugo WebSocket for the USS Accelerator add-on.**
  ubuntu-setup-script 1.22.48 adds `setup.sh --centrifugo`, a Centrifugo v6
  server on loopback 8000 for the add-on's realtime feature.
  * `http.d/xf_centrifugo.conf` defines `upstream xf_centrifugo` (one
    server, `127.0.0.1:8000`, no keepalive: every request is an upgraded
    tunnel).  It is always present, so a vhost that includes the location
    passes `nginx -t` before Centrifugo is installed.
  * `h5bp/location/xf_centrifugo.conf` is one exact location,
    `/connection/websocket`, GET only, no access log.  SSE, uni-directional
    transports, `/api`, `/health` and `/emulation` fall through to
    XenForo's 404; the HTTP API is never reachable from outside.
    `setup.sh --centrifugo` inserts the include into the forum's server
    block between `# BEGIN/END setup.sh centrifugo` markers; the XenForo
    template carries it commented out.
  * `h5bp/proxy_ws_lean.conf` is `h5bp/proxy_ws.conf` with an 8k tunnel
    buffer instead of 128k, and without the `proxy_buffers` and
    `proxy_busy_buffers_size` lines (unused with buffering off).  An
    upgraded connection keeps one such buffer in each direction for its
    whole life, so 128k booked about 256 KB of nginx memory per member
    socket.  The buffer only chunks the stream; it does not limit the
    message size.  The headers are the same, so the location adds none (a
    duplicate Host breaks the handshake).
  * `h5bp/location/xf_uss_token.conf` limits `POST /uss-acc/realtime-token/`
    to 6 a minute per member session after a burst of 10
    (`uss_acc_rt_token` zone, keyed on the `xf_session` cookie, the client
    address without one).  It is shipped but not included by any template:
    the cookie name depends on each board's prefix.
  * `scripts/ci-guards.sh` fails on a duplicate upstream, map/geo variable
    or `limit_req` zone in the http context, on an upstream
    `xf_centrifugo` other than loopback 8000, on any `/connection` location
    other than the exact one, on a `proxy_pass` to Centrifugo from anywhere
    else or with a URI, on anything naming loopback 8000/8001 directly, on
    `proxy_set_header` in the Centrifugo location, on
    `h5bp/proxy_ws_lean.conf` drifting from `h5bp/proxy_ws.conf`, and on
    an active include of `xf_uss_token.conf`.
    `scripts/ci-config-test.sh` switches both commented includes on in the
    rendered XenForo template, so `nginx -t` parses them.
* **Front-proxy guest cache: AJAX never stored or served** (`h5bp/xf_proxy_pass.conf`).
  `$xf_xhr` joins `proxy_no_cache` and `proxy_cache_bypass`, as on the
  FastCGI path: the cache key has no header in it, so an XHR fragment
  (X-Requested-With) could otherwise be stored under the page URL and
  served to guests.
* **`resolver 127.0.0.53;` only** (`nginx.conf`).  nginx does not fail over
  between listed resolvers, it sends each query to the next in turn, so the
  public 1.1.1.1 and 8.8.8.8 that followed the systemd-resolved stub took
  two of every three lookups past it (split DNS and /etc/hosts included).
  No `valid=1d`: the records' own TTLs apply.

### Local fork changes (December 2, 2026, 1.7.7)

For ubuntu-setup-script 1.22.47.

* **HTTP/3 (QUIC) removed.**  ubuntu-setup-script 1.22.47 builds nginx
  without the HTTP/3 module: every origin sits behind Cloudflare, which
  reaches origins over TCP only and serves HTTP/3 to visitors itself, so
  the QUIC listeners only answered probes on UDP 443.
  * `conf.d/1.https.default.conf` has no `listen ... quic` lines; unknown
    or missing SNI is still refused on TCP 443.
  * No template includes `h5bp/tls/http3.conf` any more.  The file stays as
    an empty, comment-only stub, so a deployed vhost that still includes it
    passes `nginx -t`; `setup.sh --nginx` and `--optimize` remove those
    includes, and comment out an operator's own `listen ... quic`,
    `http3*`/`quic_*` and `add_header Alt-Svc` lines, before the new build
    is activated.
  * `scripts/ci-guards.sh` fails on any QUIC listen, `http3*`/`quic_*`
    directive or `Alt-Svc` header in the tree.
* **A route encoded in the query string is never cached.**  XenForo's
  default URL style routes `/index.php?%6cogin/` to the login page, but
  `$xf_nocache_uri` only knows `?login` and `$req_encoded_path` only looked
  at the path, so the guest login page was stored under that URL.
  `$req_encoded_path` now also matches a `%` in the route part of the query
  (before the first `=` or `&`); encoded parameter values (`?q=%20`) are
  unaffected.
* **XenForo: an encoded request stays on the uncached path.**
  `$xf_guest_cacheable` includes `$req_encoded_path` (as Flarum's gate
  does).  Such a request was never stored, but it went through
  `@xf_guest_cache`, which hides `Set-Cookie`, so the page lost XenForo's
  CSRF cookie.

### Local fork changes (December 2, 2026, 1.7.6)

For ubuntu-setup-script 1.22.45.

* **The Chevereto and Pingvin templates leave errors to the compiled-in
  page.**  ubuntu-setup-script 1.22.45 compiles one neutral page into nginx
  for 401, 403, 404, 500, 502, 503 and 504 (502 and 504 sent as 503, which
  Cloudflare passes through instead of showing its own page).  The two
  cosmetic `error_page` lines (Chevereto's `/images/` 404 image, Pingvin's
  `500 502 503 504 =503 /5xx.html`) are commented out, the same way
  `--nginx` and `--optimize` now comment them out in deployed vhosts.  No
  template keeps an active `error_page`; Pingvin's `/5xx.html` location stays
  for an operator who turns its line back on.

### Local fork changes (November 28, 2026, 1.7.5)

For ubuntu-setup-script 1.22.6.

* **XenForo's admin page shows the nginx version again** (operator
  request).  `fastcgi.conf` and `fastcgi_params` pass `SERVER_SOFTWARE`
  from `$fastcgi_server_software` (new `http.d/server_software.conf`):
  `nginx/<version>` on `admin.php` only, so Tools > Server environment
  report shows "Server software" (XenForo prints it only in the
  `name/version` form, which Angie's `Angie/1.12.4` matched and the bare
  `nginx` did not), and `nginx` everywhere else as before.  WordPress keeps
  detecting nginx, the value never reaches clients, and the map is only
  evaluated for requests passed to PHP.  `scripts/ci-guards.sh` checks the
  FastCGI lines and the map.

### Local fork changes (November 27, 2026, 1.7.4)

For ubuntu-setup-script 1.22.5.

* **Dynamic Brotli level 1** in `http.d/brotli_conf` (was 4): on XenForo it
  served 4.2-4.7 % more uncached req/s than level 4, with p99 equal or
  lower, for about 16 % more bytes to Cloudflare.  ubuntu-setup-script
  writes the same level, and `SETUP_BROTLI_LEVEL` overrides it.
* **XenForo search and contact submissions are rate-limited** (operator
  request).  `http.d/limit_req.conf` adds `search/search` and
  `misc/contact` to both POST route maps, in the existing login zone and
  key: 20 a minute per address after a burst of 10, IPv6 per /64, loopback
  exempt.  Only `POST /search/search` runs a query (the search form and the
  navbar quick search); result pages and every GET stay unlimited.
* **The QUIC catch-all scales across workers.**  Both `listen 443 quic`
  lines of `conf.d/1.https.default.conf` add `reuseport rcvbuf=4m
  sndbuf=4m`: one UDP socket per worker, so HTTP/3 datagrams reach the
  worker that holds the connection, and 4 MB buffers instead of 256 KB.  A
  vhost that includes `h5bp/tls/http3.conf` must not repeat socket options.
  `h5bp/tls/http3.conf` sets `quic_gso on` and notes that a server-level
  `Alt-Svc` header is dropped in locations with their own `add_header`.
  The comments now say 443/udp is open (`ufw allow 443` admits TCP and
  UDP); the catch-all refuses every handshake.
* **HTTP/3 is on by default in every vhost template** (operator request).
  Each TLS server in `conf.d/templates` includes `h5bp/tls/http3.conf`
  right after its `listen ... 443 ssl;` lines, so a site created from a
  template answers HTTP/3 and advertises it with `Alt-Svc`.  Delete the
  include line to turn it off for one vhost; ubuntu-setup-script 1.22.5
  adds the include to existing vhosts (a commented-out include keeps one
  off).  Behind Cloudflare it is idle today (Cloudflare reaches the
  origin over TCP) and ready if Cloudflare starts using it.
* **XenForo private trees match on the directory**: `location ^~ /src/` and
  `/internal_data/` plus exact matches for the bare names, so
  `/srcset-guide/` and the like reach XenForo.
* **`scripts/cloudflare.sh` cannot install a truncated list**: a minimum
  number of ranges per family, per-line syntax checks, `nginx -t` before
  the reload and the previous file restored on failure (no file left after
  a failed first run).  The generated header says the file is loaded at
  http level and must not be included in a vhost.
* Comments: the `/attachments` "higher burst" (the include only adds the
  login limiter, whose key is empty there), the keepalive note in
  `ssl_engine.conf`.
* **Unmeasured performance opt-ins removed** (operator rule: an opt-in
  that is not measured faster is deleted, not kept switched off):
  * TLS 1.3 0-RTT early data: the commented `ssl_early_data` lines and
    their notes in `h5bp/tls/policy_strict.conf` and `policy_balanced.conf`,
    and the plumbing that existed only for it (the `Early-Data` proxy header
    in the four proxy snippets and `HTTP_EARLY_DATA` in
    `snippets/fastcgi-php-common.conf`).  Origins sit behind Cloudflare,
    which never sends 0-RTT to the origin, and session tickets are off.
  * `http.d/ppa_eilander_conf` (dynamic TLS record sizing),
    `http.d/http_trim_filter_conf` (both need modules the source build does
    not compile) and `http.d/reverse_proxy_conf` (a broken duplicate of the
    working upstream keepalive example in `h5bp/proxy_pass.conf`, which
    stays) are deleted; ubuntu-setup-script 1.22.5 retires them from hosts.
  * The commented `proxy_request_buffering off` in
    `h5bp/proxy_non_php.conf` (`proxy_ws.conf` keeps its live line) and the
    FreeBSD `accept_filter` listen variants in the example templates.
  * `h5bp/tls/ocsp_stapling.conf` is a comment-only stub, so an old include
    still loads (origins use self-signed certificates behind Cloudflare
    Full mode).

### Local fork changes (November 26, 2026, 1.7.3)

* **Security: XenForo guest-cache poisoning with a zero-padded style or
  language cookie.**  XenForo casts `xf_language_id=0000002` to 2, but the
  key maps accepted only 1-6 digits, so a 7-character value fell to the
  default key: three such requests stored a language-2 (or style-2) page
  that every cookieless guest then received for the cache TTL (reproduced on
  the 1.22.2 audit host: the next guest got HIT on the poisoned entry).
  `$xf_key_style`/`$xf_key_language` now strip leading zeros (`0000002` and
  `2` share one entry), and a value with more than six significant digits
  bypasses the cache (`$xf_guest_cookie`).  Regression tests: the
  guest-cache cookie suite and ubuntu-setup-script's unit suite.
* **Security: CDN proxy cache key.**  `h5bp/proxy_cdn.conf` keyed on the
  decoded `$uri`, while `proxy_pass $cdn_origin` forwards the raw request
  line, so `/proxy.php%3Fimage=x` (a 403/404 at the origin) shared the key
  of `/proxy.php?image=x` and blanked that public URL for the error TTL (up
  to 1 h).  The key is now `$scheme|$host|$request_method|$request_uri`.
  Cached CDN objects are re-fetched once under the new key.

### Local fork changes (November 26, 2026, 1.7.2)

* **One branch.**  The nginx tree moved from the `nginx` branch to `main`
  (a fast-forward: `main` was the 1.21 Angie tree, an ancestor of `nginx`).
  The `nginx` branch is gone; the tag `nginx` freezes the 1.7.1 tree for
  ubuntu-setup-script 1.22.0/1.22.1, which download `CONFIG_REPO_REF=nginx`
  by default.  ubuntu-setup-script 1.22.2 downloads `main`.  The tag
  `angie-final` still holds the last Angie tree.  A 1.21.x setup.sh that
  downloads `main` refuses this tree (no `angie.conf`) and keeps serving
  Angie: update the setup.sh checkout first, then `--optimize` migrates it.

### Local fork changes (November 26, 2026, 1.7.1, branch `nginx`)

* **No pre-compressed content: `gzip_static` and `brotli_static` removed**
  (operator request, for ubuntu-setup-script 1.22.1).  The 1.22.1 build no
  longer compiles `--with-http_gzip_static_module` and builds only
  ngx_brotli's filter module (`--add-module=.../ngx_brotli/filter`), and
  its automatic static-file precompression job is gone.  Dynamic gzip and
  Brotli compression are unchanged.
* `http.d/brotli_conf` no longer starts with `brotli_static off;`,
  `h5bp/web_performance/compression.conf` no longer sets `gzip_static on;`,
  and the commented `#gzip_static off;` lines are gone from `h5bp/xf2.conf`
  and `conf.d/templates/sample_chev.conf`.
* `h5bp/web_performance/pre-compressed_content_gzip.conf` and
  `pre-compressed_content_brotli.conf` are now comment-only stubs: nothing
  in the tree includes them, and they stay so an operator vhost that still
  includes one keeps loading.  (ubuntu-setup-script 1.22.1 comments out a
  live `gzip_static`/`brotli_static` line in operator vhosts with its
  `# setup-nginx-build-off: ` marker instead of failing `nginx -t`.)
* `scripts/ci-guards.sh` fails on any `gzip_static` or `brotli_static`
  directive in a `.conf`/`_conf` file.  `scripts/ci-config-test.sh` still
  requires a static ngx_brotli (`--add-module=...ngx_brotli`, which the
  `.../ngx_brotli/filter` form matches); `scripts/ci-build-nginx.sh` header
  updated to the new module set.  The tree is meant to load on both a
  1.22.0 and a 1.22.1 binary.  CI checks it with `nginx -t` only on the
  1.22.0 binary for now: `scripts/uss-ref` stays at `v1.22.0` until the
  ubuntu-setup-script v1.22.1 tag exists (ci-guards accepts only a 40-hex
  SHA or a v* tag).  Until then, the ci-guards directive check is what
  covers the 1.22.1 binary.  Pin `scripts/uss-ref` to `v1.22.1` once
  that tag exists.
* Release order: push this tree to the `nginx` branch before
  ubuntu-setup-script 1.22.1 reaches any host.  An older tree would sync
  `gzip_static on;` back on every `--optimize`, and the 1.22.1 binary
  rejects it.

### Local fork changes (November 25, 2026, 1.7.0, branch `nginx`)

* **The tree for nginx built from source, for ubuntu-setup-script 1.22.0.**
  1.22 replaces Angie with nginx mainline compiled from source (binary under
  `/usr/local/lib/setup-nginx`, unit `nginx.service`, configuration in
  `/etc/nginx`) and migrates existing hosts once with `--optimize`.  This
  tree lives on the new `nginx` branch; **`main` stays the Angie tree until
  every host runs 1.22**, because 1.21.x fetches `main` and refuses a tree
  without `angie.conf`.  The last Angie tree is frozen as the tag
  `angie-final`; hosts that stay on 1.21.x should run with
  `CONFIG_REPO_REF=angie-final`.  Merging `nginx` into `main`
  afterwards is a manual operator step (README, "Branches").
* `angie.conf` is now `nginx.conf` (renamed, history kept), with
  `pid /run/nginx.pid` (the build's `--pid-path` and the unit's `PIDFile=`;
  with the old path systemd's Type=forking start would time out) and logs in
  `/var/www/logs/nginx`.  Every `/etc/angie` path in the tree, the templates
  and the h5bp includes is now `/etc/nginx`, every template's `error_log`
  goes to `/var/www/logs/nginx`, and the comments name nginx.
* **The tree ships its own `fastcgi.conf` and `fastcgi_params`.**  A source
  build installs only the binary (a `make install` over a live `/etc/nginx`
  would overwrite `nginx.conf` and `mime.types`), so nothing else provides
  them.  They are upstream's files with `SERVER_SOFTWARE nginx` and no
  version: WordPress sets `$is_nginx` from it and `got_url_rewrite()`
  depends on that (saving the permalinks under Angie's `Angie/<version>`
  value could prefix every URL with `/index.php`); the value only reaches
  PHP, and leaving the version out keeps it out of phpinfo() pages and
  error reports.  No Angie variables.  `scgi_params` and `uwsgi_params` are
  not shipped: the build leaves those modules out.  `mime.types` is
  unchanged.
* **Brotli is a static module.**  The `include /etc/angie/modules-enabled/*.conf`
  line is gone from the main file; `http.d/brotli_conf` stays plain
  directives that setup.sh renders to `http.d/brotli.conf`, with no
  `load_module` (a dynamic `.so` must match the exact binary, so a native
  rebuild after a CPU change or a version bump would fail `nginx -t`).
* Angie-only configuration removed: the `http.d/letsencrypt_conf`
  `acme_client` sample, the commented `acme`/`$acme_cert_*` lines in
  `h5bp/hostname_ssl.conf` and the README's Angie ACME section.  The 1.22
  migration moves vhosts that used Angie's ACME to the host's self-signed
  origin certificate.
* `scripts/limit_nofile.conf` (the `angie.service.d` drop-in) and
  `scripts/etc_default_nginx` are removed: the `nginx.service` unit that
  setup.sh 1.22 writes carries `LimitNOFILE=524288` and `UMask=0027` itself,
  and nothing reads `/etc/default/nginx`.
* `scripts/cloudflare.sh` writes `/etc/nginx/http.d/cloudflare.conf`, tests
  it with `/usr/local/lib/setup-nginx/sbin/nginx -t -c /etc/nginx/nginx.conf`
  (the build-root binary by absolute path: cron's PATH has no
  `/usr/local/sbin`), restores the previous list when the test fails, and
  reloads `nginx.service` only while it is running (a unit held down until a
  native rebuild finishes reads the new file when it starts).
* **CI builds the binary the fleet runs.**  `scripts/ci-build-nginx.sh`
  checks out ubuntu-setup-script at the ref in `scripts/uss-ref` (`v1.22`
  until the release is tagged) and runs its `tools/nginx-build.sh build-only`
  with `NGINX_BUILD_CI=1`: the same configure module set, static Brotli and
  the branding patch, without LTO, BOLT or `-march=native`.  The binary under
  test is the path the tool prints on its last stdout line (no guessing of
  the layout); downloaded sources are kept with `actions/cache`, keyed on the
  ubuntu-setup-script ref and the hashes of its `nginx-build.conf` and
  `tools/nginx-build.sh`.  nginx.org's package
  would have no Brotli and carry the modules the lean build leaves out, so a
  template using `ssi` or `limit_conn` would pass CI and fail on every host.
  `scripts/ci-config-test.sh` installs the tree into `/etc/nginx` (its own
  FastCGI files, Brotli as directives, the tmpfiles directories), runs
  `nginx -t` on the base tree and with all 14 templates as vhosts, then
  starts the binary on 127.0.0.1 and fails if a 404 names nginx in a header
  or the body.  It requires Brotli as `--add-module=...ngx_brotli` and
  refuses a `--add-dynamic-module` build.  `PREFIX` is canonicalised and
  must be `/etc/nginx` or a directory below `/tmp` or `$RUNNER_TEMP` (it is
  deleted and recreated), and a non-empty `/etc/nginx` is only replaced in
  CI.  `scripts/ci-guards.sh` (a job of its own) requires exactly one
  `fastcgi_param SERVER_SOFTWARE nginx;` in both FastCGI files with no
  `$nginx_version`, finds no trace of Angie outside README.md and
  CHANGELOG.md, no `load_module`/`modules-enabled`, checks the pid and log
  paths, and requires `scripts/uss-ref` to be a 40-hex commit SHA or a `v*`
  tag (the `v1.22` branch is allowed until the release).

### Local fork changes (November 25, 2026, 1.6.61)

* **The credential limiter is the only request limit left** (operator
  request: a lean configuration).  `http.d/limit_req.conf` keeps the login,
  registration and password-reset zone (20 POSTs a minute per address after
  a burst of 10, IPv6 counted per /64, loopback exempt) and drops the
  generic per-IP zones (GET 100 r/s, POST/HEAD 30 r/s) with the
  `$limit_req_whitelist` exemption list that existed only for them.
  `h5bp/limit_req/_medium.conf` and `_high.conf` now hold only the
  credential line, so every PHP location still throttles logins.  The tree
  never used `limit_conn`.  WordPress has no login throttling of its own, so
  the credential zone stays.  ubuntu-setup-script 1.21.71 stops sizing the
  removed zones, ignores `SETUP_LIMIT_REQ_EXEMPT`, and its compiled Angie now
  builds `auth_basic` in and leaves `limit_conn` out.

### Local fork changes (November 25, 2026, 1.6.60)

* **CI is back.**  The h5bp workflows tested upstream's `nginx.conf` in an
  nginx container and were deleted on 4 November with the legacy files, so
  no check had run on this tree since.  `.github/workflows/ci.yml` installs
  Angie and `angie-module-brotli` from Angie's own repository on every push
  and pull request.  It installs the tree the way ubuntu-setup-script does
  (Brotli stanza from `http.d/brotli_conf`, a self-signed default
  certificate) and runs `angie -t` twice: once on the base tree, then with
  all 14 `conf.d/templates` rendered as vhosts on their own `.example`
  hostnames and certificates.  A second job runs ShellCheck on `scripts/`
  and the paired repository's public-address check.  The test itself is
  `scripts/ci-config-test.sh`; `PREFIX=/some/dir` runs it beside a live
  `/etc/angie` without touching it.

### Local fork changes (November 24, 2026, 1.6.59)

* **Security: an encoded XenForo style/language cookie value is never
  guest-cacheable.**  PHP URL-decodes cookie values (`xf_language_id=%32`
  reaches XenForo as `2`; `+2` is cast to 2), while the cache key maps read
  Angie's raw `$cookie_*`, saw an invalid value and used the default key.  On
  the test host the third request with such a cookie was a `HIT`: the page
  XenForo rendered for language 2 (or style 2, or variation `alternate`) had
  been stored under the default key for every guest of that URL, on the origin
  and on the XenForo front proxy.  `$xf_guest_cookie` now treats a
  `xf_style_id`/`xf_language_id` value with any byte other than a digit, and a
  `xf_style_variation` value with any byte outside `[A-Za-z0-9_-]`, like a
  session cookie: bypass, never stored.  Folded or re-cased names
  (`xf.language_id`) were already unlisted.
* **Security: WordPress refuses PHP inside plugin, theme and mu-plugin
  `vendor/` and `node_modules/` trees.**  Bundled libraries are never entry
  points, and PHPUnit's `eval-stdin.php` (CVE-2017-9841) still ships inside
  plugins.  These paths reached the PHP location and ran any file that
  existed; they now answer 403 from the WordPress deny regex.
* **Security: WooCommerce and Easy Digital Downloads protected downloads are
  internal-only.**  Both plugins protect paid files with an Apache
  `.htaccess`, which Angie never reads: `/wp-content/uploads/woocommerce_uploads/`
  and `/wp-content/uploads/edd/` were served to anyone with the URL (200 on
  the test host).  `location ^~ … { internal; }` keeps the plugins'
  X-Accel-Redirect download method working.
* **Proxied backends no longer receive the client's own X-Forwarded-For.**
  `$proxy_add_x_forwarded_for` appended to whatever the client sent, so a
  backend that reads the left-most entry (Express with `trust proxy`, most
  rate limiters) could be given any address.  `$proxy_x_forwarded_for`
  extends the chain only for a trusted forwarder (`$trusted_forwarder`) and
  otherwise sends the address Angie resolved, the policy the FastCGI path
  already had.  Used by `proxy_pass.conf`, `xf_proxy_pass.conf`,
  `proxy_cdn.conf`, `proxy_non_php.conf` and `proxy_ws.conf`.

### Local fork changes (November 23, 2026, 1.6.58)

* **Security: a Cookie header with a control character is never
  guest-cacheable.**  PHP strips the `isspace()` set (`\v`, `\f`) in front of
  a cookie name.  The `$guest_cookie_unlisted` allowlist and Angie's own
  `$cookie_*` lookup skip only space and TAB.  So `_ga=1;\vxf_language_id=2`
  reached PHP as a language cookie while the cache key kept the default
  language, and `\vsso_token=...` reached PHP as a login cookie that the
  allowlist never saw.  On the test host the second request with such a
  cookie stored its page (`MISS MISS HIT`) and the next plain guest was served
  that copy.  The map now treats any C0 control character other than TAB,
  or DEL, as unlisted, as its first regex, so the request bypasses the cache
  and is never stored.  Every guest cache shares this map (WordPress,
  XenForo FastCGI and proxy, Chevereto, Flarum).
* **Security: the XenForo front-proxy cache never stores an origin 403 or
  429.**  `proxy_cache_valid any 5s` shared one visitor's ban notice or rate
  limit with every guest of that URL.  `h5bp/php_xf.conf` already refused
  403.
* **Security: the credential limiter counts an IPv6 client per /64.**  The
  `limit_req_login` key was the full 16-byte address, so one VPS could rotate
  through 2^64 buckets of 20 attempts a minute.  A `map` on
  `$binary_remote_addr` keeps the first 8 bytes of an IPv6 address
  (`(?s)`, `\z`).  IPv4 keeps its 4-byte key, so the two families never share
  a bucket.  On the test host, 40 login POSTs from 40 addresses of one /64
  were all 200 before the change; after it, attempt 12 got 429.

### Local fork changes (November 23, 2026, 1.6.57)

* **Security: the XenForo front-proxy cache now default-denies unknown
  cookies.**  1.6.54 added `$guest_cookie_unlisted` to every FastCGI guest
  cache but missed `proxy_cache` in `h5bp/xf_proxy_pass.conf`.  A request
  carrying an SSO or add-on login cookie (or a session cookie under a prefix
  the XenForo session map does not recognise) reached the origin as a
  member.  The origin rendered the member page without `Set-Cookie`, and
  the proxy stored it under the guest key for 5 minutes.  Both
  `proxy_no_cache` and `proxy_cache_bypass` now carry the allowlist and
  `$req_encoded_path`, the same gate as `h5bp/php_xf.conf`.
* **Security: an unknown SNI over HTTP/3 is refused like one over TCP.**
  The catch-all `conf.d/1.https.default.conf` had only TCP listeners, so the
  first vhost that included `h5bp/tls/http3.conf` became the QUIC default
  server: any SNI, or none, reached a real site and its certificate.  The
  catch-all now also owns `listen 443 quic default_server`
  (`ssl_reject_handshake on` applies to it).  The UDP socket stays closed by
  the firewall until an operator opens 443/udp.  Verified with an OpenSSL
  3.5 QUIC client: an HTTP/3 vhost serves its certificate, an unknown name
  gets none.
* **Compressed database dumps are denied at any depth.**  Only `.sql` and
  `.sql.gz` were blocked below the document root, so
  `/wp-content/x.sql.zip` (or `.bz2`, `.xz`, `.zst`, `.lz4`, `.7z`) was
  served.  The dump alternative in `security_file_access.conf` and the
  combined WordPress, XenForo, Chevereto and Flarum rules now covers every
  compressed `.sql` suffix.

### Local fork changes (November 23, 2026, 1.6.56)

* **Uncached XenForo pages are compressed by Angie, not by XenForo.**
  `h5bp/php_xf_handler.conf` (members, guest bypass, `admin.php`,
  `job.php`) now sends PHP an empty `HTTP_ACCEPT_ENCODING`.  XenForo gzips
  every page at level 9 inside the PHP worker when the header names gzip,
  which was 12 % of all PHP-FPM CPU on a member thread page; Angie's Brotli
  or gzip level 4 runs outside the pool instead.  Measured on a Xeon E-2236
  at a pinned 3.6 GHz, 3 rotated rounds: member home 473 -> 497 req/s
  (+5.1 %), member thread 261 -> 285 (+9.2 %), PHP CPU per thread page
  41.6 -> 34.7 ms, p99 566 -> 503 ms; cached guest tiers unchanged.  The
  guest-cache location keeps passing the key's encoding, so cache hits still
  serve XenForo's stored gzip body.  Before this, the handover lived only in
  a `src/config.php` block that `setup.sh --optimize` writes, so a forum
  installed after the server ran XenForo's gzip for members until then.

### Local fork changes (November 23, 2026, 1.6.55)

* **The Anubis era is over in the configuration too.**  Anubis support was
  removed from `ubuntu-setup-script` in 1.21.62 (production sites sit behind
  Cloudflare).  This tree no longer carries any Anubis-specific rule: the
  `techaro.lol-anubis-*` alternatives left the `$guest_cookie_unlisted`
  allowlist (a shorter pattern on every request with a Cookie header), and
  the `unix:` peer entries left the `$app_https` and `$trusted_forwarder`
  maps.  The maps still trust loopback (a local terminator, the loopback
  benchmarks) and every peer declared in `custom.d/*.map`.
* **Chevereto's front-controller redirect costs a string compare, not a
  PCRE.**  A direct `/index.php` is not a route (the application answers 500
  for it), so both Chevereto PHP files redirected it with
  `if ($request_uri ~ "^/index\.php(?:[?]|$)")`.  A request Angie did not
  rewrite has `$request_uri == "$uri$is_args$args"`, while a `try_files`
  internal redirect keeps the original `$request_uri` and rebuilds `$uri`, so
  the same test is now a plain string comparison in the rewrite phase.  One
  fewer PCRE on every Chevereto request, identical behaviour (a pretty URL is
  still never redirected).
* **`http.d/referer_map.conf` deleted.**  It defined `$302_referer` and
  `$302_method`, which no vhost, include or script references; setup.sh
  retires a copy on an existing host.
* The guest-cache regex in `http.d/fastcgi_cache.conf` is unchanged
  otherwise: one alternation, exact matches for the common values, no PCRE
  without a Cookie header.

### Local fork changes (November 23, 2026, 1.6.54)

* **Unknown cookies now bypass every guest cache (default deny).**  The
  WordPress, XenForo, Chevereto and Flarum caches bypassed on a fixed list of
  session cookie names and treated every other cookie as harmless.  A plugin
  session, an SSO token or a language selector outside that list rendered a
  personalised page that was then stored for every guest (a cross-user page
  leak) and filled the cache with per-visitor entries.  `http.d/fastcgi_cache.conf`
  defines `$guest_cookie_unlisted`: one PCRE pass per request (none for the
  common no-Cookie case) that accepts only page-neutral names -- web
  analytics, consent managers, CDN/bot-management cookies, WordPress's
  `wordpress_test_cookie`/comment-author cookies and XenForo's CSRF and
  key-carrying style/language cookies.  Every application decision
  (`$skip_cache`, `$xf_guest_cacheable`, `$chev_guest_cacheable`,
  `$flarum_guest_cacheable`) and each cache's `*_no_cache` line now includes
  it.  A language-selector cookie (WPML, Polylang) deliberately still
  bypasses: it changes the page until it joins the cache key.  `setup.sh`
  1.21.61 adds the variable to XenForo lines written by older releases.
* **Cache paths reserve filesystem headroom.**  Every shipped
  `fastcgi_cache_path`/`proxy_cache_path` sets `min_free=512m`, so a host
  that deploys this tree without `setup.sh` cannot let the cache manager fill
  its filesystem.  The Chevereto zone default drops from 1 GiB to 512 MiB for
  the same reason; `setup.sh` still sizes every zone from the host's RAM.

### Local fork changes (November 23, 2026, 1.6.53)

* **PHP sees only a trusted proxy's forwarded headers.**  nginx passes every
  request header to FastCGI, so `X-Forwarded-Host`, `X-Forwarded-Proto`,
  `X-Forwarded-For`, `X-Real-IP` and `Forwarded` reached the application as
  the client sent them.  A cache MISS could render absolute URLs for an
  attacker's host (then be stored under the clean URL), and app-level IP
  allowlists or logs could be spoofed.  `http.d/https_map.conf` now defines
  `$trusted_forwarder` (Unix socket, loopback, or
  `custom.d/trusted_proxies.map`) and `$php_x_real_ip`/`$php_x_forwarded_for`;
  `snippets/fastcgi-php-common.conf` overrides the headers with the
  normalised host, the public port/scheme and the trusted header or the
  direct peer, and blanks `Forwarded` / `X-HTTP-Method-Override`.  Anubis
  (Unix socket) and a declared local terminator keep working; a client
  reaching the origin itself cannot choose any of them.
* **Media and headers.**  Chevereto's `/images/` location no longer sets
  `sendfile off` (it turned the main media path into read/write copies) and
  sets `expires off` before its `Cache-Control`, so the response no longer
  carries two contradictory cache headers; it also keeps CORS,
  Referrer-Policy, Permissions-Policy and X-Frame-Options.  Flarum's PHP
  locations include `x-frame-options.conf` again, and XenForo's `/js/`,
  `/styles/`, `/data/` locations keep CORS, Referrer-Policy,
  Permissions-Policy and XFO after their `add_header Cache-Control`.
* **XenForo proxy endpoints.**  `php_xf_proxy.conf` now uses
  `fastcgi_cache_min_uses 2` and background update, so `/proxy.php` and
  `/css.php` no longer store every unique query string on its first request
  for an hour.
* README support line corrected: the tree is Angie-first and needs nginx
  1.27.4+ for `ssl_certificate_cache` (Tengine 3.1 / Ubuntu 24.04's 1.24 do
  not load the TLS vhosts).

### Local fork changes (November 23, 2026, 1.6.52)

* **One guest-cache entry per encoding, not per client header.**  The
  responses carry `Vary: Accept-Encoding`, and Angie honoured it on top of
  the encoding-aware key, so every distinct header string got its own copy
  of every page: on the audit host one XenForo thread was stored three
  times (Chrome `gzip, deflate, br, zstd`, Safari `gzip, deflate, br`,
  Cloudflare `br, gzip`), each filled by its own PHP renders, although all
  three receive the same gzip body.  The guest caches (XenForo,
  `proxy.php`/`css.php`, Chevereto, Flarum, WordPress and the XenForo proxy
  cache) now ignore `Vary` for storage; it is still sent to clients and
  CDNs.  After the change the same thread is stored twice (gzip and plain)
  and every gzip-capable header is a HIT on the first.
* **The application is given exactly the key's encoding.**  Ignoring `Vary`
  is safe only if the stored body follows the key alone.  XenForo
  compresses whenever the header contains `gzip` (`gzip;q=0` included) and
  PHP's `zlib.output_compression` answers `deflate`, while the key treats
  both as plain.  A new map, `$guest_cache_ae`, passes `gzip` or nothing as
  `HTTP_ACCEPT_ENCODING` in every cached location (for WordPress in
  `h5bp/php_wp_handler.conf`, since a server-level `fastcgi_param` is
  dropped by the PHP locations).  `$xf_proxy_ae` does the same for the
  XenForo proxy cache, for cacheable guests only: members keep their
  header, so the origin can still answer them with Brotli.  (With `Vary`
  honoured this was never a leak: a `deflate` body only reached clients
  that sent exactly `deflate`.)
* **Two storage-time guards, because `Vary` is now ignored.**
  `$guest_cache_enc_mismatch` refuses to store a body whose
  `Content-Encoding` does not match the key, whichever location rendered it
  (a WordPress subdirectory install served by `h5bp/php.conf` still passes
  the raw header; verified: a `deflate` body there was never stored and the
  next plain client got a clean page).  `$guest_cache_vary_other` refuses a
  response that varies on anything besides `Accept-Encoding` (a mobile
  plugin's `Vary: User-Agent`), which used to be stored per header and would
  now be one entry for everybody.  Both are in every guest cache's
  `*_no_cache` line.
* **Removed `http.d/zstd_conf`.**  setup.sh no longer installs the zstd
  module (Cloudflare asks origins for `br, gzip` only).

### Local fork changes (November 22, 2026, 1.6.51)

* **Guest caches no longer store a member's page sent with a folded cookie
  name.**  PHP turns `.`, space and `[` in a cookie name into `_`, so
  `Cookie: xf.session=<sid>` logs a XenForo member in as
  `$_COOKIE['xf_session']`, while the bypass map tested the literal
  `xf_session=` and saw a guest.  Reproduced on the Xeon E-2236 audit host:
  two requests with a member's session id under `xf.session` stored the
  logged-in thread page, and the next cookie-less guest received it from
  the cache (HIT, the member's account links in the page).  The same held
  for `wordpress.logged.in_<hash>` (WordPress), `KEEP.LOGIN` (Chevereto)
  and `flarum.session`.  Every application's cookie map now accepts any
  separator PHP folds, and a cookie *name* that holds a percent sign always
  bypasses as a margin (values with `%` are unaffected; on the audit host
  `xf%5Fsession` did not log the member in).  The XenForo test no longer
  depends on the `xf_` prefix either, so a forum with its own
  `$config['cookie']['prefix']` (`forum_session`, `forum_user`) is treated
  as a member instead of a cacheable guest.  Checked against the usual guest
  cookies (`_ga`, `_hjSessionUser_*`, `ajs_user_id`, `xf_csrf`, Matomo
  `_pk_id.*`): all still cacheable.

### Local fork changes (November 20, 2026, 1.6.50)

* **Reverse proxies send the site name as SNI.**  `h5bp/proxy_pass.conf` and
  `h5bp/xf_proxy_pass.conf` set `proxy_ssl_name $proxy_host`, which is the
  `proxy_pass` address.  A proxy vhost pointing at an origin by IP
  (`proxy_pass https://203.0.113.5;`) therefore sent the IP literal as SNI.
  Since 1.6.46 the origin's catch-all HTTPS server refuses unknown SNI
  (`ssl_reject_handshake on`), so once the origin was updated every request
  through the proxy failed with "SSL_do_handshake() failed ... tlsv1
  unrecognized name" and the proxy answered 502 (seen on a live front-end
  proxy: about 10,000 failed requests, mostly search-engine crawlers,
  starting the second its origin took 1.6.49).  Both files now use
  `proxy_ssl_name $host`, the name already sent as `Host`, so the handshake
  reaches the origin's vhost for that site.
* **Documented upstream keepalive for reverse proxies.**  `proxy_pass.conf`
  sets HTTP/1.1 and an empty `Connection` header, but Angie only reuses an
  origin connection through an `upstream` block with `keepalive`; a bare
  `proxy_pass https://<IP>` opens a new TCP + TLS connection per request.
  The file header now carries a ready-to-copy upstream example.  Measured on
  the same front proxy (127 ms from its origin): median 0.538 s -> 0.181 s
  per request.  `$host` SNI (above) is what makes an upstream name safe here.

### Local fork changes (November 20, 2026, 1.6.49)

* **Passkeys allowed for the site itself.**  `Permissions-Policy` carried
  `publickey-credentials-get=()`, which denies WebAuthn to the page that
  sends it.  Since 1.6.35 the XenForo PHP handlers re-include the header, so
  XenForo 2.3 "Use passkey or security key" (login and two-step
  verification) silently did nothing.  Now `publickey-credentials-get=(self)`:
  allowed for the site, still denied to cross-origin frames.  Applies to
  every vhost that includes `h5bp/security/permissions-policy.conf`.
* **One copy of each security header.**  The applications send some of the
  headers the vhost already sets, and the response carried both:
  XenForo `X-Content-Type-Options` (every rendered page, proxy.php, oEmbed),
  WordPress `X-Frame-Options`/`Referrer-Policy` (wp-login.php, wp-admin) and
  `X-Content-Type-Options` (REST API), Chevereto
  `Permissions-Policy: interest-cohort=()` (an obsolete FLoC token browsers
  warn about).  `php_xf.conf`, `php_xf_handler.conf`, `php_xf_proxy.conf`,
  `php_wp_handler.conf`, `php_chev_handler.conf` and `php_chev_cache.conf`
  hide the upstream copy with `fastcgi_hide_header`; the vhost's `always`
  header remains.  A WordPress vhost must include `h5bp/basic_headers.conf`
  (the template does) to keep those three headers on PHP responses.

### Local fork changes (November 20, 2026, 1.6.48)

* **Lean location chain: 25-39 location regexes per guest hit down to 2-4.**
  nginx tries every regex location in file order until one matches, and a
  pretty URL matched none of the deny rules, so it walked the whole list,
  then walked it again after `try_files` redirected to `/index.php`
  (security_backup_files was even included twice).  Now:
  * one deny location per application,
    `h5bp/location/security_{xf,wp,chev,flarum}.conf`: a single regex with
    the old rules as tiers that keep their order and status codes (named
    captures pick 404 vs 403 without a second regex; `(?s)` because Angie
    decodes %0A into `$uri`);
  * `location = /index.php` for every front controller (the second pass
    runs no regex) and `location ~ [^/]\.php$` for other scripts; Flarum,
    which ships one script, has no PHP regex at all;
  * `snippets/fastcgi-php-noinfo.conf` for those locations: no
    `fastcgi_split_path_info` (one PCRE call on every request, cache hits
    included); `snippets/fastcgi-php.conf` keeps the split and both share
    `fastcgi-php-common.conf`;
  * the dot-segment check is a map (`http.d/dot_segments.conf`), evaluated
    once and reused after the internal redirect;
  * XenForo: exact `= /proxy.php`, `/css.php`, `/webmanifest.php`,
    `/sitemap.php` (`php_xf_proxy.conf` is now a location body), `^~` for
    `/data/`, `/js/`, `/styles/` with the deny rule and the long-cache rule
    nested (`h5bp/location/xf_static_assets.conf`), `^~ /src`;
  * header-only `basic_headers.conf`, `basic_xf_headers.conf`,
    `basic_flarum_headers.conf` for the templates.  `basic*.conf`,
    `php.conf` and the old `security_*` files stay unchanged for generic
    and older vhosts.
  Measured, interleaved: guest-cache hits +3.0 % (XenForo), ~+1.5-3.5 %
  (WordPress, Chevereto); regex+map share of Angie CPU 3.71 % -> 2.89 %
  (6.35 % before the lean maps below).
  Holes closed on the way: `/css.php/x` executed css.php with PATH_INFO,
  `/proxy.php.bak` was served as text, and a dotfile with an image
  extension under `/data/` (`/data/.x.png`) was served.
  Removed on purpose (fingerprinting only): WordPress `readme.html`,
  `license.txt`, plugin `composer.json`/`package.json`, `.psd`/`.fla`
  anywhere, and the WordPress names in the XenForo/Chevereto/Flarum chains
  (the files do not exist there).  A few refusals changed code (403 <-> 404;
  e.g. `/login/x.log`, `/a.php/b.sql`).  A 164-probe status corpus on the
  test host differed from the old tree only in these listed cases.
  Notes: a hand-written vhost that defines its own `location = /index.php`
  next to php_xf/php_wp/php_chev_cache/php_flarum now fails `angie -t`
  (duplicate location); a server-level include of `php_xf_proxy.conf` is no
  longer valid; WordPress in a subdirectory needs its own exact
  `wp-cron.php` block.

* **Lean guest-cache maps: about 26 regex calls per cache hit down to 3.**
  nginx tries a map's regular expressions in order until one matches, so an
  ordinary page -- which matches none of the bypass patterns -- ran every
  one of them on every hit (11 XenForo URI patterns, 4 cookie names, 3 key
  tokens, the encoding token and 6 login-limit patterns; WordPress about
  34).  The pattern lists are now single alternations, the common inputs
  (no cookie, an absent style/language cookie, the Accept-Encoding strings
  browsers and CDNs send, the request methods, WordPress's all-zero flag
  string) are exact hash matches that run no regex, and the credential
  limiter is gated on `POST`, so a GET never evaluates its patterns.  An
  old/new corpus of 167 URI, cookie, header and method probes gives
  identical results for every decision variable (cache bypass, guest
  cookie, key tokens, encoding, encoded path, login key).  Measured,
  interleaved: guest-cache hits +3.2% (XenForo), +2.6% (WordPress), ~+2%
  (Chevereto); regex+map share of all CPU samples 6.35% -> 5.02%.
* **Tracking parameters no longer split the guest cache.**  The cache keys
  use `$cache_request_uri` (`http.d/cache_key_uri.conf`): `$request_uri`
  without `utm_*`, `fbclid`, `gclid`, `gclsrc`, `gbraid`, `wbraid`, `dclid`,
  `msclkid`, `mc_cid`, `mc_eid`, `_ga`, `_gl`, `igshid`, `yclid`, `ttclid`,
  `twclid`, `li_fat_id` and `srsltid` (case-insensitive, up to six per
  URL).  `/threads/x.1/?utm_source=facebook&fbclid=...` is answered from
  the entry of `/threads/x.1/`; other parameters keep their order
  (`?a=1&utm_source=x&b=2` -> `?a=1&b=2`).  PHP still receives the
  original `REQUEST_URI`.  A request without a query string runs no regex
  for this; the query is read from the original request line because
  `try_files` rewrites `$args` (XenForo's `/index.php?$uri&$args`).
  Such a request may be answered from the clean entry but never stores
  one (`$cache_uri_tracking` is in every `fastcgi_no_cache`): a redirect or
  page that echoes the parameters (WordPress `redirect_canonical` keeps the
  query) would otherwise be served to every guest with one visitor's
  values.

### Local fork changes (November 19, 2026, 1.6.47)

* **The credential rate limit applies to Chevereto and Flarum.**  The limit
  runs in the PHP location, after `try_files` has rewritten `$uri` to
  `/index.php`.  XenForo carries the route in the arguments; Chevereto and
  Flarum do not, so `POST /login`, `/signup`, `/account/password-forgot` and
  `/api/token` keyed as `POST:/index.php` and only met the 30 r/s POST zone
  (30 Chevereto login POSTs from one address: no 429).  `http.d/limit_req.conf`
  now also matches the route list against `$request_uri`; either match puts
  the request in the 20 r/min zone under one key.  Verified: the 12th
  Chevereto login POST answers 429, ordinary POSTs are unaffected.
* **Chevereto: `app/` and `importing/` are private as a whole**, as their
  upstream `.htaccess` (`Require all denied`) intends.  Only `.po/.php/
  .lock/.sql` were internal, so `/app/vendor/composer/installed.json`
  (every dependency and version) and the vendor READMEs were served.
  Public theme assets live under `content/` and are unaffected
  (`h5bp/php_chev.conf`, `h5bp/php_chev_cache.conf`,
  `conf.d/templates/sample_chev.conf`).
* **`X-Original-URL` / `X-Rewrite-URL` are blanked for every PHP
  location** (`snippets/fastcgi-php.conf`), not only Flarum's: a framework
  that honours them routes to a path the cache key, credential limiter and
  deny rules never saw.

### Local fork changes (November 19, 2026, 1.6.46)

* **Flarum guest cache: the cacheable test is one map variable.**
  `h5bp/php_flarum.conf` tested `if ($flarum_guest_cacheable$req_encoded_path)`;
  an `if` takes a lone variable, so Angie looked up a variable literally
  named `flarum_guest_cacheable$req_encoded_path` and `angie -t` failed for
  every Flarum vhost created since 1.6.43.  The encoded-path flag moved into
  the `$flarum_guest_cacheable` map (`"1:0:0:0:"`), as XenForo and Chevereto
  do, and the Flarum cache gained `fastcgi_cache_background_update on;`.
* **The catch-all 443 server refuses unknown or missing SNI**
  (`ssl_reject_handshake on;` in `conf.d/1.https.default.conf`).  It used to
  complete the handshake with the self-signed default certificate, whose
  CN/SAN is the host name.  The `default_ssl.conf` include stays: with SNI,
  OpenSSL resumes sessions from the default server's session cache.

### Local fork changes (November 18, 2026, 1.6.45)

* **Only browser-recognised Permissions-Policy features are sent.**  The
  header still listed `browsing-topics`, `document-domain` and `web-share`.
  Firefox and Safari never implemented the Privacy Sandbox token and Chrome
  145 no longer lists the other two, so every response logged
  `Error with Permissions-Policy header: Unrecognized feature: '…'` in the
  console (one line per token).  The three are removed; the remaining list
  (accelerometer, autoplay, camera, display-capture, encrypted-media,
  fullscreen, geolocation, gyroscope, magnetometer, microphone, midi,
  payment, picture-in-picture, publickey-credentials-get, screen-wake-lock,
  sync-xhr, usb, xr-spatial-tracking) is recognised by current Chromium,
  Firefox and Safari.  The ad-tech tokens some consoles report
  (`attribution-reporting`, `private-aggregation`, `join-ad-interest-group`,
  `run-ad-auction`) are not sent by this tree: they come from the ad
  documents the site's `_ads` template embeds, and no origin change can
  remove a third-party document's own header.

### Local fork changes (November 18, 2026, 1.6.44)

* **Media features are no longer disabled by Permissions-Policy.**
  `angie.conf` sent `fullscreen=()`, `picture-in-picture=()` and
  `encrypted-media=()` for every HTML response.  A document policy applies to
  the frames it embeds, so the forum's own `<video>` controls lost their
  full-screen button and every `allowfullscreen` iframe (s9e/MediaSites,
  YouTube, …) was refused full screen — the iframe delegation cannot override
  a denied top-level policy.  The header now sends `fullscreen=*`,
  `picture-in-picture=*`, `encrypted-media=*` and `autoplay=(self)`; `*` is
  required for cross-origin players (`(self)` covers only same-origin
  frames).  Everything else (camera, microphone, geolocation, USB, payment,
  …) stays denied.  Verified on `720p.site-b.example` and `site-f.example`
  (XenForo + s9e/MediaSites): the header carries the new allowlist and the
  iframes still carry `allowfullscreen`.

### Local fork changes (November 17, 2026, 1.6.43)

* **XenForo attachments are cached per guest, not per member.**
  `h5bp/php_xf_proxy.conf` caches `/attachments/`, `/proxy.php`, `/css.php`
  and `/sitemap.php` for every visitor.  A member who can see a private-forum
  or conversation attachment could populate the shared `fastcgicache` entry
  (`Set-Cookie` is hidden, 1 h TTL) and an anonymous request for the same URL
  was served their copy.  `$xf_guest_cookie` is now in `fastcgi_no_cache` and
  `fastcgi_cache_bypass`, and 301 is no longer cached there (a login redirect
  could be pinned).  The location also restores the full security-header set
  (`nosniff`, Permissions-Policy, COOP/CORP, Cache-Control) instead of only
  HSTS and Referrer-Policy.
* **Chevereto 206 responses are never stored.**  The cache key has no Range
  component, so a partial body could be replayed to a plain GET for an hour.
* **Chevereto `/images/` serves modern media.**  AVIF/HEIF/JXL/APNG stills
  and audio/video were answered 403 by the narrow extension list.  The block
  now also emits one `Cache-Control` (the manual header plus `expires 365d`
  produced two contradictory ones).
* **Percent-encoded routes never enter a guest cache.**  Every bypass map
  reads the raw `$request_uri` (try_files has rewritten `$uri`), so
  `/%77p-admin/` or `/%61pi/` reached the application without matching a
  bypass keyword.  A shared `$req_encoded_path` flag in
  `http.d/fastcgi_cache.conf` is added to the WordPress, XenForo, Chevereto
  and Flarum bypass tests; those requests are rendered by PHP instead of
  stored.
* **`brotli off;` is gone from five locations.**  It is not a core directive,
  so a host whose optional module failed to load could not start Angie, and
  in `h5bp/wordpress_cache.conf` it sat at server level, disabling Brotli for
  every static asset in the vhost.  Angie never re-compresses a body that
  already carries `Content-Encoding`, so the directive bought nothing.
* **Flarum gets the missing headers and URL-override protection.**
  Referrer-Policy and X-Frame-Options are enabled; both PHP locations blank
  `X-Original-URL`/`X-Rewrite-URL` (previously only the cached location did,
  so a crafted header could route to another path while the bypass and
  credential limiter saw the original one).
* **CDN proxy fixes.**  `proxy_pass $cdn_origin` leaves `$proxy_host` empty:
  the sample template now sets `$cdn_host` and `h5bp/proxy_cdn.conf` uses it
  for `Host`/SNI, keys the cache on the client-visible `$host`, stops caching
  301 for 182 days, drops 403/404/429 from `proxy_cache_use_stale`, and
  honours the origin's `Cache-Control` (only `Expires` and `Set-Cookie` are
  ignored).  The sample's `location /` and `@cdn_back` keep the server-level
  security headers.
* **TLS defaults:** `ssl_early_data` is commented out of the strict policy
  (replayable 0-RTT with no 425 handling) and the session cache is 64 MB
  (256k sessions) instead of 256 MB; the include's 300 s keepalive matches the
  global 30 s intent at 60 s.

### Local fork changes (November 17, 2026, 1.6.42)

* **COEP is no longer sent by default.**  `h5bp/security/cross-origin-policy.conf`
  set `Cross-Origin-Embedder-Policy: require-corp` for HTML, and
  `h5bp/php_xf.conf` includes that file inside both PHP locations (the
  server-level `basic_xf.conf` already had it commented out).  Every
  cross-origin forum resource without CORP/CORS — user-posted images, media
  embeds, ads, avatars — was blocked with
  `ERR_BLOCKED_BY_RESPONSE.NotSameOriginAfterDefaultedToSameOriginByCOEP`.
  The `add_header` is now commented out; COOP and CORP remain.  Enable COEP
  per vhost only for cross-origin isolation (SharedArrayBuffer).  The first
  site-b.example proxy also had a stale `xfproxycache` entry carrying the old
  header; clearing it made both proxies serve clean pages.

### Local fork changes (November 17, 2026, 1.6.41)

* **Every upstream verifier is now off.**  `h5bp/proxy_cdn.conf` was the last
  `proxy_ssl_verify on;` in the tree (used by `conf.d/templates/sample_proxy.conf`);
  a CDN proxy against a setup.sh self-signed origin would answer 502 and then
  cache the failure fallback.  It now matches `proxy_pass.conf` and
  `xf_proxy_pass.conf`: encrypted hop, no origin authentication.  A full scan
  of the repository finds no `proxy_ssl_verify on` left.
* **`ssl_verify_client on` is intentionally unchanged.**  That directive in
  `h5bp/tls/auth_origin.conf` is *inbound* mutual TLS for Cloudflare
  Authenticated Origin Pulls (the include is commented out in every template).
  It is not upstream certificate verification, cannot cause a proxy 502, and
  turning it off would let direct clients bypass the CDN certificate check.
  The file now says so.

### Local fork changes (November 17, 2026, 1.6.40)

* **`h5bp/xf_proxy_pass.conf` follows the same upstream TLS default as
  `proxy_pass.conf`.**  XenForo proxy vhosts include the `xf_` variant, so
  updating only `proxy_pass.conf` left one site-c.example proxy on
  `proxy_ssl_verify on` and returning 502 for every request
  (`upstream SSL certificate verify error: (18:self-signed certificate)`).
  The hop remains encrypted; re-enable verification only with a trusted
  origin certificate and a matching `proxy_ssl_name`.

### Local fork changes (November 17, 2026, 1.6.39)

* **Upstream TLS verification is off by default in `h5bp/proxy_pass.conf`.**
  Origins installed by setup.sh use self-signed certificates; a proxy with
  `proxy_ssl_verify on` and the public CA bundle answers **502** for every
  request (`upstream SSL certificate verify error: (18:self-signed
  certificate)`), because `proxy_ssl_name $proxy_host` also sends the origin
  IP as SNI and the origin returns its default self-signed cert.  The hop is
  still encrypted, but the origin is not authenticated.  Turn verification
  back on only when every origin presents a publicly trusted certificate
  (for example Cloudflare Origin CA) and `proxy_ssl_name` matches that
  certificate.  Fixes site-a.example on the Angie proxy edge (203.0.113.22)
  proxying to its origin (203.0.113.21).

### Local fork changes (November 17, 2026, 1.6.38)

CentMinMod comparison on the same AMD EPYC 4245P (6C/12T, 30 GiB, 2x894 GB
NVMe).  Pair with ubuntu-setup-script 1.21.24.

* **`ssl_buffer_size 16k` instead of 1400.**  A 15.6 KB cached page left the
  server as ~11 TLS records at 1400 bytes and as one record at 16k.
  `wrk -t4 -c100` on the XenForo FastCGI guest cache, same page and TLS
  stack: **151,438 -> 442,765 req/s** (2.9x, 6.4 GB/s).  The 1400-byte value
  only helps first-byte latency on a constrained link; it is a large
  throughput loss on a cache-heavy origin, so it is no longer the default.
  Hosts that need the old behaviour can override the directive per vhost.
* **Angie workers are set to 2/3 of the CPU count by `setup.sh --optimize`**
  (8 on a 12-thread host): 389-390k cached req/s vs 348-352k with one worker
  per CPU, dynamic tiers unchanged.  The tree still ships
  `worker_processes auto;` so a host without setup.sh keeps nginx defaults.
* **Anubis + cache stack** (`GOGC=off` on >=16 GB, 16k TLS buffer, gzip
  bodies, static shadow) measured **68,725 req/s** against CentMinMod's
  59,958, and the Redis + page-cache stack **390,232 vs 157,957**.  Full
  tables in ubuntu-setup-script `tests/stress-site/AUDIT-CENTMIN-20261117.md`.

### Local fork changes (November 17, 2026, 1.6.37)

Findings of the 1.21.23 audit (Ubuntu 26.04, Angie 1.12.4, XenForo 2.3.13,
PHP 8.5).  Pair with ubuntu-setup-script 1.21.23.

* **FastCGI guest caches refresh in the background.**  `php_xf.conf` and
  `php_chev_cache.conf` now ship `fastcgi_cache_background_update on;`.
  `--optimize` already patched that line into a live XenForo cache after
  every repository sync, so a fresh install produced a tree that differed
  from the optimized one; the line now belongs to the tree.  A 5-minute
  (XenForo) or 1-hour (Chevereto) page TTL otherwise turns every
  cache-lifetime boundary into a synchronised PHP render for the hot set:
  one request refreshes, every other visitor keeps the stale copy.
  `angie -t` clean; cached tiers unchanged within run noise on the audit
  host (guest 31.3k with Anubis, 90.2k without).

### Local fork changes (November 17, 2026, 1.6.36)

Findings of the 1.21.21 audit (Ubuntu + CentMinMod, XenForo 2.3.13).
Pair with ubuntu-setup-script 1.21.21.

* **FastCGI cache hits no longer pay for AIO or Brotli.**  Every cached
  location (`php_xf.conf` guest cache, `php_xf_proxy.conf`,
  `wordpress_cache.conf`, `php_chev_cache.conf`, `php_flarum.conf`) now sets
  `aio off; brotli off;`.  The body stored by the cache is already gzip from
  the application, so recompressing it or routing the cache-file read through
  the AIO thread pool only adds CPU.  Static assets keep the global
  `aio threads`/Brotli path.  On CentMinMod/Nginx, `aio threads` cost 16 % of
  cached-page throughput (167k -> 140k).

### Local fork changes (November 16, 2026, 1.6.35)

Findings of the 1.21.20 audit on the live WordPress/XenForo/Chevereto host
(Anubis on and off).  Pair with ubuntu-setup-script 1.21.20.

* **PHP was executable in `/attachments`.**  `location ^~ /attachments`
  (XenForo) includes `php_xf_proxy.conf`, which defines a nested PHP handler;
  because `^~` suppresses the server-level writable-tree deny, an uploaded or
  converted `.php` file under the public attachment namespace executed.  A
  nested `\.(php|phtml|phar)$ -> 404` now precedes the handler.  Verified:
  `/attachments/probe.php` answers 404, not the probe body.
* **WordPress backups were downloadable on subdirectory installs.**  The
  plugin-backup deny was anchored at `^/wp-content/` and the root-archive
  deny at `^/`, so `/blog/wp-content/updraft/backup.zip` was served as a
  static file.  Both the backup directory and `wp-cron.php` rules are now
  unanchored (`(?:^|/)`).  Verified: root and `/blog/` archives answer 403,
  and a subdirectory `wp-cron.php` cannot be triggered from the internet.
* **Security headers vanished from cached/PHP responses.**  A per-location
  `add_header` replaces the server-level set.  The XenForo PHP and
  guest-cache locations restored only HSTS/Referrer-Policy; Flarum and
  Chevereto restored a different subset.  Every one now re-includes
  `x-content-type-options`, `cross-origin/requests`, `permissions-policy`,
  `cross-origin-policy` and `cache-control` where used.  Verified on a guest
  XenForo HIT: `X-Content-Type-Options`, `Permissions-Policy`,
  `Cross-Origin-Resource-Policy` and `Referrer-Policy` are present.
* **Proxied applications were told the internal scheme and port.**  All five
  proxy includes sent `X-Forwarded-Proto $scheme` and `X-Forwarded-Port
  $server_port`, i.e. `http` and `0` behind the Anubis/Unix-socket leg, so
  Node/PHP-proxy apps built `http://` URLs and dropped Secure cookies while
  the FastCGI path got the truth.  They now send `$app_scheme` and
  `$php_public_port`.
* **`proxy_buffers 512 32k` reserved 16 MiB per in-flight proxied response.**
  Reduced to `8 32k` (256 KiB) with a 128 KiB busy-buffer cap; larger bodies
  spill to a temp file, as the FastCGI path already does.
* **Guest-cache keys could collide across the public port/scheme.**
  WordPress/XenForo/Chevereto/Flarum keys now include `$app_scheme` and
  `$php_public_port`; the XenForo proxy key also carries
  `$xf_key_variation`, matching the sibling key.
* **`Accept-Encoding: gzip;q=0` received a gzipped body.**  The cache-encoding
  map matched any `gzip` substring, including an explicit refusal.  It now
  matches only a plain gzip token; a q-valued header falls back to the
  identity entry, which that client accepts.
* **Encoded dot separators skipped the 400 guard.**  `/..%2findex.php` reached
  the application with a dot segment because the guard only accepted `/`, `?`
  or end after the dots.  `%2f` and `%5c` now match too (verified 400).
* **A rejected Cloudflare list stayed live.**  `cloudflare.sh` installed the
  generated include before testing it, so a failed `angie -t` left the broken
  file for the next reload.  The previous file is now restored on failure.
* **Dead DHE suites.**  The balanced policy offered two DHE ciphers without an
  `ssl_dhparam` (nginx's 1024-bit built-in group); they are removed.  Every
  ECDHE client already preferred the remaining suites.

### Local fork changes (November 16, 2026, 1.6.34)

Findings of the 1.21.18 audit on the live WordPress/XenForo/Chevereto host
(Anubis on and off).  Pair with ubuntu-setup-script 1.21.18.

* **The credential limiter only matched a document root.**  Every alternative
  in `$req_login_key` was anchored `^POST:/+`, so a WordPress install in
  `/blog/` or a board in `/forum/` fell through to the generic 30 r/s POST
  zone: 90x weaker than the intended 20 attempts/minute.  Each alternative now
  allows a directory prefix (`.*/`); the root case still matches because `.*`
  may be empty.  Verified from the LAN: `POST /blog/wp-login.php` answered 429
  by the eleventh request (no limit before).
* **A percent-encoded query route skipped the credential limiter.**  `$uri` is
  decoded but `$args` is raw, so `POST /index.php?%6cogin/login` reached
  XenForo's login controller with a key no keyword matched.  Any
  percent-encoded query on `index.php`/`admin.php` now enters the credential
  zone as well; a normal form submit never needs one.  Verified: plain and
  `%6c`-encoded routes both 429 by the eleventh POST.
* **PHP stayed executable in `ai1wm-backups/` and `updraft/`.**  The
  pre-handler deny in `php_wp.conf` listed the other WordPress backup
  directories, but these two were only denied later in
  `security_file_access.conf`, which is included after the PHP handler; a
  shell dropped into either directory executed.  Both are in the pre-handler
  alternation now.  Verified: an existing `wp-content/ai1wm-backups/x.php`
  answers 403.
* **The generic PHP template had no writable-tree deny.**  `sample_php.conf`
  (Lychee and most front-controller apps) included `h5bp/php.conf` with no
  rule ahead of the PHP handler, so `/uploads/x.php` executed.  It now denies
  PHP/PHTML/PHAR below `uploads|sym|storage|dist|vendor` and `composer.*` /
  `.env` before the handler, and Lychee's `POST /api/Login` (v4 and v2) joins
  the credential map.
* **Subdirectory installs bypassed the WordPress credential denies.**
  `wp-config.php`, `xmlrpc.php` and the installer were anchored to the root in
  both `php_wp.conf` and `security_file_access.conf`, so `/blog/xmlrpc.php`
  executed and was unthrottled.
* **Guest-cache keys and admission.**  WordPress and Chevereto concatenated
  their key fields without delimiters (XenForo was fixed in 1.6.24); every
  field is now separated by `|`.  WordPress, Chevereto and Flarum also gain
  `fastcgi_cache_min_uses 2`, so one-shot query strings cannot evict the hot
  set (XenForo already had it).
* **`^~` static blocks skipped the dotfile/credential denies.**  `^~`
  suppresses regex locations, so `/attachments/.env` and `/images/x.sql` were
  served if the file existed.  The XenForo attachments block and the Chevereto
  images block now carry nested dotfile and credential-file denies.  Verified:
  `/attachments/.env` answers 403.

### Local fork changes (November 16, 2026, 1.6.33)

Findings of the 1.21.16 audit on the live WordPress/XenForo/Chevereto host
(Anubis on and off).  Pair with ubuntu-setup-script 1.21.16.

* **The credential limiter inherited the generic whitelist.**  `$req_login_key`
  used `$limit_req_key`, the map that the `geo` whitelist empties.  setup.sh
  writes `SETUP_LIMIT_REQ_EXEMPT` into that same whitelist so a load generator
  or reverse proxy is not limited by the 100 r/s GET zone, and the exemption
  therefore also removed the 20 attempts/minute login limit: with a persisted
  benchmark exemption for 192.168.1.200, 16/16 `POST /wp-login.php` answered
  200 where the tenth should have been 429.  A CDN/proxy range added there
  would have done the same for every visitor behind it.  The credential zone
  now has its own key (`$limit_req_login_key`) whose whitelist contains only
  loopback, where local health checks and the functional suites log in
  repeatedly and where an account can already reach PHP-FPM directly.  A
  trusted proxy must configure real_ip so `$binary_remote_addr` is the
  visitor.  Verified: 10 allowed then 429 from the exempt LAN address, 16/16
  from loopback, and generic GET traffic from the same LAN address still
  unthrottled.

### Local fork changes (November 16, 2026, 1.6.32)

Findings of the 1.21.15 audit on a live WordPress/XenForo/Chevereto host
(Anubis on and off).  Pair with ubuntu-setup-script 1.21.15.

* **The login rate limiter saw the raw request line.**  `$req_login_key`
  matched `$request_uri`, while nginx routes on the decoded `$uri`:
  `POST /%77p-login.php` reached WordPress but did not match the credential
  zone, so the 20 attempts/minute limit became the generic 30 r/s (about
  1,800/min).  Measured before: 14/14 encoded POSTs accepted; after: 429
  after 11.  The key is now `"$request_method:$uri$is_args$args"`.
* **Cache-bypass prefixes match a path segment.**  `^/wp-admin` and
  `^/(?:data|js|...)` only matched a document root at the site root; a
  WordPress/XenForo install at `/blog/` or `/forum/` (or a hand-written vhost
  whose root is the parent directory) kept executing PHP from writable
  upload/data trees.  The rules are unanchored at `^` and present in the
  handler includes (`h5bp/php_wp.conf`, `php_xf.conf`, `php_chev_cache.conf`,
  `php_flarum.conf`), not only in the sample vhost, so a hand-written vhost
  that includes just the handler is covered.  Verified 403/404 from
  `/wp-content/uploads/`, `/blog/wp-content/uploads/`, `/data/`,
  `/forum/data/` and `/content/` on the live host.
  The cache maps deliberately keep `$request_uri`: `try_files` rewrites a
  pretty URL to `/index.php`, so a `$uri` key lost the Chevereto home-page
  and `?lang=` no-cache tests and replayed the first visitor's session.
* **The XenForo proxy locations were dead.**  `/proxy.php`, `/css.php`,
  `/webmanifest.php`, `/sitemap.php` and `/attachments` were ordinary prefix
  locations, so the server-level `location ~ \.php` from `php_xf.conf` won
  and the 1-hour proxy cache, `expires` and no-cache guard never applied.
  They are `^~` now; `/css.php` answers `X-Cache-Status: HIT` with a 1-year
  expiry.
* **Upstream TLS is verified.**  `h5bp/proxy_pass.conf` and
  `xf_proxy_pass.conf` had `proxy_ssl_verify off` while the CDN snippet
  verified; both now verify with the system trust store and SNI, and a
  self-signed upstream must opt out in its own vhost.
* **`X-Forwarded-Proto` is trusted only from a terminator.**  `$app_https`
  accepted the header from any client, so a plain-HTTP request could make
  PHP see `HTTPS=on`, emit `https://` links and set Secure cookies.  The map
  now trusts the Anubis Unix peer and loopback, with
  `custom.d/https_trusted_peers.map` for another terminator.  A direct
  client's spoofed header is ignored (verified over port 80).
* **PHP gets the public port and scheme on a Unix-socket backend.**  Both
  were taken from the listener, so behind Anubis `$server_port` was empty:
  Chevereto built `https://host:/image/...`, and WordPress/XenForo saw a
  portless canonical URL.  `snippets/fastcgi-php.conf` now passes
  `SERVER_PORT $php_public_port` and `REQUEST_SCHEME $app_scheme`
  (`custom.d/php_public_port.map` still overrides a NAT/Docker port).
* **The Shlink and SFS samples no longer redirect errors to a third party.**
  `error_page 404/500/... = @redirectto` answered `307 https://xx.com/xx`
  (SFS: `302 https://main.site/`); a `307` replays the method and body, so a
  mistyped form POST (credentials included) was re-sent to that host and the
  site's own 404/5xx pages disappeared.  The lines are removed.

### Local fork changes (November 16, 2026, 1.6.31)

PHP's `HTTPS` flag survives a TLS terminator.  A host behind Anubis, a CDN or
a load balancer forwards plain HTTP to the application vhost, so `$https` is
empty; `is_ssl()` was false and applications could emit `http://` URLs or
redirect loops.  `http.d/https_map.conf` rebuilds the flag from
`X-Forwarded-Proto` (default: `$https`, so a direct TLS listener is
unchanged) and `snippets/fastcgi-php.conf` passes it as `fastcgi_param HTTPS
$app_https`.  The map is always defined, so the snippet is safe on every
host.  Pair with ubuntu-setup-script 1.21.14.

### Local fork changes (November 16, 2026, 1.6.30)

Findings of the header-consistency review on a live XenForo/WordPress host.
Pair with ubuntu-setup-script 1.21.12.

* **One cache-status header name for every application.**  Each guest cache
  added `add_header` with its own name: XenForo `X-5m-Cache`, Chevereto
  `X-30-Cache-Status`, Flarum `X-Guest-Cache`, the XenForo proxy
  `X-1h-Cache-Status` / `X-Proxy-Cache`, and the CDN template `X-CDN`
  alongside WordPress's `X-Cache-Status`.  Monitoring dashboards, log
  pipelines and the functional harness had to know six names for the same
  `$upstream_cache_status` value.  All of them now use the conventional
  **`X-Cache-Status`** (`HIT`/`MISS`/`BYPASS`/`EXPIRED`/`STALE`), including
  the `BYPASS` headers on the uncached locations.  The setup.sh XenForo
  tuner writes the same name and renames a legacy `X-5m-Cache` line in place,
  so an old include cannot end up with two different status headers.
  Operators who alert on the old names should update those rules.

### Local fork changes (November 15, 2026, 1.6.29)

Findings of the eighth audit of the 1.21 line on the Ubuntu 26.04.1 host.
Pair with ubuntu-setup-script 1.21.8.

* **WordPress's own scheduler works again.**  `/wp-cron.php` was in the
  "never reachable" list, so `spawn_cron()` — the loopback POST WordPress
  makes when `DISABLE_WP_CRON` is not set — received 403.  On a host managed
  by setup.sh the managed crontab covers the queue, but a site installed by
  hand, or an existing site before its first `--optimize`, silently lost
  scheduled posts, updates and plugin jobs.  The endpoint now answers
  loopback (`127.0.0.1`, `::1`) only, through the same handler as the generic
  PHP location (extracted to `h5bp/php_wp_handler.conf`); every
  other client gets 403.  Verified both ways from the host and the LAN.
* **Percent-encoded dot segments are rejected.**  The guard matched the raw
  `$request_uri`, where `%2e` is not decoded, so `/a/%2e%2e/index.php`
  passed while `$uri` was normalised for the backend.  The pattern now
  accepts either spelling.  Verified: `/threads/%2e%2e/login` answers 400.
* **Flarum's writable `assets/` tree cannot execute PHP.**  The other three
  application includes deny PHP below their writable upload/cache
  directories; Flarum's compiled assets (and upload extensions) were
  executable.  One upload-validation bug would have been direct RCE there
  and inert on the other applications.
* **The XenForo guest cache cannot be filled with one-shot keys.**  The
  style-variation/style-id/language tokens are bounded in format but not in
  cardinality, so `Cookie: xf_style_variation=<32 random chars>` produced a
  new key for the same URL on every request (a full page copy each) and
  could evict the hot set from the 16 GB zone.  `fastcgi_cache_min_uses 2`
  on `@xf_guest_cache` stores only a key that has been requested twice;
  a single-shot flood stores nothing and a real URL costs one extra render.
* **The CDN template no longer caches XenForo media pages.**  `/media/<id>/`
  is the permission-checked media-gallery HTML route, not an asset, but
  `sample_proxy.conf` sent it to `proxy_cdn` (182-day TTL, `expires max`,
  cookies and `Cache-Control` stripped), so a login redirect or a stale 403
  could be pinned at the edge and in browsers.  The pattern is narrowed to
  `/attachments/` and `/proxy.php`.  The proxy also verifies the origin
  certificate now (`proxy_ssl_verify`, SNI, system CA bundle) instead of
  caching an unauthenticated TLS response for six months.
* **Smaller template fixes.**  `h5bp/tls/http3.conf` no longer carries
  `reuseport`: a second vhost including it made `angie -t` fail with
  "duplicate listen options".  `conf.d/templates/example.com.conf` gained the
  port-80 redirect server (and an ACME HTTP-01 path) that every sample
  template already had; without it the default server answered 444.
  `sample_cp_shlink.conf` no longer points `auth_basic_user_file` at a file
  that is not in the repository (every request, static files included,
  answered 500).

### Local fork changes (November 15, 2026, 1.6.28)

Findings of the seventh audit of the 1.21 line on the Ubuntu 26.04.1 host.
Pair with ubuntu-setup-script 1.21.7.

* **The XenForo upgrader login is rate-limited like the board login.**  The
  `limit_req_login` map covered `admin.php?login`, `/login` and the password
  reset endpoints, but not the upgrader's own form.  `/install/index.php`
  answers a 303 to `?upgrade/`, which renders "Upgrade system login", and its
  POST target `index.php?upgrade/login` is a second full administrator
  credential prompt outside the ACP.  It accepted unlimited attempts at the
  generic POST rate (30 r/s) while `/login` was throttled to 20/min, so it
  was the cheapest way to brute-force an administrator password.  The map
  now matches `^POST:/+install/index\.php\?/*upgrade/login` too.  Verified
  from the workstation with the rate-limit exemption removed: eleven
  submissions were answered 400 (missing CSRF token) and every one after
  them 429, where the same sequence was unlimited before the change.  The
  `/install/` location itself is unchanged: upgrades still work, and the
  optional `auth_basic` in the vhost remains the way to hide the directory
  completely.

### Local fork changes (November 14, 2026, 1.6.27)

Findings of the PHP version-management audit on the Ubuntu 26.04.1 host.
Pair with ubuntu-setup-script 1.21.4.

* **Path dot-segments are rejected before they reach an application.**  Angie
  resolves `.`/`..` for `$uri` and `try_files`, but FastCGI keeps the raw
  request line in `REQUEST_URI`.  Chevereto's front controller treats
  `/foo/../index.php` as an invalid setup and answered 500 ("Invalid PHP
  front controller setup"), which fills the error log and makes a stray
  link look like a server fault.  `h5bp/location/security_dot_segments.conf`
  (included by every `basic*.conf`) answers 400 for a dot-segment in the
  path, while a query value such as `/?next=./` still works.  Verified with
  `curl --path-as-is`: 400 on all three vhosts, normal URLs unchanged.
* **A direct Chevereto `/index.php` redirects to the canonical root.**
  Chevereto answers 500 when it sees its own front controller as a route.
  The PHP location in `h5bp/php_chev_cache.conf` and `h5bp/php_chev.conf`
  now returns 301 to `/$is_args$args` when `$request_uri` is exactly
  `/index.php`; internal rewrites keep the pretty URL in `$request_uri` and
  are unaffected.  Verified: `/index.php` -> 301 `/`, `/index.php?x=1` ->
  301 `/?x=1`, `/`, `/explore` and `/login` unchanged.
* **Chevereto 4.5.9 / PHP 8.4 compatibility note.**  The bundled
  Intervention Image 2.x uses an implicit nullable parameter, which PHP 8.4
  deprecates.  Chevereto's shutdown handler turns that deprecation into a
  failed request on the first login after each FPM restart; the one-line
  `?ImageManager` fix is documented in ubuntu-setup-script 1.21.4.  With
  it, the guest cache, login, uploads and cron are clean on PHP 8.4 and 8.5.

### Local fork changes (November 13, 2026, 1.6.26)

Findings of an independent review of 1.6.25, each reproduced on the Ubuntu
26.04.1 audit host (WordPress 7.1.4, XenForo 2.3.13, Chevereto 4.5.9, a
Flarum stub) before it was fixed and re-probed after `setup.sh --optimize`.
Pair with ubuntu-setup-script 1.21.3.

* **Flarum guest cache no longer stores member pages or replays a session
  cookie.**  `h5bp/php_flarum.conf` bypassed only on `flarum_remember`, so a
  visitor logged in without "remember me" (`flarum_session`) had pages and
  `/api/` responses stored for an hour and served, with the stored
  `Set-Cookie`, to everyone.  The handler now uses the XenForo split: a
  cookie-less GET/HEAD for a cacheable URI goes to `@flarum_guest_cache`
  (Set-Cookie hidden, 5 m for 200/301, 1 m for 404), everything else goes
  straight to PHP.  `http.d/fastcgi_cache_flarum.conf` holds the maps
  (`/api`, `/admin`, `/login`, `/logout`, `/register`, `/confirm`, `/reset`,
  `/settings`, `/notifications`, `/flags`, `/auth`; `Authorization`).
  `/index.php/x` answers 404 and the URL-override headers are cleared on the
  cached path.  Verified with a stub application: guest MISS then HIT, a
  session cookie or API token is `BYPASS` and never fills the cache.
* **Route locations are anchored.**  `^/(login|logout|misc|register|
  lost-password|contact)`, `^/account/(avatar|banner)`, `^/(admin.php|install)`
  and `^/(dashboard|update)` are tried before the file-access rules, so
  `/install.sh`, `/install.log`, `/login.bak`, `/misc.old`, `/update.log` and
  `/dashboard.bak` were served with 200 when such a file existed.  The
  patterns now end in `(?:/|$)` and include the new
  `h5bp/location/security_leftover_files.conf` for files below the route.
  Verified: all eight probes are 403/404; `/login/`, `/register/`,
  `/admin.php`, `/install/` and `/dashboard` behave as before.  setup.sh
  1.21.3 applies the same change to vhosts that were already generated.
* **Chevereto guest cache varies on the visitor's language.**  Chevereto
  picks the interface language from `Accept-Language`, which was not in the
  key: one `Accept-Language: zh-CN` request stored the Chinese page for every
  guest.  `$chev_key_lang` (first language tag) is both the header PHP
  receives and part of the key.  Verified: zh-CN, es-ES and no header each
  get their own entry; `en;q=0.1, zh;q=0.9` cannot fill the Chinese entry.
* **Login endpoints have their own rate limit.**  A new `limit_req_login`
  zone (20 submissions a minute per address after a burst of 10) counts POSTs
  to `wp-login.php`, `xmlrpc.php`, XenForo `/login`, `/lost-password`,
  `/register` and `admin.php?login`, Chevereto `/login`, `/signup` and
  `/account/password-forgot`, and Flarum `/login`, `/register`, `/api/token`
  and `/api/forgot`.  Verified from a second machine: 40 WordPress login
  POSTs give 11 answers and 29 `429`; page views and other POSTs are not
  counted.  Loopback stays exempt.
* **Redirects and per-visitor errors expire quickly.**  XenForo and Chevereto
  guest caches kept 302/303 for an hour ("latest post", "what's new"); they
  now keep 301 for 1 h and 302/303 for 1 m.  A XenForo 403 is not stored.
* **Proxy includes.**  `proxy_cdn.conf` sends no `Cookie`/`Authorization` to
  the origin and hides `Set-Cookie` (a member's request could otherwise store
  a private attachment for 182 days).  `xf_proxy_pass.conf` uses the same
  guest maps as the FastCGI path, no longer stores a response that sets a
  cookie, never serves a stale 500 and keeps a 404 for 1 m instead of 2 h.
  `proxy_non_php.conf` and `proxy_ws.conf` pass `$php_http_host` instead of
  the raw `Host` header.  All proxy includes set `expires off` (the
  http-level map stamped `max-age=31536000` on proxied downloads) and pass
  `Early-Data`.
* **Smaller items.**  `X-Content-Type-Options: nosniff` on XenForo and Flarum
  static files; `max_size=16g` on the Chevereto cache zone;
  `wp-content/ai1wm-backups/` joins the blocked backup directories.

Not changed: no `limit_conn` (a shared NAT address can legitimately hold many
connections); HSTS stays `includeSubDomains; preload`; `h5bp/tls/http3.conf`
is unchanged; the XenForo cookie prefix is assumed to be `xf_`.

### Local fork changes (November 13, 2026, 1.6.25)

Validated on the Ubuntu 26.04.1 audit host with WordPress 7.1.4, XenForo
2.3.13 and Chevereto 4.5.9, both on a fresh deploy and after
`setup.sh --optimize`.  Pair with ubuntu-setup-script 1.21.2.

* **Host-header cache poisoning closed.**  Guest caches key on `$host`, but
  PHP received the raw `Host` header as `HTTP_HOST`.  `Host:
  wp.test.local:8443` on the 443 listener shared the normal cache entry and
  WordPress answered with a cacheable 301 to itself; XenForo rendered the
  page with the wrong base URL.  `http.d/fastcgi_host.conf` passes
  `$php_http_host` to FastCGI: the header only when it is exactly `$host` or
  `$host:<public port>`, otherwise `$host`.  `custom.d/php_public_port.map`
  declares a NAT/load-balancer port that differs from the local listener.
  `snippets/fastcgi-php.conf` sets `HTTP_HOST` from it, so a request cannot
  choose the host PHP sees independently of the cache key.
* **XenForo API and OAuth responses stay out of the guest cache.**
  `//api/`, `/Api/` and `/?api/` with `XF-Api-Key` were stored.  The URI
  maps are case-insensitive and slash-tolerant, and a new `$xf_api_request`
  map (also covering `XF-Api-User` and `Authorization`) is folded into
  `$nocacheuri` and repeated on the FastCGI and proxy bypass lines.  The
  same header test is applied to Flarum (`Authorization`).
* **Backup and hidden PHP files are no longer downloads.**
  `/wp-config.php.save`, `/wp-config.txt`, `/backup.zip`,
  `/src/config.php.save` and `/app/env.php.save` returned 200.
  `h5bp/location/security_backup_files.conf` blocks PHP below dot paths and
  every `.php*` suffix before the PHP location.  `security_root_archives.conf`
  blocks archives and dumps in an application document root only, so a
  download or static vhost keeps serving `/release-1.2.zip` and nested
  uploads stay reachable.
* **WordPress guest cache: REST and nonce traffic bypass it.**  A
  cookie-authenticated REST call (`X-WP-Nonce`) or `?rest_route=` could be
  stored; both now bypass.  URI prefixes accept repeated slashes and any
  case (`//wp-json/`, `/WP-Admin/`), matching how WordPress normalises the
  path.  Chevereto's no-cache map gets the same treatment.
* **TLS early data is visible to the application.**
  `snippets/fastcgi-php.conf` passes `HTTP_EARLY_DATA` from
  `$ssl_early_data` with `if_not_empty`; the strict TLS policy passes
  `Early-Data` to proxied applications, so a replayable request can be
  answered with 425.
* **Smaller corrections.**  `sample_chev.conf` no longer lets the
  `composer.json`/`.gitignore` rule match unrelated names; XenForo's
  `admin.php`/login/account locations and Flarum's API/login locations keep
  the root-archive deny; the proxy and FastCGI cache bypass lines agree on
  header-authenticated clients.

### Local fork changes (November 13, 2026, 1.6.24)

* **`/script.php/anything` no longer bypasses the PHP deny rules.**  The PHP
  locations match `[^/]\.php(/|$)`, but the deny rules here and in the vhost
  templates end in `\.php$`, so a PATH_INFO suffix skipped them and the file
  was executed: `/wp-config.php/x`, `/wp-admin/install.php/x`,
  `/xmlrpc.php/x` (WordPress), `/src/config.php/x` (XenForo),
  `/app/env.php/y` and PHP below the writable `content/` (Chevereto).
  `h5bp/php_wp.conf`, `php_xf.conf`, `php_chev.conf` and
  `php_chev_cache.conf` now start with `location ~ \.php/ { return 404; }`.
  None of the three applications routes through PATH_INFO; `h5bp/php.conf`
  (generic applications) is unchanged.
* **XenForo: no PHP below `/data`, `/js`, `/styles`, `/src`, `/library`.**
  `/data/anything.php` was executed (the directory is writable by XenForo).
  `h5bp/xf2.conf` returns 404 for PHP in those directories.
* **XenForo guest-cache key can no longer be forged with a cookie.**  The
  key appended the raw `xf_style_variation` cookie to `$request_uri`, so
  `GET /` with `xf_style_variation=threads/x.1/` produced the key of
  `/threads/x.1/` and stored the forum index there for every guest.  New
  maps in `http.d/fastcgi_cache.conf` (`$xf_key_variation`, `$xf_key_style`,
  `$xf_key_language`) pass only well-formed values, and the keys in
  `php_xf.conf`, `php_xf_proxy.conf` and `xf_proxy_pass.conf` separate every
  part with `|`.  Style id, language id and the gzip variant are now part of
  the repository key (provisioning used to add them).
* **Error responses are really not cached.**  `fastcgi_cache_valid` is
  first-match in file order, so `500 502 503 504 0s` after `any` was never
  reached and a 5xx was cached for the `any` TTL.  The line now comes first
  in `php_xf.conf`, `php_xf_proxy.conf`, `php_chev_cache.conf` and
  `php_flarum.conf`.
* **Shorter negative TTLs.**  XenForo 404: 24 h -> 1 min (a "not found" for
  the next post or member id outlived its creation), 301: 24 h -> 1 h.
  Chevereto 404/410: 1 h -> 5 min.
* **`$guest_cache_enc` in the WordPress and Chevereto cache keys.**  When
  PHP compresses a document root's output (`zlib.output_compression`;
  setup.sh 1.21.0 writes that per root) the cache stores the gzip page and
  a hit is sent as is: 0.12 ms of CPU instead of about 1 ms to compress it
  again, 14.8k -> 67k req/s for a cached WordPress page on a 16-thread host.
  Without PHP compression the token only splits the entry in two.
* **Chevereto: `USER_SELECTED_LANG` bypasses the guest cache**, so a visitor
  who picked a language neither receives nor fills the shared page.
* **`open_file_cache_valid 1h` -> `30s`, `inactive 2h` -> `5m`.**  A cached
  descriptor is not re-checked until `valid` expires, so a replaced avatar or
  plugin asset was served stale, or cut to its old length, for up to an hour
  under a cache-busted URL the browser then keeps for a year.
* **Chevereto images keep `nosniff` and HSTS** (`sample_chev.conf`; the
  `add_header` in that location dropped the server-level set).
* **`sample_php.conf`:** `try_files ... /index.php?$is_args$args` produced
  `/index.php??a=1`; now `/index.php$is_args$args`.

### Local fork changes (November 13, 2026, 1.6.23)

* **Cached guest pages no longer replay another visitor's cookies.**  The
  XenForo and Chevereto guest caches stored the response of whoever asked
  first with `fastcgi_ignore_headers ... Set-Cookie` and sent it, cookie
  included, to every later guest: all XenForo guests received the same
  `xf_csrf` cookie and all Chevereto guests the same `PHPSESSID` (one shared
  PHP session and one `auth_token`).  Angie cannot hide a header
  conditionally, so the PHP include is now two locations:
  * `location ~ \.php` serves members, POSTs and no-cache URIs.  It has no
    cache and passes `Set-Cookie` untouched.
  * a named location (`@xf_guest_cache`, `@chev_guest_cache`) serves GET/HEAD
    from a visitor without a session/login cookie on a cacheable URI.  It
    caches and sets `fastcgi_hide_header Set-Cookie`.

  The PHP location hands a request over with
  `if ($xf_guest_cacheable) { return 418; }` and a server-level
  `error_page 418 = @xf_guest_cache;` (`return` is the one safe use of `if`;
  the decision itself is still a `map`).  New maps in
  `http.d/fastcgi_cache.conf` and `http.d/fastcgi_cache_chev.conf`:
  `$guest_cache_method`, `$xf_guest_cookie`, `$xf_guest_cacheable`,
  `$chev_guest_cookie`, `$chev_guest_cacheable`.
* **XenForo (`h5bp/php_xf.conf`).**  Include it once, at the server level (a
  named location is not allowed inside another location; use `h5bp/php.conf`
  there).  XenForo is built for cookie-less cached pages: `XF.KeepAlive`
  POSTs to `/login/keep-alive` when the `xf_csrf` cookie is missing and
  installs a fresh token in every form.  `$nocacheuri` now also lists the
  routes without friendly URLs (`/index.php?login/...`), `/api` and
  `/connected_account.php`.  `h5bp/php_xf_proxy.conf` (css.php, proxy.php,
  attachments, sitemap) hides `Set-Cookie` as well.
* **Chevereto.**  `h5bp/php_chev.conf` is now the plain, never-cached PHP
  location and may stay nested (the template nests it for `/dashboard` and
  `/update`).  The guest cache moved to the new `h5bp/php_chev_cache.conf`,
  included once at the server level; `sample_chev.conf` does that.  **An
  existing Chevereto vhost keeps working but serves guests uncached until its
  server-level `include h5bp/php_chev.conf;` is changed to
  `include h5bp/php_chev_cache.conf;`** (`setup.sh` 1.20.8 does it during
  `--optimize`).  Chevereto embeds the session's `auth_token` in every page
  and has no client-side refresh, so a visitor that owns a `PHPSESSID` (any
  uncached page creates one: `/`, `/login`, `/upload`, `/json`) is always
  rendered by PHP; only cookie-less requests are answered from the cache.
  **Do not use the cache include on a site that allows guest uploads:** a
  cookie-less guest on a cached page has no valid token, so the first upload
  from that page is rejected until the page is reloaded (measured).  Keep
  `h5bp/php_chev.conf` at the server level there; `setup.sh` 1.20.8 decides
  this from the site's `guest_uploads` setting.
  `$nocacheuri_chev` gains `/api`, `/captcha-verify`, `/update`, `?lang=` and
  the home page with a query string.  PHP responses now also keep the
  security headers of `basic.conf`.
* **WordPress is unchanged.**  `h5bp/wordpress_cache.conf` never ignored
  `Set-Cookie`, so a response that sets a cookie is not stored at all
  (verified with a plugin that sets a per-visitor cookie: three requests,
  three MISSes, three different values).
* Verified on Angie 1.12.4 with XenForo 2.3.13, Chevereto 4.5.9 and WordPress
  7.1.4 (`tests/stress-site/guest-cache-cookie-test.sh` in
  ubuntu-setup-script, 61 checks): cached pages carry no `Set-Cookie` on MISS,
  HIT and STALE; login, logout, failed login and POSTs keep their cookies;
  member pages are never stored; throughput is unchanged.
* Not changed, same pattern: `h5bp/php_flarum.conf`, `h5bp/xf_proxy_pass.conf`
  and `h5bp/proxy_cdn.conf` still ignore `Set-Cookie` without hiding it.

### Local fork changes (November 11, 2026, 1.6.22)

* **Malformed upload-accept URLs are answered with 404, without error-log
  noise.**  A browser extension or broken uploader markup resolves the
  `<input type=file accept=".aac,.apng,...">` list as a relative URL, so
  XenForo thread pages receive requests such as
  `/threads/2393063/.aac,.apng,...,.webp`.  The dotfile rule
  (`location ~* /\.(?!well-known/) { deny all; }`) correctly blocked them
  but logged `access forbidden by rule` at error level for every hit.  A new
  regex location placed immediately before the dotfile rule answers 404 for
  the exact `.<ext>(,.<ext>)+` shape.  Verified on Angie 1.12.4: the
  accept-list path returns 404 with no error entry, while `/.git/config`
  still returns 403 and is logged.

### Local fork changes (November 10, 2026, 1.6.21)

* **Dynamic compression level 4.** `http.d/brotli_conf` ships
  `brotli_comp_level 4` and `h5bp/web_performance/compression.conf`
  `gzip_comp_level 4` (both were 5).  Measured on an 8-vCPU XenForo origin
  per 130 KB member page: Brotli 5 = 5.3 ms of Angie CPU, 4 = 2.7 ms,
  3 = 1.5 ms for 21 / 23 / 24 KB on the wire; gzip 5 = 3.1 ms, 3 = 1.9 ms.
  Level 4 halves the compressor's CPU for 10% more bytes.  `setup.sh`
  1.15.0 writes the same levels (3 on 1-2 CPU hosts) on `--optimize`.
* Host names, LAN addresses and user names were removed from the changelog
  and README.

### Local fork changes (November 09, 2026, 1.6.20)

* **No FastCGI upstream keepalive cache.** `upstream local_php` no longer
  carries `keepalive 64`, and `h5bp/php*.conf` sets `fastcgi_keep_conn off`.
  An idle FastCGI connection occupies one PHP-FPM worker (FPM waits on that
  socket for the next request), and the cache is per Angie worker, so 16
  idle connections pinned all 16 workers on an 8-vCPU live XenForo origin.  A
  request that landed on an Angie worker without a cached connection waited
  for the upstream `keepalive_timeout` (60 s default): 4-7 of every 64
  non-cacheable `/login` requests took 60-112 s.  Without the cache, 3 x 128
  requests measured p99 33-38 ms and max 93 ms (p50 unchanged at 24-25 ms).
  `setup.sh --optimize` 1.14.1 removes the directive from adopted hosts.

### Local fork changes (November 09, 2026, 1.6.19)

* **XenForo PHP responses keep the security headers.** `add_header` inside
  a location replaces the whole server-level set, so the `X-5m-Cache` /
  `X-1h-Cache-Status` headers in `h5bp/php_xf.conf` and
  `h5bp/php_xf_proxy.conf` silently dropped `Strict-Transport-Security` and
  `Referrer-Policy` from every XenForo page (measured on a fresh `app=xf`
  vhost: no HSTS on `/`). Both includes now re-include
  `h5bp/security/strict-transport-security.conf` and
  `h5bp/security/referrer-policy.conf` inside the location.
* **`/account/avatar` and `/account/banner` upload limit works.**
  `h5bp/xf2.conf` declared `location /account/(avatar|banner)` as a prefix
  location, which matches the parentheses literally and never fired; it is
  now `location ~ ^/account/(avatar|banner)`, so the 5 MB
  `client_max_body_size` applies to avatar uploads.
* Existing hosts receive both through `setup.sh --optimize` 1.12.0, which
  also repairs hand-maintained copies of the include.

### Local fork changes (November 09, 2026, 1.6.18)

* **Access logging is disabled by default for performance.** The 1.6.17
  change enabled a buffered access log; that is reverted. `error_log` remains
  enabled, and the deny rules from 1.6.17 are unchanged. Re-enable a buffered
  log per host when a forensic trail is required:
  `access_log /var/www/logs/angie/access.log main buffer=64k flush=5s;`

### Local fork changes (November 09, 2026, 1.6.17)

* **WordPress and sensitive-file hardening is now on by default.**
  - `h5bp/location/security_file_access.conf` blocks dotfiles (except
    `/.well-known/`), `wp-config.php`, `readme.html`, `license.txt`,
    `xmlrpc.php`, `wp-admin/install.php`, `wp-trackback.php`, `.env`,
    composer manifests, plugin backup directories and database/archive dumps.
  - `h5bp/php_wp.conf` refuses to execute PHP from `uploads`, `upgrade`,
    `cache`, `backup*`, `wpvividbackups`, `aiowps_backups` and
    `backup-migration-*`. The deny rule is placed before the generic PHP
    location because regex locations match in file order.
  - `h5bp/basic.conf` enables the existing `Permissions-Policy` header.
  - `angie.conf` writes a buffered access log
    (`/var/www/logs/angie/access.log main buffer=64k flush=5s`) instead of
    `access_log off`, so an intrusion can be investigated. logrotate already
    covers `/var/www/logs/*/*.log`.
* Existing hosts receive all four through `setup.sh --optimize`, which syncs
  this tree before applying the hardware profile.

### Local fork changes (November 08, 2026, 1.6.16)

* **The deployer moved to `ubuntu-setup-script`.** `scripts/nginx_conf.sh` was
  merged into `setup.sh` as `deploy_angie_tree()` so a fresh install,
  `--optimize` and the new `setup.sh --sync-angie` run one implementation.
  This repository now contains configuration only; use
  `setup.sh --sync-angie` (or a new install) to deploy the tree and apply the
  hardware profile.

### Local fork changes (November 05, 2026, 1.6.15)

* **The remaining guest caches no longer accept a stale 500.** The 1.6.13
  fix covered WordPress and XenForo, but `h5bp/php_chev.conf`,
  `h5bp/php_flarum.conf` and `h5bp/php_xf_proxy.conf` still listed
  `http_500` in `fastcgi_cache_use_stale` and cached every response for
  15s/5s through `fastcgi_cache_valid any`. All three now use
  `fastcgi_cache_valid 500 502 503 504 0s;` and no longer serve a stale 500.
  `setup.sh --optimize` upgrades these files in place on existing hosts.

### Local fork changes (November 05, 2026, 1.6.14)

* **FastCGI and XenForo-proxy cache fills no longer stage through a temp
  path.** `http.d/fastcgi_cache.conf`, `http.d/fastcgi_cache_chev.conf` and
  `http.d/xf_proxy_cache.conf` now set `use_temp_path=off`, matching
  `http.d/proxy_cache.conf`. Angie writes each cache file directly into its
  cache directory instead of creating a temp file and renaming it, removing an
  extra write and metadata operation on every cache fill. `setup.sh
  --optimize` rewrites the zone/max_size values in place and preserves the new
  option.

### Local fork changes (November 04, 2026, 1.6.13)

* **Never cache 5xx responses in the WordPress and XenForo guest caches.**
  A transient PHP/DB failure could fill `fastcgicache` with a 500 page, and
  `fastcgi_cache_use_stale ... http_500` then kept serving that stale error
  after the application recovered. Both `fastcgi_cache_valid 500 502 503 504
  0s;` and the removal of `http_500` from `fastcgi_cache_use_stale` are now in
  `h5bp/wordpress_cache.conf` and `h5bp/php_xf.conf`. `setup.sh --optimize`
  upgrades existing deployments in place.

### Local fork changes (November 04, 2026, 1.6.12)

* Removed legacy/unused files: upstream demo pages `v3.html`, `ua.html`,
  `503.html`; checked-in sample TLS keys under `h5bp/tls/` and `ssl/default/`;
  superseded `sample_basic_php.conf`, `sample_psi.conf`,
  `sample_pingvin_proxy.conf` and `sample_proxy_pass.conf`; and the stale
  upstream GitHub workflows that referenced the old `nginx.conf` and deleted
  `test/vhosts` tree.
* `scripts/nginx_conf.sh` now deletes those legacy files from existing
  `/etc/angie` deployments during the next sync.

### Local fork changes (November 04, 2026, 1.6.10)

* Moved the PHP-FPM pool templates (`www_81.conf` … `www_85.conf`),
  `custom_dan.ini` and `php-fpm-limits.conf` to
  `ubuntu-setup-script/configs/php/`. PHP-FPM is not Angie configuration and
  the Angie repo should only contain the Angie/Nginx tree.
* `scripts/nginx_conf.sh` now syncs only Angie configuration. It removes old
  PHP-FPM files from `/etc/angie/scripts` during upgrades, so existing hosts
  are cleaned automatically.

### Local fork changes (November 04, 2026, 1.6.9)

* Moved `scripts/auto_tune.sh` out of this repository. Hardware-aware Angie
  and PHP-FPM tuning now lives in `ubuntu-setup-script/setup.sh` and is shared
  by the installers and the new `setup.sh --optimize` command.
  `scripts/nginx_conf.sh` is again a pure config deployer: it syncs, creates
  directories, validates and reloads. This removes the duplicate tuning path
  and lets `--optimize` tune an existing Angie install without a repo sync.
* Removed per-request `PHP_ADMIN_VALUE open_basedir` from `php_wp.conf` and
  `php_flarum.conf`. PHP-FPM retains admin values in a worker across requests,
  so a WordPress request could impose `/var/www/example.com/public/` on the next
  unrelated vhost served by that worker. This caused `open_basedir` warnings
  and 500s on a shared pool. Dedicated pools should use
  `php_admin_value[open_basedir]` instead.

### Local fork changes (November 04, 2026, 1.6.8)

* Added `scripts/auto_tune.sh`, called by `scripts/nginx_conf.sh` after every
  sync. It derives Angie `worker_rlimit_nofile`, `worker_connections`, FastCGI
  buffers, PHP upstream keepalive, TLS session cache, open-file caches,
  request-limit zones and every FastCGI/proxy cache size from CPU count, RAM,
  free disk and the NVMe/SSD/HDD class. Validated on 1..48 vCPU and
  1..128 GB RAM profiles; `angie -t` runs before the reload.
* PHP-FPM pool timeouts are 300 s (was 100 s), matching Angie's 360 s
  `fastcgi_read_timeout`. A first XenForo install rebuild previously exceeded
  100 s and reported "build processes did not complete".
* `nginx_conf.sh` creates `custom.d/`, runs `systemctl daemon-reload` before
  reloading, and no longer emits ShellCheck SC2043. `auto_tune.sh` keeps
  `fastcgi_busy_buffers_size` below the total FastCGI buffer pool.
* Replaced the three WordPress cache `if` blocks with a chained `map` in the
  new `http.d/wordpress_cache_map.conf`. Anonymous GETs still MISS then HIT;
  logged-in cookies, POSTs, `/wp-admin`, `/wp-login`, `/wp-cron` and
  `/wp-json` still bypass. Removed the dead `$302_method` `if` from
  `sample_psi.conf`. The Pingvin sample keeps one access-control `if` because
  it must emit `return 444`; `map` cannot produce a response.

### Local fork changes (November 03, 2026, 1.6.4)

* Added `h5bp/wordpress_cache.conf`: a cookie-aware guest full-page cache.
  Anonymous GET/HEAD responses are cached for 60 s; logged-in users, POSTs,
  `wp-admin`, `wp-login`, `wp-cron` and `wp-json` bypass the cache. The
  `sample_wordpress.conf` template includes it.
  Live 16 vCPU VPS measurement: 242 req/s uncached -> 9,972 req/s cached
  (p50 4.4 ms, p99 8.3 ms); a 3-minute soak held 165,855 req/s on the cached
  stress page with no socket errors.
* Removed the unused `scripts/install_angie.sh`. Angie package installation
  belongs to `ubuntu-setup-script/setup.sh`; this repository owns Angie/Nginx
  and PHP-FPM configuration plus the config deployer.

### Local fork changes (November 03, 2026, 1.6.3)

* `scripts/cloudflare.sh` is now safe to run unattended: both Cloudflare IP
  lists are validated, the include is generated in a temporary file, the old
  file is kept if a download fails, and Angie is reloaded only after
  `angie -t` succeeds (`set -Eeuo pipefail`, curl retries/timeouts).
* Removed the unused `scripts/install_angie.sh`. Angie package installation
  belongs to `ubuntu-setup-script/setup.sh`; this repository owns Angie/Nginx
  and PHP-FPM configuration plus the config deployer.

### Local fork changes (November 03, 2026, 1.6.1)

* Angie access logging is disabled everywhere; only `error_log` is written.
  Removed per-vhost `access_log` directives from all templates and the stress
  site. This removes the largest source of disk I/O and log volume on busy
  sites.
* Dynamic PHP responses no longer inherit static `expires`/`Cache-Control`
  headers; every PHP location sets `expires off`.

### Local fork changes (November 03, 2026, 1.6.0)

* All Angie, PHP-FPM, Node.js and Elasticsearch logs now live under
  `/var/www/logs/<service>/`; vhost templates and `angie.conf` use the new
  paths. `scripts/www_*.conf` use a single `/var/www/logs/php/php-fpm.log`.
* FastCGI now uses the Unix socket `/run/php/php-fpm.sock`; the `local_php`
  upstream was updated accordingly. Live test: ~+10% PHP throughput and lower
  p99 than loopback TCP.
* `scripts/nginx_conf.sh` no longer copies source ownership into `/etc/angie`
  (root-owned, 0644/0755), excludes the shared sample private key and test
  tree, generates a unique default self-signed certificate per host, and
  normalises log modes to 0640.
* `scripts/limit_nofile.conf` and `scripts/php-fpm-limits.conf` set
  `UMask=0027`.
* `custom_dan.ini`: central `error_log`, `display_errors=Off`, secure session
  cookies, and only `show_source,phpinfo` disabled (keeps
  `system`/`passthru`/`exec` for Chevereto/Lychee/WordPress media plugins).
* Smaller large-site buffers: `client_header_buffer_size 16k`,
  `large_client_header_buffers 4 32k`, `gzip_buffers 32 8k`.
* Added `worker_shutdown_timeout 30s` for clean reloads/upgrades.
* Templates with fixed log names now use per-domain log names.

### Local fork changes (November 03, 2026)

* Angie/Nginx runtime tuning validated on Ubuntu 26.04:
  * `worker_connections` 65535 (was 300000)
  * `resolver 127.0.0.53 1.1.1.1 8.8.8.8` (systemd-resolved first)
  * global `limit_rate` disabled; per-vhost limits remain
  * FastCGI keepalive 64 (was 3)
* PHP FastCGI: 128×32k buffers, 2m busy buffer, 16m temp file limits,
  and correct `PATH_TRANSLATED`.
* TLS: session tickets and 0-RTT early data disabled by default.
* Added `snippets/fastcgi-php.conf` for PHP vhosts.
* Enabled the safe optional configs as `.conf` files: FastCGI cache,
  XenForo proxy/WebSocket/cache, proxy cache, per-IP rate limiting, referer
  map. Module-dependent snippets remain disabled.
* Rate limiting: loopback exempt, 100 GET/s and 30 POST/HEAD/s, `429`
  status, warning log level.
* `gzip_static on` enabled.
* `scripts/nginx_conf.sh` creates cache directories under `/home` owned by
  `www-data`, removes old setup.sh/pre-refactor filenames, and supports a
  local `CONFIG_SOURCE_DIR` checkout.
* PHP-FPM/php.ini configuration now lives here and is used by setup.sh:
  `scripts/www_81.conf` … `scripts/www_85.conf`, `scripts/custom_dan.ini`
  and `scripts/php-fpm-limits.conf`.
* Added `sample_php.conf` and `sample_node.conf` vhost templates so setup.sh
  contains no inline Angie config.
* Repaired template defects (duplicate includes, `;;`, missing log dirs,
  renamed proxy include). Moved HTTP/3 to `h5bp/tls/http3.conf` as a snippet.
* `example.com.conf` now uses the embedded self-signed certificate by default.
* Moved non-Angie/Nginx/PHP-FPM files to `ubuntu-setup-script`:
  `basic_setup.sh`, `diff_configs.sh`, `cpufrequtils`, `dns_servers.conf`,
  `limits.conf`, `sysctl.conf`, and `mariadb_server.cnf`.
  This repository now contains only Angie/Nginx and PHP-FPM configuration.

### 5.0.1 (July 23, 2023)

* Set `ssl_prefer_server_ciphers` to `off`
  [https://github.com/h5bp/server-configs-nginx/pull/328]
* Add `browsing-topics` to `Permissions-Policy` header
  [https://github.com/h5bp/server-configs-nginx/pull/323]
* Improve README docs
  [https://github.com/h5bp/server-configs-nginx/pull/333]
* Improve inline comments

### 5.0.0 (December 05, 2022)

* 🎉 Significant improvement on `Cache-Control` definition and usage
  * `Cache-Control` boilerplate with extensive control
    [https://github.com/h5bp/server-configs-nginx/pull/319]
  * Switch to a proper `no-cache` directive on cache expiration config
    [https://github.com/h5bp/server-configs-nginx/pull/314]
* Reorder and improve cache expiration `expires` map
  [https://github.com/h5bp/server-configs-nginx/pull/324]
* Drop `image/avif-sequence` MIME-type
  [[4bc5275](https://github.com/h5bp/server-configs-nginx/commit/4bc5275d5a3fdb34e6298240db7215c3270a916e)]
* Improve inline comments.

### 4.2.0 (February 24, 2022)

* Extend media, font and default cache TTL to 1 year
  [[4a22965](https://github.com/h5bp/server-configs-nginx/commit/4a229657fdad9c039529314aed0fc0ae17480829)]
  [[3869706](https://github.com/h5bp/server-configs-nginx/commit/3869706922bf4897d20c5cc35817a1a4107d7623)]
* Add compression support for `.ico` files
  [[537a022](https://github.com/h5bp/server-configs-nginx/commit/537a0229a1bfa89ebc983aa0d78b62cb6998a997)]
* Dropped legacy and non web related file types
  [[a961768](https://github.com/h5bp/server-configs-nginx/commit/a9617688fc921e728d5dcd044db9327aa50ede79)]
  [[175cc52](https://github.com/h5bp/server-configs-nginx/commit/175cc52e3fbd75628021df55f61f25cadca8e45c)]

### 4.1.0 (October 28, 2021)

* Add support for custom values import
  [[fbdaa3f](https://github.com/h5bp/server-configs-nginx/commit/fbdaa3f867f3c8e1926df6bfe5943bfe57926ef5)]

### 4.0.0 (July 31, 2021)

* ⚠️ **Breaking**: End of support for Internet Explorer (`X-UA-Compatible` and `X-XSS-Protection` headers)
  [[4556277](https://github.com/h5bp/server-configs-nginx/commit/4556277ced27fdb96874bf14d3ffe59925c7fc41)] 
  [[836467c](https://github.com/h5bp/server-configs-nginx/commit/836467c8b57ab6788745c441fb31046ca11384e3)]
* 🎉 Security first! Modernize TLS configuration
  [[688348a](https://github.com/h5bp/server-configs-nginx/commit/688348a5fd991fcbe1a535e51056c420a81c9ae7)]
* 🎉 Security first! Refresh policies-related headers usage
  * Add Cross Origin Policies headers (COOP/COEP/CORP)
    [[25a569d](https://github.com/h5bp/server-configs-nginx/commit/25a569d97d9634497498a4a387f1784269d998bb)]
  * Add `Permissions-Policy` header
    [[36310b9](https://github.com/h5bp/server-configs-nginx/commit/36310b927b167ef8561dc6407ab9707038b804c7)]
  * Make `Content-Security-Policy` disallow 'object-src' by default
    [[8600df1](https://github.com/h5bp/server-configs-nginx/commit/8600df101823e9fe71e4b13a4dfa4009726929b4)]
* Add mime-type `image/jxl`
  [[b9ef881](https://github.com/h5bp/server-configs-nginx/commit/b9ef881d62311ff7b2555472135529d07483bab6)]
* Improve inline comments.

### 3.3.0 (January 6, 2021)

* Add mime-type `image/avif` and `image/avifs`
  [[a9aea70](https://github.com/h5bp/server-configs-nginx/commit/a9aea7038cc3c672eea0794e8af1640fd01ebc99)]
* Add mime-type `image/apng`
  [[ba4967f](https://github.com/h5bp/server-configs-nginx/commit/ba4967f99ea655cdf150b56b06ed390a79b555fc)]
* Improve inline comments.

### 3.2.0 (April 14, 2020)

* Stricter default for Referrer Policy `strict-origin-when-cross-origin`
  [[e0724b8](https://github.com/h5bp/server-configs-nginx/commit/e0724b814952f6aee3c09dd578480c9c143955ae)]
* Revert: drop `Cache-Control: no-transform` usage
  [[bc39e4c](https://github.com/h5bp/server-configs-nginx/commit/bc39e4c07d23edfc0acd3c11de88e95af5880eee)]
* Rewrite, improve and update a large part of the documentation
  [[0af3052](https://github.com/h5bp/server-configs-nginx/commit/0af305283f99abfc85e4395201ffadc7de975d4b)]
  [[177a5e9](https://github.com/h5bp/server-configs-nginx/commit/177a5e94a60d9c27a8831a1d63211ffe6f6a83a3)]
  [[5ca3aed](https://github.com/h5bp/server-configs-nginx/commit/5ca3aed56c83a0f80c88cc85b66abf9b118557ee)]
  [[bb2a30c](https://github.com/h5bp/server-configs-nginx/commit/bb2a30caccd240bab3baa511c25152117961bd09)]
  [[5ca3aed](https://github.com/h5bp/server-configs-nginx/commit/5ca3aed56c83a0f80c88cc85b66abf9b118557ee)]
* Ensure the presence of security headings where expected
  [[4168940](https://github.com/h5bp/server-configs-nginx/commit/41689406c87990eb8c6200a62b1baa7c1705dd31)]
  [[3615dfa](https://github.com/h5bp/server-configs-nginx/commit/3615dfa351c54e724f17737643e6ecbe7836d06c)]
  [[98de990](https://github.com/h5bp/server-configs-nginx/commit/98de990c1c572354fc2d3f8c7f30940e3af9cdf0)]
* Remove non-ASCII character from config files
  [[d2f5972](https://github.com/h5bp/server-configs-nginx/commit/d2f597235a1d384cf1d69cb51a74c22755c0c11c)]
* Improve inline comments.

### 3.1.0 (May 19, 2019)

* Drop `Cache-Control: no-transform` usage
  [[282d979](https://github.com/h5bp/server-configs-nginx/commit/282d979af40f34dccb852df9dcbecd42b899ef18)]
* Disable cache expiration for empty content-type resources
  [[c73d1ef](https://github.com/h5bp/server-configs-nginx/commit/c73d1efb60e834c57c6343745415c4b58418c934)]
* Remove Content-Security-Policy from `basic.conf` includes
  [[29ff09a](https://github.com/h5bp/server-configs-nginx/commit/29ff09ac950d40dd525e1b438ab2ecaf0a4be96f)]
* Improve default Content-Security-Policy values
  [[276af8d](https://github.com/h5bp/server-configs-nginx/commit/276af8da7bdf7c7d3708bbe5190092194b307789)]
* Add more common DNS resolver addresses to default `resolver`
  [[28874c3](https://github.com/h5bp/server-configs-nginx/commit/28874c33f0e778fc7687f5b3926590ce09e06c98)]
* Pre-compressed content usage config files
  [[8db768b](https://github.com/h5bp/server-configs-nginx/commit/8db768bd61094ad814bb56b8a2a560ccc416aef0)]
* Improve inline comments.

### 3.0.1 (March 09, 2019)

* Use regexp in MIME-types based maps
  [[d65cd97](https://github.com/h5bp/server-configs-nginx/commit/d65cd977618ede702f15e084cb0f4a152e204935)]
  [[db1601f](https://github.com/h5bp/server-configs-nginx/commit/db1601f6064fd7d3d822618cf2e069a6b0cb8e9f)]
* Fix SVGZ compression handling
  [[cec616a](https://github.com/h5bp/server-configs-nginx/commit/cec616a103345ccef418a16549adee60f650cf52)]
* Add Referrer-Policy for html document by default
  [[f600128](https://github.com/h5bp/server-configs-nginx/commit/f600128203e6319d6f3ce02e2538bf65b0ed01ea)]

### 3.0.0 (February 12, 2019)

* ⚠️ **Breaking**: Drop support for Nginx version < 1.8.0
  [[1f5d635](https://github.com/h5bp/server-configs-nginx/commit/1f5d6359be53e90b634ea0451b121cfbeffa4b63)]
* ⚠️ **Breaking**: Switch from `sites-enabled`/`available` to `conf.d`
  [[306af36](https://github.com/h5bp/server-configs-nginx/commit/306af367e97a5f177b8bc479cef416fef2508732)]
* ⚠️ **Breaking**: Refactor `h5bp/` directives to strict atomic structure
  [[496af1c](https://github.com/h5bp/server-configs-nginx/commit/496af1cfd535d472d8bbd2db0a322f988803741b)]
  [[2d13505](https://github.com/h5bp/server-configs-nginx/commit/2d135053cbd96e1e74884e4395c3163b8a39602f)]
* ⚠️ **Breaking**: Refactor and modernize TLS/SSL directives
  [[1b2b4eb...d2531ac](https://github.com/h5bp/server-configs-nginx/compare/1b2b4eb...d2531ac)]
* ⚠️ **Breaking**: Move common header directives from location directives to mapped values based on MIME-types
  [[6dd4cc2](https://github.com/h5bp/server-configs-nginx/commit/6dd4cc27edafc26e73d8998ab146235774d4abdc)]
* 🎉 Tests! Add tests and configure continuous integration to help community contributions
  [[52e1353](https://github.com/h5bp/server-configs-nginx/commit/52e13535b46ca862d1a51d083d7696eb964fe82b)]
* Replace location block `add_header` directives with `expires` directives
  [[135d093](https://github.com/h5bp/server-configs-nginx/commit/135d093a7505a72810156760b23b1f03e18c8b0a)]
* Support hashed asset names
  [[1b2b4eb](https://github.com/h5bp/server-configs-nginx/commit/1b2b4eb2766e3be99f30c65c86c265fc07edcdad)]
* Update many values in MIME-types table
  [[62dbd41](https://github.com/h5bp/server-configs-nginx/commit/62dbd41aeefb063be761741098a2584f1019f586)]
  [[08272b6](https://github.com/h5bp/server-configs-nginx/commit/08272b63c2c9d0f875480a62caa615fe20387ad7)]
  [[9c6aad8](https://github.com/h5bp/server-configs-nginx/commit/9c6aad83a509cb9dc72cacf17a54281326dd9ca9)]
  [[b244111](https://github.com/h5bp/server-configs-nginx/commit/b244111468ce69218acad08ccc4b79c43f88c8c9)]
  [[94262e7](https://github.com/h5bp/server-configs-nginx/commit/94262e76103a2f69d3f66b4e92c0c0ebb3cd486b)]
  [[b244111](https://github.com/h5bp/server-configs-nginx/commit/b244111468ce69218acad08ccc4b79c43f88c8c9)]
  [[fe7ff95](https://github.com/h5bp/server-configs-nginx/commit/fe7ff95a7fc96315a9022f4d02c11e6264b1bb1c)]
* Remove outdated `inline` script
  [[8a4a1ce](https://github.com/h5bp/server-configs-nginx/commit/8a4a1ce706eb90d820f6a2ccaa23f5f55e6c056e)]
* Improve inline comments and review documentation.

### 2.0.0 (2017-05-06)

- V2.0.0. [AD7six]

- Add defaults to all directives in nginx.conf. [Andy Dawson]

  The reason most of these are changed is already covered by the existing
  doc block

  closes #127


- Updated gzip_types and charset_types. [Tobias Reich]

  … both are now using the same coding convention. Each type in its own row and `text/html` comment at the top (where all comments are placed).

- Added mime types for JPEG-XR, markdown, and CSV. [JoeArizona]

  JPEG-XR: http://www.iana.org/assignments/provisional-standard-media-types/provisional-standard-media-types.xhtml
  Markdown: https://tools.ietf.org/html/rfc7763
  CSV: https://tools.ietf.org/html/rfc7111

- Removed SPDY support as we're using HTTP/2 now.  Ref: df102c6.
  [Pentago]

- Don't need that expires. [Andy Dawson]

- Remove cache-control public and better handle svgz files. [Matthew
  Miller]

  Fixes: #86

  Fixes: #134


- Don't use expire headers in doc examples. [Andy Dawson]

- Use Cache-Control max-age instead of Expires headers. [Alan Orth]

  Cache-Control max-age was introduced in HTTP/1.1 over ten years ago
  and is preferred to Expires. This replaces all expiry dates with an
  equivalent max-age in seconds.

  See: https://developers.google.com/web/fundamentals/performance/optimizing-content-efficiency/http-caching
  See: https://www.mnot.net/blog/2007/05/15/expires_max-age


- Remove references to Cache-Control public. [Alan Orth]

  A previous commit removed some, but missed these. Where a location
  directive was using Expires to set a future expiry in conjunction
  with Cache-Control public, I have replaced the time with an equal
  max-age.

  Furthermore, Google's web performance guide says that "public" is
  implicit if there is a max-age specified.

  See: https://developers.google.com/web/fundamentals/performance/optimizing-content-efficiency/http-caching


- Enable IPv6 for no-default. [Johannes Müller]

- Remove Unnecessary Trailing Semicolon. [0ri0n]

  No need to add a semicolon for the last directive. In addition, having that unnecessary semicolon causes the HSTS tool (https://hstspreload.org/) for getting on the preload list to fail with an error about the semicolon.

- Update ssl_ciphers To Latest Mozilla Intermediate. [0ri0n]

  Updates to latest ciphers list for Mozilla Intermediate, which also adds support for ChaCha20 and Poly1305.

- Always add security-relevant headers to the response, regardless of
  the response code (implements #147) [Leon Klingele]

  From nginx' add_header documentation:
  ```
  add_header Adds the specified field to a response header provided that
  the response code equals 200, 201, 204, 206, 301, 302, 303, 304, or 307.
  ```
  At least for all security-relevant headers this should not be the case
  and the header should always be added.


- Gitignore already tracked. [Edgar Ribeiro]

- Ignore files in sites-enabled. [Edgar Ribeiro]

- Fix missing ; [Edgar Ribeiro]

- Fixed #143 issue: Fix typo. [Bo-Yi Wu]

- Whitespace. [Andy Dawson]

- Add a failing example. [Andy Dawson]

- Show a successful example. [Andy Dawson]

- Now irrelevant. [Andy Dawson]

- Remove access log for probably-not-static files. [Andy Dawson]

  closes #131


- Remove cache-control public. [Andy Dawson]

  Closes #134


- Preload added to ssl.conf. [root]

- Add an ssl no-default example. [Andy Dawson]

  I.e. an example of this:

      -> curl -kI -H "Host: valid.com" https://localhost
      HTTP/1.1 200 OK
      ...
      -> curl -kI -H "Host: invalid.com" https://localhost
      curl: (52) Empty reply from server

  Whether this works or not depends on SNI.


- Updated ssl.exemple.com to use http2 instead of spdy. [Buzut]

  http2 is available in nginx since nginx 1.9.5. Therefor it's better to use the standard.

- Documentation inconsistent with file structure. [Edward Granger]

- Fix capitalization of includeSubDomains. [Chris Chapman]

- Correct syntax for keepalive_timeout. [Alan Orth]

  It doesn't seem to be a fatal error, but the keepalive_timeout
  value actually requires "s" (for seconds). Another occurrence of
  this was fixed in 35434b3361b04beb028f602c78a9331ef4967a0d but
  these slipped through.

  See: http://nginx.org/en/docs/http/ngx_http_core_module.html#keepalive_timeout

  Signed-off-by: Alan Orth


- Fix typo. [Craig Davison]

- Improve comments in nginx.conf. [Craig Davison]

- Single capitalization fix. [Corban Mailloux]

- Change default value in comment. [Craig Davison]

- Specify that keepalive_timeout is in seconds. [Craig Davison]

- Fix format. [Bo-Yi Wu]

  Signed-off-by: Bo-Yi Wu


- Update nginx.conf. [beilharz]

  Typo: sites-available should be sites-enabled

- Add white space for comment. [Bo-Yi Wu]

- Miiiiiiiiiiiiiinor typo fix. [Francisc Romano]

- Updated locations to match h5bp's Apache config. [Kimmo Salmela]

  See https://github.com/h5bp/server-configs-apache/issues/31 for `well-known` change.

- Update media types in `nginx.conf` [Philipp Becker]

- Minor extension of the alphabetical sorting of media types. [Philipp
  Becker]

- Added FreeBSD w/ ZFS performance instructions. [Goran]

  On FreeBSD systems with ZFS, sendfile() is useless as ZFS's caching subsystem (adaptive replacement cache a.k.a ARC) already caches most frequently used files in RAM. Disabling sendfile() avoids redundant data caching.

  References:
  https://calomel.org/nginx.html
  http://blog.vx.sk/uploads/conferences/EuroBSDcon2012/zfs-tuning-handout.pdf

- Update to mozilla's wiki's current intermediate set. [AD7six]

- Fix #113. [St. Isidore de Seville]

- Add an inline documentation link to the sites-enabled documentation
  page. [Eric Andrew Lewis]

- Explain why everything in the sites-enabled folder is included. [Eric
  Lewis]

- Fix misspelling. [Jeff Widman]

- Fix mispelling. [Jeff Widman]

- Fix typo. [Jeff Widman]

- Don't use invalid examples. [Andy Dawson]

  A wildcard subdomain isn't valid syntax for a ACAO header

- Added 'dataready' accept_filter for SSL servers on FreeBSD hosts as
  per 'accept_filter=filter' section of
  http://nginx.org/en/docs/http/ngx_http_core_module.html#listen.
  [Pentago]

  More on FreeBSD's accept filters:
  http://www.freebsd.org/cgi/man.cgi?accf_http
  http://www.freebsd.org/cgi/man.cgi?accf_data

  Also added 'defered' (TCP_DEFER_ACCEPT) socket option to SSL server on Linux hosts and organized/commented both platform directives above the default value.

  Related to https://github.com/h5bp/server-configs-nginx/blob/master/sites-available/example.com#L19


- Fix typo in `inline.sh` [Luke Brookhart]

  `h5bp/basics.conf` => `h5bp/basic.conf`

  Close #97


- Update `CHANGELOG.md` [Cătălin Mariș]

- Map `.manifest` → `text/cache-manifest` media type. [Cătălin Mariș]

  The specification for the manifest file for web applications was
  recently updated¹ and it changed one of the recommended file extensions
  from `.manifest` to the unique `.webmanifest`².

  - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

  ¹ https://github.com/w3c/manifest/commit/0eecadd09074746a657d806131a39e2f7bdc962f
  ² https://github.com/w3c/manifest/issues/346


- Remove vcf → text/x-vcard mapping from mime.types. [Cătălin Mariș]

  Ref: http://www.iana.org/assignments/media-types/text/vcard
  Fix h5bp/server-configs-nginx#92


- README.md: Make minor improvements. [Cătălin Mariș]

- Update `CHANGELOG.md` [Cătălin Mariș]

- Update the list of resources to be compressed. [Cătălin Mariș]

  Ref: https://github.com/h5bp/server-configs-apache/blob/a0c4e1719075bf1d97d92a3b0ad225c7bff5dfab/src/web_performance/compression.conf


- Update `mime.types` [Cătălin Mariș]

  * Reorganized media types and order them alphabetically
  * Include some new media types in order to align with what is provided
    by the Apache configurations.
    https://github.com/h5bp/server-configs-apache/blob/c805353c4142c792267945687309259fc15b2106/src/media_types/media_types.conf


- Update `CHANGELOG.md` [Cătălin Mariș]

- Remove the .manifest → text/cache-manifest mapping. [Cătălin Mariș]

  Four years ago the recommended file extension for AppCache manifest
  files was changed¹ from `.manifest` to `.appcache`. So, even adding
  into consideration the transitional period, it no longer makes sense
  to keep the configurations that ensure that `.manifest` files are
  served with the AppCache required `text/cache-manifest` media type.

  Also, recently, `.manifest` became one of the recommended file
  extensions for web application manifest² files.

  - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

  ¹ https://html5.org/r/5812
  ² http://w3c.github.io/manifest/


- Rename `LICENSE.md` to `LICENSE.txt` [Cătălin Mariș]

  Change made so that the process of opening the `LICENSE` file is
  easier for non-technical people.


- Change media types for `.atom` and `.rss` files. [Sylvain Emery]

  Modify the configurations so that:

   * `.atom` files are served with the `application/atom+xml`¹ media type
   * `.rss` files are served with the `application/rss+xml`² media type

  - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

  ¹ https://www.iana.org/assignments/media-types/application/atom+xml
  ² http://tools.ietf.org/id/draft-nottingham-rss-media-type-00.txt

  Ref: https://github.com/h5bp/server-configs-apache/pull/50#issuecomment-76552855
       https://github.com/h5bp/server-configs-apache/commit/653c461c35a982e757fa94ddd73088f2581a88f9

  Close h5bp/server-configs-nginx#90


- Dropping the eggs. [Pedro de Carvalho]

  removed the blah blah and link to documentation.

- Calling reload nginx by the system scripts. [Pedro de Carvalho]

- Update getting-started.md. [Pedro de Carvalho]

- Added the -s flag to the reload command. [Pedro de Carvalho]

  The nginx documentation advises on using the -s signal to reload configuration.

- Spacing words. [Pedro de Carvalho]

- Add MIME-Types for .xsl files. [Steffen Weber]

  The correct MIME-Type for XSL files is "application/xslt+xml" according to http://www.w3.org/TR/2007/REC-xslt20-20070123/#media-type-registration.

- Add the Mozilla SSL config generator to related projects. [Roland
  Warmerdam]

- Fix minor typos and the capitalization of acronyms. [Drew Hammond]

  Close h5bp/server-configs-nginx#83


- Fix typo in `expires.conf` [Joey Geiger]

  Close h5bp/server-configs-nginx#82.


- Remove include directive in ssl.example.com. [Philipp Becker]

  To include the SSL related directives in the port 80 server block seems to be redundant.
  Because we are redirecting explicit all incoming traffic via port 80 to the HTTPS host on
  port 443 where only the *secure-connection-magic* is happen.

  Maybe I am missing something, but I tested the configuration
  under the following system and encountered no negative side effects:

  **Server**
  * Ubuntu 14.04 LTS
  * Nginx 1.7.7 mainline

  **Client**
  * OS X 10.9.5
  * Browser: FF 33, Chrome 38, Safari 7

- Update extra-security.conf. [Chris McKee]

- Extra security headers without a home. [Chris McKee]

- Change note / add missing header. [Chris McKee]

- Avoid long lines. [Andy Dawson]

- Add secondary google dns ip and 2 failover DYN DNS public dns ips, and
  timeouts. [Chris McKee]

- Update Cipher list to latest add version of STS. [Chris McKee]

  Updated latest "intermediate" ciphers from mozilla
  Add another version of the STS header including subdomains and comments
  Add note at base to consider ssl-stapling

- Move SVG media type into the "Images" group. [Steffen Weber]

  SVG is primarily an image format. Its usage as a font format is a
  legacy issue for supporting iOS 3 and iOS 4. In Chrome 38, support
  for SVG fonts has been removed (http://caniuse.com/#feat=svg-fonts).
  They have never been supported in Firefox or IE.

  Close h5bp/server-configs-nginx#74


- MIME-Types: support for .opus files. [Steffen Weber]

  http://en.wikipedia.org/wiki/Opus_(audio_format)

- Bump the minimum version requirement to 1.6.0. [AD7six]

  using the version shipped with debian stable (which is where 1.2.1 came
  from) holds back this repository too much.


- Correct bad link. [Andy Dawson]

### 1.0.0 (2014-10-24)

- V1.0.0. [AD7six]

- Add a header doc block. [AD7six]

- Add some structure to this bash script. [AD7six]

  Add help usage and examples. Some structural hints taken from
  http://linuxcommand.org/html_text/new_script.README.html


- Add very simple debugging script. [AD7six]

  this script converts include statements to dump the included file's
  contents inline.


- Add a brief description of h5bp's contents. [AD7six]

- Add doc files for sites-enabled|available. [AD7six]

- Add info on ngx_pagespeed & content transformation. [Cătălin Mariș]

  Provide information about `ngx_pagespeed` not rewriting any / some
  of the resources if the `Cache-Control: no-transform` response header
  is set.

  Ref: https://developers.google.com/speed/pagespeed/module/configuration#notransform

  - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -

  Thanks to @Nikita-S-Doroshenko for pointing this out!

  Ref: h5bp/server-configs-apache#46


- Whitespace matters. [AD7six]

- Add hotlink protection example. [AD7six]

  closes #7


- Better wording. [AD7six]

- Correct typo. [AD7six]

- Mention try_files in server context gotcha. [AD7six]

- Dynamically handling request which match a location block. [AD7six]

- Add a document explaining request handling. [AD7six]

  it's not exactly the same as one might expect


- Add a document (stub) for common problems. [AD7six]

  fixes #29


- Add nginx-conf-md to the toc. [AD7six]

- Add a description of nginx.conf. [AD7six]

  it's not intended to be complete, merely guide users unfamiliar with
  nginx.

  fixes #39


- Remove quotes from SSL cipher list. [Mike Almond]

- Add note about POODLE attack against SSLv3. [Mike Almond]

- Update SSL ciphers to the updated defaults by Mozilla. [Mike Almond]

- HSTS off by default. [Daniel Marquard]

  Consensus to disable HSTS by default.

- Removed "includeSubDomains" [Daniel Marquard]

  As a best practice, Nginx should only direct clients to use the certificate on specified domains. This is because not all servers using other subdomains necessarily listen on 443 and because, unless it is a wildcard certificate, it likely won't be valid on subdomains other than WWW.

- IPv6 only is the default. [Jack Wearden]

- IPv6 only is the default. [Jack Wearden]

- IPv6 support. [Jack Wearden]

- IPv6 support. [Jack Wearden]

- Use a more conventional location for sites. [AD7six]

  it's more common (at least IME) to use /var/www/example.com rather than
  creating a new root folder `sites` to put apps in.


- Fix typo in `getting-started.md` [Philipp Becker]

  User and group name should be separated by a space character.
  Otherwise, only one value `www-data-www-data` is passed:

  "If group is omitted, a group whose name equals that of user is used."

- Add configs for WOFF 2.0 font files (`.woff2`) [Przemek Matylla]

  Ref: http://www.w3.org/TR/WOFF2/
       h5bp/server-configs-apache#32

  Close: h5bp/server-configs-nginx#54


- Remove Chrome Frame related comment. [Matthew Haughton]

  Fix h5bp/server-configs-nginx#30
  Close h5bp/server-configs-nginx#62


- Use relative path for mime.types. [Vladimir Sazhin]

- Remove gzip_http_version parameter. [Drew Hammond]

  The gzip_http_version override is no longer needed because CloudFront
  now forwards requests using HTTP/1.1. We can remove this line entirely
  and let nginx use its default value of 1.1.


- Fix 'directive' typo. [Joshua Gigg]

  Spotted by @honi in #51

- Add missing semicolons in `ssl.example.com` [Cătălin Mariș]

  Close h5bp/server-configs-nginx#52.


- Use a much longer ssl_session_timeout. [AD7six]

  To match the settings from istlsfastyet.com

  Add a mention of ssl_buffer_size even though it can 't be enabled yet


- Add ssl example site. [AD7six]

  ensure to avoid any use of if as that's "extremely inefficient" and
  eliminate redirects where possible


- Don't include ssl config by default. [AD7six]

  If the server has no ssl config - there's no need to load a config file
  full of ssl config


- Disable ssl_session_tickets. [AD7six]

  it's only recently added so is a config error otherwise


- Add stubs for ssl-stapling and spdy. [AD7six]

- Default to use HTTP strict transport security. [AD7six]

- Add increased ssl timeout. [AD7six]

- Turn off ssl session tickets. [AD7six]

  Stolen from istlsfastyet.com's config

  It is probably a more logical default to turn off session tickets
  given the diff linked in the comment block.


- Remove SSLv3 from the ssl protocol list. [AD7six]

  As suggested in #44, and since h5bp doesn't support IE6 it seems to be
  appropriate to remove a protocol which is in the list only to permit use
  with IE6.


- Move ssl config to a separate file. [AD7six]

- Remove tcp_nodelay. [AD7six]

  The Nagle buffering algorithm is apparently that the best thing
  to enable by default.

  closes #28


- Fix typo, Update/Add Nginx Command to test a particular config file,
  Update Restart Command & Comments. [Syed I.R]

- Format README, Add Verify Config & Restart Nginx Command. [Syed I.R]

- Fix typo. [Marvin Roger]

  Close h5bp/server-configs-nginx#48.


- Make minor format related improvement in README.md. [Syed I.R]

- Apply cross-domain changes proposed in #23. [AD7six]

  closes #23


- Added missing semicolon, removed text/html charset. [Odontopera
  Mediochrea]

  I believe the error was because text/html is implied by default.

- Fix charset_types as mime.types is updated. [Tsz Ming WONG]

- Correct link to documentation. [Andy Dawson]

- Update README.md. [Markus Amalthea Magnuson]

- Fix broken documentation link. [Markus Amalthea Magnuson]

  The documentation link in the README is broken. It can be fixed either by changing "blob" to "tree", or by linking to the table of contents. This fix opts for the latter.

- Ssl_ciphers update. [Chris McKee]

  Updated ciphers to provide forwarding secrecy, a wider range of support and to match those provided by Mozilla security https://wiki.mozilla.org/Security/Server_Side_TLS#Nginx

- Fix spelling errors in nginx config docs. [Peter Kowalczyk]

- Remove Chrome Frame meta tag. Reference h5bp/server-configs-nginx#2.
  [Bo-Yi Wu]

- Renamed h5bp.conf to basic.conf README. [Syed I.R]

  Updated with correct filename.

- Update doc. [Domenico Leone Luciani]

  Because nginx doesn't start without fix access_log path.

- Move config snippets around. [AD7six]

  Make it more obvious which snippets are location based, and which
  are just directives. Need to provide more files like basic.conf to
  cover more of the common use cases.


- Create getting started doc. [AD7six]

- Adds no value, remove. [AD7six]

- Wrong dash. [AD7six]

- Get started on the documentation. [AD7six]

- Remove readme from doc folder. [AD7six]

  a readme prevents navigating existing files via github


- Add a doc block to no-default. [AD7six]

  and remove the default_server directive from example.com. Since this file
  is likely to be the copy-and-paste file for multiple server configs,
  don't mark example.com as the default.


- Add a config file for no default site. [AD7six]

  fixes #10


- Rename conf folder to h5bp. [AD7six]

  The name "conf" is potentially confusing as something which should be included
  en masse rather than a folder of config snippets.

  Closes #13


- Ensure compatibility with earlier/current versions of nginx. [AD7six]

  auto was not introdued until 1.3.8 and 1.2.5.

  Debian wheezy for example only comes with 1.2.1, only the next version
  (in testing) will have a version of nginx which supports auto.


- Remove the sites-enabled readme. [AD7six]

  this file is considered a site config  file, preventing the use of the repo as is


- Typo foorbar -> foobar. [James Freeman]

- Grammar, doesn't modify code. [Corprew Reed]

- Remove `font.css` reference. [Matt Robenolt]

  Close #6.


- Add configs for cursor images (`.cur`) [Oskar S. Jakieła]

  Apply all the configs used for `.ico` files to `.cur` files as the two
  image formats are almost identical.

  The MIME type for the `.cur` file doesn't matter as browsers seem to
  sniff the content. However, `image/x-icon` is specified because it's
  the one usually used for `.ico` file and because it's shorter then the
  other frequentlly used one (`image/vnd.microsoft.icon`), making the
  header size smaller.

  See also:
  * http://en.wikipedia.org/wiki/ICO_%28file_format%29
  * http://msdn.microsoft.com/en-us/library/windows/desktop/ms648007%28v=vs.85%29.aspx

  Close: #5.


- Update CONTRIBUTING.md and LICENSE.md. [Cătălin Mariș]

  Replace the Apache references with Nginx ones.


- Add MIME type for `.torrent` files. [Andrej Čremožnik]

  Serve `.torrent` files with the `application/x-bittorrent` MIME type
  instead of the default `application/octet-stream`. This helps improve
  the user experience in some browsers (e.g.: in Firefox, the user is
  offered the option to open the file with a torrent application, if
  it has one installed).

  Close h5bp/server-configs-nginx#4


- Don't map the .jsonp extension to the JS MIME type. [Cătălin Mariș]

  Remove `.jsonp` as there isn't any convention around the JSONP MIME-type
  or the `.jsonp` extension. Also, it seems that, `application/javascript`
  is arguably the wrong type to use for JSONP.

  Ref: broofa/node-mime#64


- Add `CHANGELOG.md` [Cătălin Mariș]

  Use a `CHANGELOG.md` file to keep the project history available within
  the repository, therefore, making it easier to track what has changed
  since the last tagged release.


- Add `README.md` [Cătălin Mariș]

- Add MIT license. [Cătălin Mariș]

  In order to remove any ambiguity, provide a proper, highly permissive
  license, recognized by the Open Source Initiative (OSI).


- Add `CONTRIBUTING.md` [Cătălin Mariș]

  Providing the `CONTRIBUTING.md` file allows us to take advantage
  of GitHub's UI and prompt contributors to read the repository's
  guidelines before creating an issue or opening a pull request:
  https://github.com/blog/1184-contributing-guidelines.

  The content in the `CONTRIBUTING.md` file is based on @necolas's
  Issue Guidelines: https://github.com/necolas/issue-guidelines.


- Move nginx server configs to their own repository. [Cătălin Mariș]

- Move documentations into `doc` directories. [Cătălin Mariș]

- [nginx] Remove `text/html` from `gzip_types` [alrra]

  Fix: h5bp/server-configs#144.


- Nginx.conf: repair broken log format (someone had swapped two
  variables around, breaking the intended apache log format
  compatibility) [Aitte]

  Conflicts:
  	nginx/nginx.conf


- Update server configs. [alrra]

  Update some of the server configurations to match
  the ones used in the Apache hypertext access file.


- Expires.conf: add missing .htc file type. [Aitte]

- Protect-system-files.conf: clarify why people should be using it.
  [Aitte]

- Cache-file-descriptors.conf: new feature which greatly speeds up
  performance on very busy production sites. [Aitte]

- Nginx.conf: Add support for default SSL certificate served to clients
  with old browsers. [Aitte]

- Nginx.conf: Massively speed up SSL connections by caching the sessions
  for 10 minutes rather than constantly re-negotiating. [Aitte]

- Nginx.conf: protect server against the BEAST SSL attack (ref:
  http://nginx.org/en/docs/http/configuring_https_servers.html) [Aitte]

- Replacing everything with more descriptive comments. [Aitte]

  for people that don't know what the options do


- Nginx.conf: Make use of the "auto" directive to let nginx spawn as
  many workers as there are CPU cores. [Aitte]

- Nginx.conf: Remove the gzip_buffers directive and let nginx figure it
  out instead, that way it will align them to CPU cache lines for
  greater performance. [Aitte]

- Protect-system-files.conf: use "deny all" for clearer intent when
  blocking access. [Aitte]

- Nginx: change regex patterns to non-capturing for speedup. [Aitte]

- Don't cache .html or .htm files. [Andy Dawson]

  Thanks @aitte, ref h5bp/server-configs#133


- Expires.conf: remove duplicate .ico cache headers. [Aitte]

- Change WOFF MIME type to `application/font-woff` [alrra]

  The WOFF MIME Type was formally registered as `application/font-woff`:
  - http://www.iana.org/assignments/media-types/application/font-woff


- One more space. [Nicolae Vartolomei]

- Code style consistency across nginx configs. [Nicolae Vartolomei]

- Port wiki docs to README's. [Nicolas Gallagher]

  Move the wiki documentation into a README for each server config dir.

  Make formatting improvements to the IIS documentation.


- Move .htaccess to the `server-configs` repository. [alrra]

- Update Microsoft Office Mime-Types (h5bp/server-configs#94) [Christian
  Boenning]

  Add mimetypes for all major MS office file types > 2003

  Reference:
  http://technet.microsoft.com/en-us/library/ee309278(v=office.12).aspx


- Whitespace correction. [Andy Dawson]

  Make the markdown render correctly


- Update nginx/nginx.conf. [nvartolomei]

- Update gzip_disable option to match best practice. [James Aitken]

  Nginx recommend to use the string ``msie6`` instead of the previously recommended regex.

  The string matches the same stuff as the regex, but is faster according to their docs.

  See: http://nginx.org/en/docs/http/ngx_http_gzip_module.html#gzip_disable


- Correct cache headers for webfonts. [AD7six]

  Only one location match is ever executed - therefore the relevant
  location match must contain all relevant rules.

  cross-domain-fonts is included by default, therefore for right now add
  the cache rules for these requests directly to the
  cross-domain-fonts.conf file

  fixes h5bp/server-configs#85
  fixes h5bp/server-configs#86

  Thanks to @MisterJack


- Split the default server config. [AD7six]

  Make it possible to pick and mix server rules.


- Improve READMEs. [Alessandro Vendruscolo]

- Rename default.conf to example.com. [Alessandro Vendruscolo]

  This should encourage users to keep the config files indexed by domain
  name


- Per-site configuration, using two server blocks. [Alessandro
  Vendruscolo]

- Correct syntax error. [Andy Dawson]

- Cleanup mess made doing pointless merge. [Chris McKee]

- Revert "Merge remote-tracking branch 'upstream/master' (HLBP Master
  Server Configs)" [Chris McKee]

  This reverts commit 19aa2e8a56ee3366feb99207aa6a43d498d92a0f, reversing
  changes made to 1007c16e697790da227fab1b7ade6343be02ddb6.


- Only include conf files. [AD7six]

- Don't need this "hint" symlink. [AD7six]

  there's a readme instead.


- Adding readm files to sites-available/enabled. [AD7six]

- Remove embedded config lost in merge. [AD7six]

- Use sites-available vhost style. [AD7six]

  If there is only one host - this doesn't add any problems, and makes
  it easier to isolate changes related to the host from that of the host
  in general.

  When more than one host is used, it makes things much, much simpler.


- Add `cache-control: no-transform` header. [Alessandro Vendruscolo]

- Cross-domain stuff. [Alessandro Vendruscolo]

- Security tweaks, returning 403 if needed. [Alessandro Vendruscolo]

- Add filename based cache busting. [Alessandro Vendruscolo]

- Handle www to non-www redirect. [Alessandro Vendruscolo]

  A secondary `server` block has been added. It'll listen on the `www`
  host and redirect to the `non-www` host.


- Encourage users to use multiple virtual hosts. [Alessandro
  Vendruscolo]

- Add the MIME type for AAC audio files. [Roland Warmerdam]

- Update the nginx gzip MIME types. [Roland Warmerdam]

- Use valid font mime types in the nginx config. [Roland Warmerdam]

- Normalize whitespace. [AD7six]

  make it easier to keep this file and the .htaccess file it is based upon
  in sync, by using the same indent


- Syncing with latest H5BP `.htaccess` [Chris Jones]

- Add the x-web-app-manifest-json mimetype for webapp files. [James
  Long]

- Fix configuration syntax. http://wiki.nginx.org/ConfigurationSyntax.
  [Indrek Ardel]

- Serve .mp4 and .m4v files as `video/mp4` as per RFC 4337. [Mathias
  Bynens]

  Closes h5bp/html5-boilerplate#1024. See http://tools.ietf.org/html/rfc4337#section-2.


- Whoops - 1Y is not valid. [AD7six]

  one year is 1y


- Apparently this is the same header as apache serves. [AD7six]

- Move all server configs into folders. [AD7six]

  easier to organise. We could also possibly then simply add a README
  file toeach folder rather than use wiki pages - maybe.


- Make xml application/xml. [AD7six]

- Add json. [AD7six]

- Add expire rules mimicking that of the apache config. [AD7six]

  These rules are closer to the expire logic defined for apache, and also
  use a none-capturing regex which will be (unnoticably) faster.

  Added a comment as to why there is no default expire header defined.


- Do not set a default expire. [AD7six]

  Unless your entire site is static it's inappropriate to do so - dynamic
  requests will be cached by the browser unless your application code
  overrides the expires which nginx is setting by default.


- Added m4a/m4v mime types. [John-Scott Atlakson]

  This was recently added upstream => http://trac.nginx.org/nginx/changeset/4252/nginx


- Specify a charset. [ram]

- Use the correct MIME type for XHTML files. [Mathias Bynens]

- Add mime types from default mime.types. [James McKinney]

- Updating configs to match H5BP .htaccess defaults. [Mike Almond]

- Add mime type for .wav files. [Tinnet Coronam]

  'x-wav' seems to be the standard, but could also be 'wav' or 'wave' or 'vnd.wav' according to wikipedia


- We also need application/x-javascript for google chrome. [Iurii
  Ogiienko]

- Merge. i thinkkk. [Paul Irish]

- Nginx.conf Improvements/Corrections. [sean]

  Don't think it makes sense to turn this off for a single worker and it's on by default.

  The docs indicate that Nginx will use the best method based on the available methods

  Keepalive of 5 seems very low - i've seen recommendations of 10-20

  gzip_proxied was set twice

  gzip_static should be off unless actually used

  default is deprecated

  server_name _; shouldn't be used

  Shoudn't use expires in the server {} block - should be inside location {}

  Extra root lines not needed

  gzip_comp_level seems too low

  gzip_min_length seems too high


- Added some comments to the nginx config relating to expires. [Mark
  Wolfe]

- Added some comments to the nginx config relating to expires. [Mark
  Wolfe]

- Specify 404 page. [Ben Hanzl]

- Image/x-icon to match our htaccess. thx badboy. [Paul Irish]

- Remove access logging for static files to save disk writes. [Graham
  Weldon]

- Add to and fix typo in MIME types to be gzipped: [Paul Sarena]

  Add text/x-component.  It's listed in html5-boilerplate/.htaccess and is in our nginx-mime.types
  Fix application/xml+rss, should be application/rss+xml
  Comment indicating text/html is always compressed, so there's no need to include it


- Remove access logging for static files to save disk writes. [Graham
  Weldon]

- Add to and fix typo in MIME types to be gzipped: [Paul Sarena]

  Add text/x-component.  It's listed in html5-boilerplate/.htaccess and is in our nginx-mime.types
  Fix application/xml+rss, should be application/rss+xml
  Comment indicating text/html is always compressed, so there's no need to include it


- Associate mime.types file with nginx. [Paul Irish]

- Nginx: js wasnt being gzipped. thanks poswald! fixes h5bp/server-
  configs#5. [Paul Irish]

- Use the .appcache extension instead of .manifest, as per
  http://html5.org/r/5812 - thx mathias. [Paul Irish]

- X-UA-Compatible for nginx. thanks mucho joshgillies. [Paul Irish]

- Adding minor note about who owns the mime.types file. [Paul Irish]

- Whats up, sweetass configurations? boom boom. [Paul Irish]
