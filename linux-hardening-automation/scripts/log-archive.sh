#!/usr/bin/env bash
# log-archive.sh - compress logs older than N days into a dated tarball and delete old archives.
# Usage: log-archive.sh <log_dir> [archive_dir] [days_old] [keep_archives_days]
set -euo pipefail

LOG_DIR=${1:?Usage: $0 <log_dir> [archive_dir] [days_old] [keep_days]}
ARCHIVE_DIR=${2:-$LOG_DIR/archive}
DAYS_OLD=${3:-7}
KEEP_DAYS=${4:-30}

[[ -d $LOG_DIR ]] || { echo "error: $LOG_DIR is not a directory" >&2; exit 1; }
mkdir -p "$ARCHIVE_DIR"

STAMP=$(date +%Y%m%d_%H%M%S)
ARCHIVE="$ARCHIVE_DIR/logs_${STAMP}.tar.gz"
LIST=$(mktemp)
trap 'rm -f "$LIST"' EXIT

find "$LOG_DIR" -maxdepth 1 -type f -name '*.log' -mtime +"$DAYS_OLD" -printf '%f\n' > "$LIST"

if [[ ! -s $LIST ]]; then
  echo "No logs older than $DAYS_OLD days in $LOG_DIR"
else
  tar -czf "$ARCHIVE" -C "$LOG_DIR" -T "$LIST"
  while IFS= read -r f; do rm -f -- "$LOG_DIR/$f"; done < "$LIST"
  echo "Archived $(wc -l < "$LIST") file(s) to $ARCHIVE"
  echo "$(date -Is) $ARCHIVE" >> "$ARCHIVE_DIR/archive.log"
fi

find "$ARCHIVE_DIR" -maxdepth 1 -name 'logs_*.tar.gz' -mtime +"$KEEP_DAYS" -print -delete
