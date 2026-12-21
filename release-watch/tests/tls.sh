set -euo pipefail
umask 077
work=$(mktemp -d)
trap 'if [[ -n ${pid:-} ]]; then kill "$pid" || true; fi; rm -rf "$work"' EXIT
openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj /CN=localhost \
  -addext subjectAltName=DNS:localhost -keyout "$work/key" -out "$work/cert" 2>/dev/null
openssl s_server -accept 127.0.0.1:18443 -cert "$work/cert" -key "$work/key" -www -quiet &
pid=$!
curl --noproxy '*' --retry 5 --retry-connrefused --cacert "$work/cert" -fsS https://localhost:18443/ >/dev/null
rc=0
curl --noproxy '*' --resolve wrong.invalid:18443:127.0.0.1 --cacert "$work/cert" -fs https://wrong.invalid:18443/ >/dev/null || rc=$?
test "$rc" = 60
