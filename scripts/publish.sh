#!/bin/bash
# publish.sh
source "$(dirname "$0")/config.sh"
[ -w "$WEB_DATA_DIR" ] || { log ERROR "Tidak bisa menulis ke $WEB_DATA_DIR (minta SysAdmin atur izin)"; exit 1; }
cp "$CLEAN_DIR/wisata_clean.csv" "$SUMMARY_DIR"/*.csv "$CLEAN_DIR/$TGL/weblog_clean.csv" "$WEB_DATA_DIR/"
log INFO "Publish ke $WEB_DATA_DIR OK"
