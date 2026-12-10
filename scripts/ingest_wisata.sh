#!/bin/bash
DIR="$(cd "$(dirname "$0")" && pwd)"
source "$DIR/config.sh"
"$DIR/cek_jaringan.sh" || exit 1
URL=$(curl -sf --max-time 30 "$API_PKG" | jq -r '[.result.resources[] | select(.format=="CSV")] | last | .url' 2>/dev/null)
case "$URL" in
  http*) log INFO "URL dari API CKAN: $URL" ;;
  *) URL="$DATA_URL"; log WARN "API CKAN tidak memberi URL, memakai URL tetap" ;;
esac
TMP=$(mktemp)
if ! curl -sf --retry 3 --retry-delay 2 --max-time 60 "$URL" -o "$TMP"; then
  log ERROR "Unduh CSV gagal: $URL"; rm -f "$TMP"; exit 1
fi
if [ "$(wc -l < "$TMP")" -lt 2 ] || ! head -n 1 "$TMP" | grep -qi 'nama_destinasi'; then
  log ERROR "File bukan CSV wisata yang valid"; mv "$TMP" "$RAW_DIR/$TGL/wisata_${JAM}.invalid"; exit 1
fi
HASH=$(sha256sum "$TMP" | cut -d' ' -f1)
if [ -f "$RAW_DIR/latest.sha256" ] && [ "$HASH" = "$(cat "$RAW_DIR/latest.sha256")" ]; then
  log INFO "Data tidak berubah sejak penarikan terakhir"; rm -f "$TMP"; exit 0
fi
chmod 644 "$TMP"
mv "$TMP" "$RAW_DIR/$TGL/wisata_${JAM}.csv"
cp "$RAW_DIR/$TGL/wisata_${JAM}.csv" "$RAW_DIR/latest.csv"
echo "$HASH" > "$RAW_DIR/latest.sha256"
log INFO "Data baru disimpan: wisata_${JAM}.csv ($(wc -l < "$RAW_DIR/latest.csv") baris)"
