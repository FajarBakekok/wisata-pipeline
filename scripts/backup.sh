#!/bin/bash
source "$(dirname "$0")/config.sh"
BACKUP_DIR="${BACKUP_DIR:-$HOME/backup}"
KEEP_DAYS="${KEEP_DAYS:-7}"
mkdir -p "$BACKUP_DIR" && chmod 700 "$BACKUP_DIR"

# tunggu pipeline yang sedang jalan
exec 9> /tmp/wisata_pipeline.lock
flock -w 120 9 || { log WARN "Pipeline masih berjalan, backup ditunda"; exit 1; }

FILE="$BACKUP_DIR/wisata-$(date +%F_%H%M).tar.gz"
if tar czf "$FILE" -C "$BASE_DIR" data logs; then
  sha256sum "$FILE" > "$FILE.sha256"
  log INFO "Backup OK: $FILE ($(du -h "$FILE" | cut -f1))"
else
  log ERROR "Backup gagal"; rm -f "$FILE"; exit 1
fi

find "$BACKUP_DIR" -name 'wisata-*.tar.gz*' -mtime +"$KEEP_DAYS" -delete
log INFO "Backup lebih dari $KEEP_DAYS hari dibersihkan"
