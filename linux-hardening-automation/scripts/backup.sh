#!/usr/bin/env bash
# backup.sh - timestamped backup of a directory with checksum and retention.
# Usage: backup.sh <source_dir> <backup_dir> [keep_count]
set -euo pipefail

SRC=${1:?Usage: $0 <source_dir> <backup_dir> [keep_count]}
DEST=${2:?Usage: $0 <source_dir> <backup_dir> [keep_count]}
KEEP=${3:-5}

[[ -d $SRC ]] || { echo "error: $SRC is not a directory" >&2; exit 1; }
mkdir -p "$DEST"

NAME="$(basename "$SRC")_$(date +%Y%m%d_%H%M%S).tar.gz"
tar -czf "$DEST/$NAME" -C "$(dirname "$SRC")" "$(basename "$SRC")"
(cd "$DEST" && sha256sum "$NAME" > "$NAME.sha256")
echo "Backup created: $DEST/$NAME"

# Keep only the newest $KEEP backups of this source.
mapfile -t OLD < <(find "$DEST" -maxdepth 1 -name "$(basename "$SRC")_*.tar.gz" -printf '%T@ %p\n' \
  | sort -rn | tail -n +$((KEEP + 1)) | cut -d' ' -f2-)
for f in "${OLD[@]}"; do
  rm -f -- "$f" "$f.sha256"
  echo "Removed old backup: $f"
done
