#!/bin/bash
# status_pipeline.sh - TAMBAHAN: membuat status.json (kesehatan pipeline) dari pipeline.log.
# Dibaca dashboard dan generate_static.sh. Membutuhkan: jq.
set -uo pipefail
source "$(dirname "$0")/config.sh"      # BASE_DIR, LOG_DIR, WEB_DATA_DIR, fungsi log
LOGF="$LOG_DIR/pipeline.log"
OUT="$WEB_DATA_DIR/status.json"
command -v jq > /dev/null || { echo "jq belum terpasang (sudo apt install jq)" >&2; exit 1; }
[ -r "$LOGF" ] || { echo "Belum ada $LOGF, jalankan run_pipeline.sh dulu" >&2; exit 1; }
[ -w "$WEB_DATA_DIR" ] || { echo "Tidak bisa menulis ke $WEB_DATA_DIR" >&2; exit 1; }

# Ambil eksekusi terakhir: waktu mulai, selesai, durasi, jumlah ERROR dan WARN sesudah mulai
IFS='|' read -r MULAI SELESAI DURASI NERR NWARN < <(awk '
  /Pipeline mulai/   { mulai = $1 " " $2; selesai = ""; dur = ""; err = 0; warn = 0; next }
  /Pipeline selesai/ { selesai = $1 " " $2
                       if (match($0, /\([0-9]+ detik\)/)) dur = substr($0, RSTART + 1, RLENGTH - 8)
                       next }
  /\[ERROR\]/ { err++ }
  /\[WARN\]/  { warn++ }
  END { printf "%s|%s|%s|%d|%d\n", mulai, selesai, dur, err, warn }' "$LOGF")

if [ -z "$MULAI" ]; then STATUS="BELUM PERNAH JALAN"
elif [ -z "$SELESAI" ]; then STATUS="GAGAL"
elif [ "$NERR" -gt 0 ]; then STATUS="SELESAI DENGAN ERROR"
else STATUS="OK"; fi

RES=$(grep 'Resource:' "$LOGF" | tail -n 1 | sed 's/^.*Resource: //' || true)
BKP=$(grep 'Backup OK' "$LOGF" | tail -n 1 | awk '{print $1" "$2}' || true)

jq -n --arg status "$STATUS" --arg mulai "$MULAI" --arg selesai "$SELESAI" \
  --arg durasi "$DURASI" --argjson err "$NERR" --argjson warn "$NWARN" \
  --arg resource "$RES" --arg backup "$BKP" --arg dibuat "$(date '+%F %T')" \
  '{status:$status, mulai:$mulai, selesai:$selesai, durasi_detik:$durasi,
    jumlah_error:$err, jumlah_warn:$warn, resource:$resource,
    backup_terakhir:$backup, dibuat:$dibuat}' > "$OUT.tmp" \
  && chmod 644 "$OUT.tmp" && mv "$OUT.tmp" "$OUT"
echo "status.json diperbarui: status=$STATUS error=$NERR"
