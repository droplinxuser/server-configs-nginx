#!/usr/bin/env bash
# Times every map pattern of this tree on long hostile values (1.7.41).
#
# nginx runs a pattern inside the worker: while it backtracks, every other
# connection of that worker waits, and a pattern that reaches PCRE's match
# limit counts as no match.  1.7.40 had two that took 1.5 s on one 31 KB
# address, and the login limit's gave up on 4,000 slashes.
#
# Starts a private nginx below a temporary directory on one loopback port.
# Each pattern of http.d/, nginx.conf, h5bp/anubis/available/http.conf and
# h5bp/web_performance/ gets a map of its own, fed from a request header.
#
#   NGINX_BIN   the nginx to run (required)
#   TREE        the tree to test (default: this checkout)
#   PORT        first loopback port (default: JOBS free ones in a row)
#   LIMIT_MS    slowest answer allowed (default 25; measured three times)
#   SIZE        bytes of each value (default 8000)
#   JOBS        private nginx copies side by side (default: half the CPUs, 1 to 6)
set -Eeuo pipefail
TREE=${TREE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}
NGINX_BIN=${NGINX_BIN:?NGINX_BIN must name an nginx binary}
W=$(mktemp -d /tmp/regex-time.XXXXXX)
cleanup() {
  local p
  for p in "$W"/*/nginx.pid; do [[ -s $p ]] && kill -QUIT "$(cat "$p")" 2>/dev/null; done
  rm -rf "${W:?}"
}
trap 'cleanup || true' EXIT
cat > "$W/run.pl" <<'PERL'
use strict; use IO::Socket::INET; use Time::HiRes 'time';
my ($tree, $w, $port, $bin, $limit, $size, $job, $jobs) = @ARGV;
# Without this a copy that did not start looked like a slow pattern without a name.
$SIG{__DIE__} = sub { print "::error title=pattern timing test stopped::$_[0]" if $ENV{CI} };
my (@pat, @src);
for my $f ("$tree/nginx.conf", glob("$tree/http.d/*.conf"), "$tree/h5bp/anubis/available/http.conf", glob("$tree/h5bp/web_performance/*.conf")) {
  open my $h, '<', $f or die "$f: $!"; my $in = 0;
  while (<$h>) {
    $in = 1, next if /^\s*map\s.*\{/; $in = 0 if /^\s*\}/;
    next unless $in && /^\s*("~(?:[^"\\]|\\.)*"|~\S+)\s/;
    push @pat, $1; (my $s = $f) =~ s{^\Q$tree\E/}{}; push @src, "$s:$.";
  }
}
die "only " . @pat . " patterns found\n" if @pat < 100;
my @mine = grep { $_ % $jobs == $job } 0 .. $#pat;
open my $c, '>', "$w/nginx.conf" or die;
print $c "worker_processes 1; pid $w/nginx.pid; error_log $w/error.log alert; pcre_jit on;\n", ($> == 0 ? "user root;\n" : ''),
  "events { worker_connections 64; }\nhttp { access_log off; large_client_header_buffers 4 32k; keepalive_requests 1000000; map_hash_bucket_size 256;\n";
for my $t (qw(client_body:- proxy:http_proxy fastcgi:http_fastcgi uwsgi:http_uwsgi scgi:http_scgi)) {
  my ($n, $m) = split /:/, $t; my $v = `$bin -V 2>&1`; print $c "${n}_temp_path $w/$n;\n" unless $v =~ /--without-${m}_module/;
}
print $c "map \$http_x_value \$r$_ { default 0; $pat[$_] 1; }\n" for 0 .. $#pat;
print $c "server { listen 127.0.0.1:$port;\n"; print $c "location = /$_ { return 200 \"\$r$_\"; }\n" for 0 .. $#pat; print $c "} }\n"; close $c;
system($bin, '-e', "$w/start.log", '-c', "$w/nginx.conf") == 0 or die "nginx did not start\n";
select undef, undef, undef, 0.3;
my ($s, $seen, %lim) = (undef, 0);
sub ask { my ($i, $v) = @_;
  $s ||= IO::Socket::INET->new(PeerAddr => "127.0.0.1:$port", Timeout => 5) or die "connect: $!";
  my $t = time; print $s "GET /$i HTTP/1.1\r\nHost: a\r\nX-Value: $v\r\n\r\n"; my $b = '';
  while ($b !~ /\r\n\r\n./s) { sysread($s, $b, 4096, length $b) or die "no answer from $src[$i]\n" }
  $b =~ m{^HTTP/1.1 200} or die "bad answer for $src[$i]: " . substr($b, 0, 60) . "\n"; 1000 * (time - $t) }
my @pre = ('', '/', 'POST:/', 'POST:/login/login?', 'POST:/index.php?%6c&', '0:GET:/', '0:GET:/threads/', 'GET:', '/?', '/x?a=1&', '/index.php?', 'a=1;', 'a=1; xf_style_id=', 'gzip, br', 'text/');
my @rep = ('/', '?', '&', '?&', '/?', '%', '%20', '+', '=', '&=', '&_xf=', ';', '; ', ';%', '; %', 'a', '1', '_', '.', '-', ',', ', ', 'index.php/', '/index.php?', '/admin.php?', 'i-', '../', 'threads/', 'utm_', 'sitemap-');
my $n = 0; my %slow;
PAT: for my $i (@mine) {
  for my $p (@pre) { for my $r (@rep, ' ', "\0sp%") { my $v;
    if ($r eq "\0sp%") { $v = $p . (' ' x ($size / 2)) . ('%' x ($size / 2)) } elsif ($r eq ' ') { $v = $p . 'a' . (' ' x $size) . 'b' } else { $v = $p . $r x ($size / length $r) }
    $v =~ s/^\s+/x/; $n++; my $ms = ask($i, $v);
    # nginx logs a pattern that gave up, and takes it for no match.
    my $z = -s "$w/error.log" // 0; if ($z > $seen) { $seen = $z; $lim{$i} //= [$p, $r] }
    if ($ms > $limit) { for (1, 2) { my $m = ask($i, $v); $ms = $m if $m < $ms } }
    if ($ms > $limit && $ms > ($slow{$i}[0] // 0)) { $slow{$i} = [$ms, $p, $r]; next PAT if $ms > 100 } } }
}
for my $i (sort { $a <=> $b } keys %slow) { my ($ms, $p, $r) = @{$slow{$i}}; $r = 'spaces, then %' if $r eq "\0sp%";
  printf "FAIL  %s: %.0f ms on '%s' + '%s' repeated  %s\n", $src[$i], $ms, $p, $r, substr($pat[$i], 0, 110);
  print "::error title=slow pattern::$src[$i]\n" if $ENV{CI} }
for my $i (sort { $a <=> $b } keys %lim) { my ($p, $r) = @{$lim{$i}}; $r = "spaces, then %" if $r eq "\0sp%";
  printf "FAIL  %s: gave up on '%s' + '%s' repeated, which reads as no match  %s\n", $src[$i], $p, $r, substr($pat[$i], 0, 110);
  print "::error title=pattern at a PCRE limit::$src[$i]\n" if $ENV{CI} }
printf "part %d: %d patterns, %d values of %d bytes, limit %s ms: %d slow\n", $job + 1, scalar @mine, $n, $size, $limit, scalar keys %slow;
exit(%slow || %lim ? 1 : 0);
PERL
CPUS=$(nproc 2>/dev/null || echo 2)
JOBS=${JOBS:-$(( CPUS > 12 ? 6 : (CPUS + 1) / 2 ))}
# Free ports: a random one was sometimes another connection's (1.7.44).
free_ports() {
  perl -MSocket -e 'my $n = shift; TRY: for (1 .. 200) { my $p = 10000 + int rand 20000; my @s;
    for my $i (0 .. $n - 1) { socket(my $s, PF_INET, SOCK_STREAM, 0); bind($s, pack_sockaddr_in($p + $i, INADDR_LOOPBACK)) or next TRY; push @s, $s }
    print $p; exit 0 } exit 1' "$JOBS"
}
PORT=${PORT:-$(free_ports)}
pids=() rc=0
for (( j = 0; j < JOBS; j++ )); do
  mkdir "$W/$j"
  perl "$W/run.pl" "$TREE" "$W/$j" "$(( PORT + j ))" "$NGINX_BIN" "${LIMIT_MS:-25}" "${SIZE:-8000}" "$j" "$JOBS" > "$W/$j/out" 2>&1 & pids+=($!)
done
for (( j = 0; j < JOBS; j++ )); do wait "${pids[j]}" || rc=1; cat "$W/$j/out"; done
(( rc == 0 )) && echo "patterns OK"
exit "$rc"
