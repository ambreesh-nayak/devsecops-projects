set -euo pipefail
for image in quay.io/centos/centos:stream9 registry.access.redhat.com/ubi9/ubi:latest; do
  podman run --rm --network none --read-only --user 10001:10001 --cap-drop all \
    --security-opt no-new-privileges "$image" sh -ec '
      . /etc/os-release
      case "$ID" in centos|rhel) ;; *) exit 1 ;; esac
      test "$(id -u)" = 10001
      test ! -w /etc
    '
done
tmp=$(mktemp -d)
trap 'podman rm -f release-report >/dev/null; rm -rf "$tmp"' EXIT
printf '{"ms":200,"status":200}\n%.0s' {1..20} | python3 watch.py prod > "$tmp/index.html"
chmod 755 "$tmp"
podman run -d --name release-report -p 127.0.0.1:18181:80 \
  -v "$tmp:/usr/local/apache2/htdocs:ro" docker.io/library/httpd:2.4-alpine
curl -fsS --retry 10 --retry-all-errors --retry-delay 1 http://127.0.0.1:18181/ | cmp - "$tmp/index.html"
