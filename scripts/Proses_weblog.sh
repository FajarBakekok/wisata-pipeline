#!/bin/bash
source "$(dirname "$0")/config.sh"
SRC="${WEBLOG_SRC:-/var/log/apache2/access.log}"
[ -r "$SRC" ] || { log ERROR "Tidak bisa membaca $SRC (cek keanggotaan grup adm)"; exit 1; }
mkdir -p "$RAW_DIR/weblog/$TGL"
RAW="$RAW_DIR/weblog/$TGL/access_${JAM}.log"
cp "$SRC" "$RAW"
OUT="$CLEAN_DIR/$TGL/weblog_clean.csv"
REJ="$CLEAN_DIR/$TGL/weblog_rejected.txt"

echo "ip,waktu,method,path,status,bytes,kelas_status" > "$OUT"
awk -F'"' '
{
  split($1, a, " "); split($2, r, " "); split($3, s, " ");
  ip=a[1]; ts=a[4]; sub(/^[[]/, "", ts);
  method=r[1]; path=r[2]; st=s[1]; by=s[2];
  if (ip=="" || ts=="" || method !~ /^[A-Z]+$/ || st !~ /^[0-9][0-9][0-9]$/) { print $0 > "/dev/stderr"; next }
  if (by=="-") by=0;
  gsub(/,/, "%2C", path);
  kl=(st<300 ? "Sukses" : st<400 ? "Redirect" : st<500 ? "Error klien" : "Error server");
  print ip "," ts "," method "," path "," st "," by "," kl;
}' "$RAW" 2> "$REJ" >> "$OUT"

echo "status,jumlah" > "$SUMMARY_DIR/weblog_status.csv"
tail -n +2 "$OUT" | cut -d, -f5 | sort | uniq -c | sort -nr | awk '{print $2","$1}' >> "$SUMMARY_DIR/weblog_status.csv"
echo "path,jumlah" > "$SUMMARY_DIR/weblog_top_path.csv"
tail -n +2 "$OUT" | cut -d, -f4 | sort | uniq -c | sort -nr | head -n 5 | awk '{print $2","$1}' >> "$SUMMARY_DIR/weblog_top_path.csv"
log INFO "Weblog: valid=$(($(wc -l < "$OUT")-1)) ditolak=$(wc -l < "$REJ")"
