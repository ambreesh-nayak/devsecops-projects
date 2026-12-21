set -euo pipefail
# Stand in for an immutable raw repository. No network, accounts or login data.
export NEXUS_RAW_URL=https://repository.invalid/repository/releases
export AUTH_FILE=/dev/null
export STORE="$PWD/build/remote"
mkdir -p "$STORE"
curl() {
  local src="" dest="" url=""
  while (( $# )); do
    case "$1" in
      --upload-file) shift; src=$1 ;;
      -o) shift; dest=$1 ;;
      https://*) url=$1 ;;
    esac
    shift
  done
  [[ "$url" == "$NEXUS_RAW_URL/release-watch/$(git rev-parse HEAD).zip" ]] || return 22
  local object="$STORE/${url##*/}"
  if [[ -n "$src" ]]; then
    [[ ! -e "$object" ]] || return 22
    cp "$src" "$object"
  elif [[ -n "${CORRUPT:-}" ]]; then
    printf truncated > "$dest"
  else
    cp "$object" "$dest"
  fi
}
export -f curl
bash ops/publish.sh
if bash ops/publish.sh; then exit 1; fi
export STORE="$PWD/build/corruption"
mkdir -p "$STORE"
if CORRUPT=yes bash ops/publish.sh; then exit 1; fi
