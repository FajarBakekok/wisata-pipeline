#!/bin/bash
# deploy_dashboard.sh - menyalin aset dashboard ke web root Apache.
# (Dipertahankan dari panduan teman; hanya ditambah daftar berkas di akhir.)
set -euo pipefail
BASE_DIR="${BASE_DIR:-$HOME/wisata-pipeline}"
WEB_ROOT="${WEB_ROOT:-/var/www/html}"
SRC="$BASE_DIR/dashboard"
DEST="$WEB_ROOT/dashboard"

if [ ! -f "$SRC/index.html" ] || [ ! -f "$SRC/app.js" ] || [ ! -f "$SRC/style.css" ]; then
  echo "Dashboard source files are missing in $SRC" >&2
  exit 1
fi
if [ ! -d "$DEST" ] || [ ! -w "$DEST" ]; then
  echo "Cannot write to $DEST. Ask SysAdmin to create it and grant owner/group write access." >&2
  exit 1
fi
install -m 644 "$SRC/index.html" "$DEST/index.html"
install -m 644 "$SRC/style.css" "$DEST/style.css"
install -m 644 "$SRC/app.js" "$DEST/app.js"
echo "Dashboard deployed to $DEST"
ls -l "$DEST"
