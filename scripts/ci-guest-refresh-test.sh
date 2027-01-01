#!/usr/bin/env bash
# Runtime test of the Anubis gate on XenForo: an expired guest page is served
# at once and renewed by the same visit (1.7.33), while the challenge and the
# stampede protection keep working; and which pass cookie counts for an IPv4
# and an IPv6 visitor (1.7.34); and that no header, method or parameter opens
# the gate (1.7.40).
#
# Starts a private nginx with this tree's own files (the gate enabled) below a
# temporary directory, on one loopback port.  Two small Perl servers stand in
# for PHP (each render is counted) and for Anubis.  Nothing outside the
# temporary directory is read or written; no root, PHP or Anubis needed.
#
#   NGINX_BIN   the nginx to run (required; needs auth_request)
#   TREE        the tree to test (default: this checkout)
#   PORT        loopback port (default: a random one)
set -Eeuo pipefail
TREE=${TREE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
NGINX_BIN=${NGINX_BIN:?NGINX_BIN must name an nginx binary}
PORT=${PORT:-$(( 20000 + RANDOM % 20000 ))}
W=$(mktemp -d /tmp/guest-refresh.XXXXXX)
PHP_PID="" ANUBIS_PID=""
cleanup() {
  [[ -s $W/run/nginx.pid ]] && kill -QUIT "$(cat "$W/run/nginx.pid")" 2>/dev/null
  # shellcheck disable=SC2086 # empty when not started
  kill $PHP_PID $ANUBIS_PID 2>/dev/null
  sleep 0.5
  rm -rf "${W:?}"
}
trap 'cleanup || true' EXIT
P=0 F=0
ok()  { P=$((P + 1)); printf 'PASS  %s\n' "$1"; }
bad() {
  F=$((F + 1)); printf 'FAIL  %s   [%s]\n' "$1" "$2"
  # Readable on the public run page, where the log needs a sign-in.
  [[ -z ${CI:-} ]] || printf '::error title=guest refresh test::%s [%s]\n' "$1" "$2"
}
is()  { if [[ $2 == "$3" ]]; then ok "$1"; else bad "$1" "got '$2', want '$3'"; fi; }

# ---- the tree, with every absolute path below $W ----
mkdir -p "$W"/{etc,home,logs,run/php,run/anubis,tmp,www}
cp -R "$TREE"/{nginx.conf,mime.types,fastcgi.conf,fastcgi_params,h5bp,http.d,snippets} "$W/etc/"
mkdir -p "$W"/etc/{conf.d,custom.d,h5bp/anubis/enabled}
cp "$W"/etc/h5bp/anubis/available/*.conf "$W/etc/h5bp/anubis/enabled/"
# A crawler range.  The name itself holds the "*" of the include: nginx before
# the pinned release expands no pattern inside geo.
printf '192.0.2.0/24 1;\n' > "$W/etc/h5bp/anubis/seo-bots*.geo"
find "$W/etc" -name '*.conf' -exec perl -pi -e '
  BEGIN { $w = shift @ARGV }
  next if /^\s*#/;
  s{/var/www/logs/nginx}{$w/logs}g; s{/etc/nginx}{$w/etc}g;
  s{(?<![\w/])/home/}{$w/home/}g;   s{(?<=[\s:])/run/}{$w/run/}g;' "$W" {} +
# What needs root or a production host's limits.
perl -ni -e 'next if /^\s*(?:user|worker_priority|worker_rlimit_nofile|worker_cpu_affinity)\s/;
  s/^(\s*worker_connections)\s.*/$1 1024;/; s/^worker_processes\s.*/worker_processes 2;/; print' "$W/etc/nginx.conf"
# As root (CI) the workers would drop to "nobody", which cannot enter $W.
if (( EUID == 0 )); then perl -pi -e 'print "user root;\n" if $. == 1' "$W/etc/nginx.conf"; fi
{
  for m in client_body:- proxy:http_proxy fastcgi:http_fastcgi uwsgi:http_uwsgi scgi:http_scgi; do
    "$NGINX_BIN" -V 2>&1 | grep -q -- "--without-${m#*:}_module" || printf '%s_temp_path %s/tmp/%s;\n' "${m%%:*}" "$W" "${m%%:*}"
  done
  cat <<CONF
server {
    listen 127.0.0.1:$PORT;
    server_name forum.example;
    root $W/www;
    # The visitor's address, so one machine can be many visitors.
    set_real_ip_from 127.0.0.1;
    real_ip_header X-Test-Addr;
    location / { try_files \$uri /index.php?\$uri&\$args; }
    include h5bp/php_xf.conf;
}
CONF
} > "$W/etc/conf.d/forum.conf"
: > "$W/www/index.php"; : > "$W/renders"

# ---- PHP: FastCGI, one process per connection ----
# Every render appends its URI to $W/renders.  /slow* takes a second; a page
# listed in $W/forbidden answers 403.  Like XenForo it answers 406 to a
# request that accepts images only.
cat > "$W/php.pl" <<'PERL'
use strict; use IO::Socket::UNIX; $SIG{CHLD} = 'IGNORE';
my $w = shift; my $s = IO::Socket::UNIX->new(Local => "$w/run/php/php-fpm.sock", Listen => 128) or die $!;
sub rd { my ($c, $n) = @_; my $b = ''; while (length $b < $n) { sysread($c, $b, $n - length $b, length $b) or return } $b }
sub len { my $r = shift; my $l = ord substr $$r, 0, 1; if ($l < 128) { substr $$r, 0, 1, ''; return $l } unpack('N', substr $$r, 0, 4, '') & 0x7fffffff }
while (1) {
  my $c = $s->accept or next; my $pid = fork; next if $pid; close $s;
  my ($params, %p) = ('');
  while (defined(my $h = rd($c, 8))) {
    my (undef, $type, undef, $n, $pad) = unpack 'CCnnC', $h;
    my $d = $n + $pad ? rd($c, $n + $pad) : ''; $d = substr $d, 0, $n;
    $params .= $d if $type == 4; last if $type == 5 && !$n;
  }
  while (length $params) { my $k = len(\$params); my $v = len(\$params); my $name = substr $params, 0, $k, ''; $p{$name} = substr $params, 0, $v, '' }
  my $u = $p{REQUEST_URI}; (my $path = $u) =~ s/\?.*//;
  open my $l, '>>', "$w/renders"; syswrite $l, "$u\n"; close $l;
  sleep 1 if $path =~ m{^/slow};
  my $no = 0; if (open my $f, '<', "$w/forbidden") { $no = grep { chomp; $_ eq $path } <$f> }
  my $img = ($p{HTTP_ACCEPT} // '') =~ m{^image/[a-z]+(?:,\*/\*)?$};
  my $out = ($img ? "Status: 406 Not Acceptable\r\n" : $no ? "Status: 403 Forbidden\r\n" : '') . "Content-Type: text/html\r\n\r\n";
  $out .= "<html>page $path built " . time . ".$$</html>\n" unless $p{REQUEST_METHOD} eq 'HEAD';
  syswrite $c, pack('CCnnCC', 1, 6, 1, length $out, 0, 0) . $out . pack('CCnnCC', 1, 6, 1, 0, 0, 0) . pack('CCnnCCNN', 1, 3, 1, 8, 0, 0, 0, 0);
  exit;
}
PERL
# ---- Anubis: the pass "good" is valid, everything else gets the challenge ----
# Like the real one it answers 400 to a control character in a header and 500
# to an X-Original-Uri or X-Forwarded-Uri with a dot segment.  A request line that
# is not three words is a 400 as well.  What arrives is kept in $W/asked.
cat > "$W/anubis.pl" <<'PERL'
use strict; use IO::Socket::UNIX; $SIG{CHLD} = 'IGNORE';
my $w = shift; my $s = IO::Socket::UNIX->new(Local => "$w/run/anubis/anubis.sock", Listen => 128) or die $!;
while (1) {
  my $c = $s->accept or next; my $pid = fork; next if $pid; close $s;
  my $q = ''; while ($q !~ /\r\n\r\n/) { sysread($c, $q, 4096, length $q) or last }
  open my $l, '>>', "$w/asked"; syswrite $l, $q; close $l;
  my ($st, $b) = $q =~ m{^GET \S*/api/check} ? ($q =~ /uss_pass-auth6?=good\b/ ? ('200 OK', '') : ('401 Unauthorized', ''))
                                            : ('429 Too Many Requests', '<html id="anubis_challenge"></html>');
  ($st, $b) = ('500 Internal Server Error', '') if $q =~ m{^X-(?:Original|Forwarded)-Uri:[^\r]*/\.\.}mi;
  ($st, $b) = ('400 Bad Request', '') if $q =~ /[\x01-\x08\x0b\x0c\x0e-\x1f\x7f]/ or $q !~ m{^\S+ \S+ HTTP/1\.1\r\n};
  syswrite $c, "HTTP/1.1 $st\r\nContent-Type: text/html\r\nCache-Control: no-store\r\nContent-Length: " . length($b) . "\r\nConnection: close\r\n\r\n$b"; exit;
}
PERL
start_php() { rm -f "$W/run/php/php-fpm.sock"; perl "$W/php.pl" "$W" & PHP_PID=$!; }
start_php
perl "$W/anubis.pl" "$W" & ANUBIS_PID=$!
sleep 0.5
# -e: the binary's compiled-in error log may not be writable here.
"$NGINX_BIN" -e "$W/logs/start.log" -p "$W" -c "$W/etc/nginx.conf" 2> "$W/logs/stderr" \
  || { cat "$W/logs/stderr" >&2; echo "nginx did not start" >&2; exit 1; }
sleep 0.5

# ---- helpers ----
# req ADDR PATH [curl args...] -> "STATUS X-CACHE-STATUS"; body in $W/body
req() {
  local a=$1 p=$2; shift 2
  curl -s --noproxy '*' --max-time 15 -H 'Host: forum.example' -H "X-Test-Addr: $a" -o "$W/body" \
    -w '%{http_code} %header{x-cache-status}' "$@" "http://127.0.0.1:$PORT$p" || true
}
renders() { grep -cxF -- "$1" "$W/renders" || true; }
built()   { sed -n 's/.* built \(.*\)<.*/\1/p' "$W/body"; }
# warm PATH: stored by a trusted visitor (loopback)
warm() { local i; for i in 1 2 3; do req 127.0.0.1 "$1" > /dev/null; done; }
# expire PATH...: each entry of PATH expired two minutes ago (valid_sec, offset
# 8 of the cache file header)
expire() {
  local p f
  for p in "$@"; do
    while IFS= read -r f; do
      perl -e 'open my $h, "+<", $ARGV[0] or die; binmode $h; seek $h, 8, 0; print $h pack("q<", time - 120)' "$f"
    done < <(grep -rlaF -- "|$p|" "$W/home/nginx_cache")
  done
}
V=203.0.113
CH='id="anubis_challenge"'

# 1. What must not change: hits are free, unknown pages meet the challenge.
warm /threads/a.1/
n=$(renders /threads/a.1/)
is "a stored page is a HIT for a visitor without a pass" "$(req $V.1 /threads/a.1/)" "200 HIT"
is "the HIT rendered nothing" "$(renders /threads/a.1/)" "$n"
c=$(req $V.1 /threads/new.2/)
is "a page that is not stored gets the challenge" "${c%% *}:$(grep -c "$CH" "$W/body"):$(renders /threads/new.2/)" "429:1:0"
c=$(req $V.1 /threads/a.1/ -H 'Cookie: xf_session=x')
is "a session cookie without a pass gets the challenge" "${c%% *}:$(grep -c "$CH" "$W/body")" "429:1"

# 2. The fault: an expired page, visitors without a pass only.
req $V.1 /threads/a.1/ > /dev/null; old=$(built); n=$(renders /threads/a.1/)
expire /threads/a.1/
c=$(req $V.2 /threads/a.1/)
is "an expired page is served at once (STALE)" "$c $(built)" "200 STALE $old"
sleep 0.5
c=$(req $V.3 /threads/a.1/)
is "the next visitor gets the renewed page" "$c $([[ $(built) != "$old" ]] && echo new || echo old)" "200 HIT new"
is "the renewal was one render" "$(( $(renders /threads/a.1/) - n ))" 1

# 3. Stampede: 30 visitors at once on an expired page that takes a second.
warm /slow/b.1/; n=$(renders /slow/b.1/); expire /slow/b.1/
pids=()
for i in $(seq 1 30); do
  curl -s --noproxy '*' --max-time 15 -H 'Host: forum.example' -H "X-Test-Addr: $V.$((100 + i))" -o /dev/null \
    -w '%{http_code} %header{x-cache-status} %{time_starttransfer}\n' "http://127.0.0.1:$PORT/slow/b.1/" > "$W/par.$i" & pids+=($!)
done
wait "${pids[@]}" || true
is "30 visitors at once all get the old copy without waiting" \
  "$(cat "$W"/par.* | awk '$1 == 200 && ($2 == "STALE" || $2 == "UPDATING") && $3 < 0.9' | wc -l | tr -d ' ')" 30
sleep 1.5
# About one burst in 50: the visit the limit lets through finds the entry
# marked "updating" by another visit's lookup and is answered like the rest.
# The next visit after the limit's 10 seconds renews the page.
if (( $(renders /slow/b.1/) == n )); then sleep 10; req $V.4 /slow/b.1/ > /dev/null; sleep 1.5; fi
is "they caused one render" "$(( $(renders /slow/b.1/) - n ))" 1
is "and the page is fresh afterwards" "$(req $V.4 /slow/b.1/)" "200 HIT"

# 4. Requests whose answer is never stored cannot be used to reach PHP.
warm /threads/c.1/; expire /threads/c.1/; : > "$W/renders"
for i in 1 2 3 4 5; do c=$(req $V.5 "/threads/c.1/?utm_source=x$i"); done
sleep 0.5
is "a tracking link on an expired page: the old copy, no render" "$c:$(wc -l < "$W/renders" | tr -d ' ')" "200 STALE:0"
warm /threads/d.1/; expire /threads/d.1/; echo /threads/d.1/ > "$W/forbidden"; : > "$W/renders"
for i in $(seq 1 12); do c=$(req "$V.$((10 + i))" /threads/d.1/); sleep 0.1; done
is "a page that now answers 403 is rendered once per 10 s, not per visit" "$c:$(renders /threads/d.1/)" "200 STALE:1"
: > "$W/forbidden"

# 5. One address walking 80 expired pages: the old copies, about 30 renders.
paths=(); for i in $(seq 1 80); do paths+=("/threads/walk.$i/"); done
for p in "${paths[@]}"; do warm "$p"; done
expire "${paths[@]}"; : > "$W/renders"; st=""
for p in "${paths[@]}"; do st+="$(req $V.60 "$p")|"; done
sleep 1
n=$(wc -l < "$W/renders" | tr -d ' ')
is "80 expired pages to one address: never the challenge" "$(tr '|' '\n' <<<"$st" | grep -c '^200 STALE$')" 80
if (( n >= 25 && n <= 45 )); then ok "they caused $n renders (limit: 30, then 2 a second)"; else bad "renders by one address" "$n"; fi

# 6. Pass holders and a stored full body after a HEAD.
warm /threads/e.1/; expire /threads/e.1/
is "a pass holder on an expired page" "$(req $V.70 /threads/e.1/ -H 'Cookie: uss_pass-auth=good')" "200 STALE"
sleep 0.5; is "renews it too" "$(req $V.71 /threads/e.1/)" "200 HIT"
c=$(req $V.72 /threads/new.3/ -H 'Cookie: uss_pass-auth=forged')
is "a forged pass gets the challenge" "${c%% *}:$(renders /threads/new.3/)" "429:0"
warm /threads/f.1/; expire /threads/f.1/
req $V.73 /threads/f.1/ -I > /dev/null; sleep 0.5
is "a HEAD renews the whole page" "$(req $V.74 /threads/f.1/) $(grep -c '</html>' "$W/body")" "200 HIT 1"

# 7. An open page whose browser moved to IPv6 and holds only an IPv4 pass.
V6=2001:db8:1::7
OLD='Cookie: uss_pass-auth=old' POST=(-X POST -H 'X-Requested-With: XMLHttpRequest' -d a=1)
is "IPv6 with only an IPv4 pass: an AJAX POST reaches PHP" "$(req $V6 /shouts/sync "${POST[@]}" -H "$OLD")" "200 BYPASS"
is "and the next one too" "$(req $V6 /shouts/sync "${POST[@]}" -H "$OLD")" "200 BYPASS"
n=$(wc -l < "$W/renders"); c=$(req $V6 /threads/new.4/ -H "$OLD")
is "a page for that visitor still gets the challenge" "${c%% *}:$(grep -c "$CH" "$W/body"):$(( $(wc -l < "$W/renders") - n ))" "429:1:0"
is "an IPv6 pass is accepted, whatever the IPv4 one is" "$(req $V6 /threads/new.5/ -H "$OLD; uss_pass-auth6=good" | cut -d' ' -f1)" 200
c=$(req $V6 /threads/new.6/ -H 'Cookie: uss_pass-auth6=forged')
is "a forged IPv6 pass gets the challenge" "${c%% *}:$(grep -c "$CH" "$W/body")" "429:1"
is "an IPv4 pass is accepted from IPv4" "$(req $V.90 /threads/new.7/ -H 'Cookie: uss_pass-auth=good' | cut -d' ' -f1)" 200
c=$(req $V.91 /shouts/sync "${POST[@]}" -H "$OLD")
is "a refused IPv4 pass on a POST from IPv4 is challenged, as before" "${c%% *}:$(grep -c "$CH" "$W/body")" "429:1"
st=""; for i in $(seq 1 230); do st+="$(req 2001:db8:2::9 /shouts/sync "${POST[@]}" -H "$OLD" | cut -d' ' -f1) "; done
n=$(tr ' ' '\n' <<<"$st" | grep -c '^200$' || true); m=$(tr ' ' '\n' <<<"$st" | grep -c '^429$' || true)
if (( n >= 200 && n < 230 && m == 230 - n )); then ok "such POSTs meet the limit for visitors without a pass ($n of 230 passed)"; else bad "POST limit" "$n passed, $m refused"; fi

# 8. No header, method or parameter opens the gate (1.7.40).
# shut NAME ADDR PATH [curl args...]: refused, and nothing rendered
shut() {
  local d=$1 n c; shift; n=$(wc -l < "$W/renders"); c=$(req "$@")
  is "$d" "$([[ $c == 4* ]] && echo refused || echo "$c"):$(( $(wc -l < "$W/renders") - n ))" "refused:0"
}
XHR=(-H 'X-Requested-With: XMLHttpRequest') JUNK='Cookie: uss_pass-auth=forged'
shut "X-Original-Uri with a dot segment"  $V.120 /threads/h.1/ -H 'X-Original-Uri: /../x'
shut "X-Forwarded-Uri with a dot segment" $V.120 /threads/h.2/ -H 'X-Forwarded-Uri: /../x'
shut "the same with a forged pass"        $V.120 /threads/h.3/ -H 'X-Original-Uri: /../x' -H "$JUNK"
shut "a control character in a header"    $V.120 /threads/h.4/ -H $'X-Any: a\001b'
shut "the same with a forged pass"        $V.120 /threads/h.5/ -H $'X-Any: a\001b' -H "$JUNK"
shut "a control character in the pass"    $V.120 /threads/h.6/ -H $'Cookie: uss_pass-auth=a\001b'
i=0
for p in '/threads/i.1/?wc-ajax=1' '/?threads/i.1/&rest_route=x' '/index.php?threads/i.1/&wc-ajax=1' '/wp-json/?_xfRoute=threads/i.1/' '/api/?_xfRoute=threads/i.1/' '/api/?%5FxfRoute=threads/i.1/'; do
  i=$((i + 1)); shut "no exemption for $p" "$V.$((120 + i))" "$p"
done
for p in /threads/i.1/ /threads/i.1 /threads/i.1/page-2 /threads/i.1/latest /threads/i.1/index //threads/i.1/ '/index.php?threads/i.1/' '/%74hreads/i.1/' /forums/general/ /forums/general/page-3 /posts/12/ /members/bob.5/ '/members/bob.5/?tooltip=true&tooltip=0' '/threads/i.1/?tooltip=true' /tags/x/; do
  shut "AJAX does not open $p" $V.130 "$p" "${XHR[@]}"
done
for m in OPTIONS PUT PATCH DELETE; do shut "$m does not open a thread" $V.131 /threads/i.1/ -X "$m"; done
# Long addresses must not run a pattern into PCRE's limits: that reads as no
# match and opened the page.  Nor may an odd method or index.php/ as a folder.
rep() { local i s=; for (( i = 0; i < $2; i++ )); do s+=$1; done; printf %s "$s"; }
for n in 1000 3800 7000; do
  shut "a thread with $n digits" $V.135 "/threads/$(rep 1 $n).1/page-2" "${XHR[@]}"
  shut "the route after $n bytes of %5b" $V.135 "/api/?a$(rep %5b $((n / 3)))=1&_xfRoute=threads/i.1/" "${XHR[@]}"
  shut "the route after $n plain characters" $V.135 "/api/?$(rep a $n)=1&_xfRoute=threads/i.1/" "${XHR[@]}"
  shut "tooltip=0 after $n bytes of parameters" $V.135 "/members/bob.5/?tooltip=true$(rep '&_xf=' $((n / 5)))&tooltip=0" "${XHR[@]}"
done
for m in M-SEARCH GET-X; do shut "$m does not open a thread" $V.136 /threads/i.1/ -X "$m" "${XHR[@]}"; done
shut "nor index.php/ as a folder" $V.136 /index.php/threads/i.1/ "${XHR[@]}"
for p in /threads/i.1/preview '/threads/i.1/new-posts?after=1&_xfRequestUri=%2Fthreads%2Fi.1%2F' /members/bob.5/tooltip '/members/bob.5/?tooltip=true&_xfRequestUri=%2F&_xfWithData=1&_xfResponseType=json' '/index.php?members/bob.5/&tooltip=true&_xfToken=1' '/members/find?q=bo' '/index.php?members/find&q=bo' /posts/12/show /misc/style '/misc/x?a%5B0%5D=1' /api/threads/; do
  is "AJAX still reaches $p" "$(req $V.132 "$p" "${XHR[@]}" | cut -d' ' -f1)" 200
done
is "a POST to a thread keeps its form" "$(req $V.133 /threads/i.1/add-reply -X POST -d a=1 | cut -d' ' -f1)" 200
is "a pass opens an AJAX thread page" "$(req $V.134 /threads/i.1/page-2 "${XHR[@]}" -H 'Cookie: a=b; uss_pass-auth=good; c=d' | cut -d' ' -f1)" 200

# 8b. 1.7.41: a visitor's Accept never reaches a stored page; every spelling of
# a page's own action is the page; the login limit counts what it must.
for i in 1 2 3; do req 127.0.0.1 /threads/j.1/ -H 'Accept: image/png,*/*' > /dev/null; done
is "a page first asked for as an image is stored as the page" "$(req $V.140 /threads/j.1/) $(grep -c '<html>page' "$W/body")" "200 HIT 1"
expire /threads/j.1/; req $V.141 /threads/j.1/ -H 'Accept: image/png,*/*' > /dev/null; sleep 0.5
is "and so is one renewed by such a request" "$(req $V.142 /threads/j.1/) $(grep -c '<html>page' "$W/body")" "200 HIT 1"
for p in /threads/i.1/_index /threads/i.1/-index /threads/i.1/+index /threads/i.1/in_dex /forums/g.2/_index '/index.php?threads/i.1/_index' '/?threads/i.1/.json'; do
  shut "AJAX does not open $p" $V.143 "$p" "${XHR[@]}"
done
# limited NAME ADDR PATH: of 16 POSTs at once some get 429 (burst 10)
limited() {
  local i c n=0
  for (( i = 0; i < 16; i++ )); do c=$(req "$2" "$3" -X POST -d a=1 -H 'Cookie: uss_pass-auth=good'); [[ $c != 429* ]] || n=$((n + 1)); done
  if (( n >= 3 )); then ok "$1 ($n of 16 refused)"; else bad "$1" "$n of 16 refused"; fi
}
i=150
for p in /login/login "/login/login?$(rep / 7000)" "/index.php?/login/login&$(rep / 7000)" '/index.php?login/login' '/?login/login' '//login/login' '/index.php?_xfRoute=misc/contact' '/?a=1&%5FxfRoute=lost-password/lost'; do
  i=$((i + 1)); limited "the login limit counts ${p:0:44}" "$V.$i" "$p"
done
n=0; for (( i = 0; i < 16; i++ )); do c=$(req $V.170 /threads/i.1/add-reply -X POST -d a=1 -H 'Cookie: uss_pass-auth=good'); [[ $c != 429* ]] || n=$((n + 1)); done
is "and not a reply" "$n" 0
n=0; for (( i = 0; i < 16; i++ )); do c=$(req $V.171 '/admin.php?search/search' -X POST -d a=1 -H 'Cookie: uss_pass-auth=good'); [[ $c != 429* ]] || n=$((n + 1)); done
is "nor a search in the admin panel" "$n" 0

# 8c. 1.7.42: nothing of the visitor's address reaches Anubis, decoded or not.
X='%20HTTP/1.1%0d%0aX-Real-IP:%20192.0.2.9%0d%0aX-Smuggled:%20'
Y='%20HTTP/1.1%0d%0aHost:%20h%0d%0a%0d%0aGET%20/smuggled%20HTTP/1.1%0d%0aX:%20'
i=180
for p in '/threads/a%20b.31/' "/threads/c.32$X" "/threads/c.33$Y" '/threads/c%0ab.34/' "/threads/c.35/?q=$X" "/index.php?threads/c.36/&q=$Y" "/threads/$(rep e 7000).37/"; do
  i=$((i + 1)); : > "$W/asked"; c=$(req $V.$i "$p")
  is "the challenge for ${p:0:40}" "${c%% *}:$(grep -c "$CH" "$W/body")" "429:1"
  is "  and Anubis is asked for one fixed page" "$(grep -aE '^[A-Z]+ ' "$W/asked" | tr -d '\r' | sort | uniq -c | xargs):$(grep -aciE 'smuggled|192\.0\.2\.9' "$W/asked")" \
    "1 GET /.within.website/x/cmd/anubis/api/check HTTP/1.1 1 GET /index.php HTTP/1.1:0"
done

# 9. PHP down: the old copy, no error.
warm /threads/g.1/; expire /threads/g.1/
kill "$PHP_PID"; wait "$PHP_PID" 2>/dev/null || true; rm -f "$W/run/php/php-fpm.sock"
is "PHP down: the old copy" "$(req $V.80 /threads/g.1/)" "200 STALE"
is "PHP down: again" "$(req $V.81 /threads/g.1/)" "200 STALE"

echo; echo "TOTAL pass=$P fail=$F"
(( F == 0 ))
