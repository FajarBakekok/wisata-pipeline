#!/bin/bash
# run_pipeline.sh
DIR="$(cd "$(dirname "$0")" && pwd)"
source "$DIR/config.sh"
exec 9> /tmp/wisata_pipeline.lock
flock -n 9 || { log WARN "Pipeline sebelumnya masih berjalan, dilewati"; exit 0; }
MULAI=$(date +%s)
log INFO "===== Pipeline mulai ====="
"$DIR/ingest_wisata.sh" || { log ERROR "Ingestion gagal, pipeline berhenti"; exit 1; }
"$DIR/proses_weblog.sh"
"$DIR/clean_wisata.sh" || exit 1
"$DIR/stats_wisata.sh"
"$DIR/publish.sh"
log INFO "Resource: load $(cut -d' ' -f1-3 /proc/loadavg), RAM $(free -m | awk '/Mem/ {print $3"/"$2" MB"}')"
log INFO "===== Pipeline selesai ($(( $(date +%s) - MULAI )) detik) ====="
