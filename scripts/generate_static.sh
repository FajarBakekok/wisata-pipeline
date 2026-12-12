#!/bin/bash
# generate_static.sh - TAMBAHAN: membuat dashboard/ringkas.html (HTML + CSS, tanpa JavaScript)
# dari CSV di /var/www/html/data. Ini "halaman HTML yang di-generate Bash" sesuai alur kerja
# dosen, sekaligus cadangan bila JavaScript bermasalah saat demo. Membutuhkan: jq (opsional).
set -uo pipefail
export LC_ALL=C
DATA="${WEB_DATA_DIR:-/var/www/html/data}"
DEST="${WEB_ROOT:-/var/www/html}/dashboard"
OUT="$DEST/ringkas.html"
for f in ringkasan_wisata.csv top5_destinasi.csv per_kategori.csv per_bulan.csv qc_report.csv; do
  [ -s "$DATA/$f" ] || { echo "Belum ada $DATA/$f (jalankan publish.sh)" >&2; exit 1; }
done
[ -w "$DEST" ] || { echo "Tidak bisa menulis ke $DEST" >&2; exit 1; }
TMP=$(mktemp); trap 'rm -f "$TMP"' EXIT

esc()    { sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g' -e 's/"/\&quot;/g'; }
ribuan() { awk '{ s=$1; r=""; while (length(s)>3) { r="." substr(s,length(s)-2) r;
                  s=substr(s,1,length(s)-3) } print s r }'; }
nilai()  { awk -F, -v k="$1" '$1==k {print $2}' "$DATA/ringkasan_wisata.csv" | tr -d '\r'; }

# bars FILE KOLOM_LABEL KOLOM_NILAI [JUMLAH_BARIS]: batang CSS dari file CSV berurutan
bars() {
  tail -n +2 "$1" | tr -d '\r' | head -n "${4:-100}" | awk -F, -v L="$2" -v V="$3" '
    { lab[NR]=$L; val[NR]=$V+0; if (val[NR]>mx) mx=val[NR] }
    END { for (i=1;i<=NR;i++) printf "%s\t%d\t%.1f\n", lab[i], val[i], (mx>0 ? 100*val[i]/mx : 0) }' |
  while IFS=$'\t' read -r lab val w; do
    printf '<div class="r"><span class="l">%s</span><span class="t"><span class="b" style="width:%s%%"></span></span><span class="v">%s</span></div>\n' \
      "$(printf '%s' "$lab" | esc)" "$w" "$(echo "$val" | ribuan)"
  done
}

BARIS_BULAN=$(tail -n +2 "$DATA/per_bulan.csv" | tr -d '\r' | tail -n 12 | awk -F, '
  BEGIN { split("Jan Feb Mar Apr Mei Jun Jul Agu Sep Okt Nov Des", n, " ") }
  { printf "<tr><td>%s %s</td><td class=\"n\">%s</td><td class=\"n\">%s</td><td class=\"n\">%s</td></tr>\n",
      n[substr($1,6,2)+0], substr($1,1,4), $3, $2, $4 }')
BARIS_QC=$(tail -n +2 "$DATA/qc_report.csv" | tr -d '\r' | esc | awk -F, \
  '{ printf "<tr><td>%s</td><td class=\"n\">%s</td></tr>\n", $1, $2 }')

STATUS="belum tersedia"; MULAI="-"; DURASI="-"; NERR="-"
if command -v jq > /dev/null && [ -s "$DATA/status.json" ]; then
  STATUS=$(jq -r '.status' "$DATA/status.json" | esc)
  MULAI=$(jq -r '.mulai' "$DATA/status.json" | esc)
  DURASI=$(jq -r '.durasi_detik' "$DATA/status.json" | esc)
  NERR=$(jq -r '.jumlah_error' "$DATA/status.json" | esc)
fi
KLS="warn"; [ "$STATUS" = "OK" ] && KLS="ok"; [ "$STATUS" = "GAGAL" ] && KLS="bad"

cat > "$TMP" <<HTML
<!DOCTYPE html>
<html lang="id"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Ringkasan Kunjungan Wisata Surabaya</title>
<style>
body{margin:0;font:16px/1.5 system-ui,Arial,sans-serif;background:#F2F5F5;color:#17252E}
header{background:#123049;color:#fff;padding:24px 20px}
header h1{margin:0;font:700 1.8rem Georgia,serif} header p{margin:6px 0 0;color:#D6E4EA}
main{max-width:900px;margin:0 auto;padding:16px 20px 30px}
section{background:#fff;border:1px solid #D8E1E3;border-radius:10px;padding:14px 18px;margin:14px 0}
h2{margin:0 0 10px;font:700 1.15rem Georgia,serif}
.k{display:grid;grid-template-columns:repeat(auto-fit,minmax(170px,1fr));gap:10px}
.k div{border-top:4px solid #123049;background:#F7FAFA;padding:8px 10px}
.k b{display:block;font:700 1.5rem Georgia,serif}
.r{display:grid;grid-template-columns:minmax(120px,1.2fr) 1.4fr auto;gap:10px;padding:4px 0;align-items:center}
.t{background:#E8EEEF;height:12px;border-radius:4px;overflow:hidden;display:block}
.b{background:#167A8B;height:12px;display:block}.v{text-align:right}
table{width:100%;border-collapse:collapse;font-size:.9rem}
td,th{padding:4px 8px;border-bottom:1px solid #D8E1E3;text-align:left}.n{text-align:right}
.s{display:inline-block;padding:2px 10px;border-radius:999px;color:#fff;font-weight:700}
.ok{background:#1B7F4B}.warn{background:#A85A00}.bad{background:#C2452D}
.cat{border-left:5px solid #A85A00}.kecil{font-size:.85rem;color:#55686F}
a{color:#167A8B}
</style></head><body>
<header><h1>Ringkasan Kunjungan Wisata Surabaya</h1>
<p>Versi ringkas tanpa JavaScript. <a style="color:#9FD3DC" href="./">Buka dashboard interaktif</a></p></header>
<main>
<section><h2>Angka utama</h2><div class="k">
<div>Total wisnus<b>$(nilai total_wisnus | ribuan)</b></div>
<div>Total wisman<b>$(nilai total_wisman | ribuan)</b></div>
<div>Persen wisman<b>$(nilai persen_wisman)%</b></div>
<div>Destinasi<b>$(nilai jumlah_destinasi)</b></div>
<div>Periode<b style="font-size:1rem">$(nilai periode_awal) s/d $(nilai periode_akhir)</b></div>
</div></section>
<section><h2>5 destinasi terpopuler (wisnus + wisman)</h2>
$(bars "$DATA/top5_destinasi.csv" 1 5 5)</section>
<section><h2>Kunjungan menurut kategori</h2>
$(bars "$DATA/per_kategori.csv" 1 4)
<p class="kecil">Kategori adalah pengelompokan sederhana oleh tim, bukan klasifikasi resmi.</p></section>
<section><h2>12 bulan terakhir</h2>
<table><tr><th>Bulan</th><th class="n">Nusantara</th><th class="n">Mancanegara</th><th class="n">Total</th></tr>
$BARIS_BULAN
</table></section>
<section><h2>Kesehatan pipeline</h2>
<p><span class="s $KLS">$STATUS</span> mulai $MULAI, durasi $DURASI detik, error: $NERR</p>
<table><tr><th>Metrik kualitas data</th><th class="n">Nilai</th></tr>
$BARIS_QC
</table></section>
<section class="cat"><h2>Baca dengan hati-hati</h2><ul>
<li>Wisman jauh lebih kecil daripada wisnus: itu karakter data, bukan kesalahan.</li>
<li>Data 2026 belum satu tahun penuh: bandingkan bulan yang sama, bukan total tahunan.</li>
<li>Nilai nol dan angka sama dengan bulan lalu adalah penanda untuk dikonfirmasi, bukan vonis salah.</li>
</ul></section>
<section><h2>Unduh data bersih</h2><p>
<a href="../data/wisata_clean.csv" download>wisata_clean.csv</a> |
<a href="../data/ringkasan_wisata.csv" download>ringkasan_wisata.csv</a> |
<a href="../data/per_destinasi.csv" download>per_destinasi.csv</a> |
<a href="../data/qc_report.csv" download>qc_report.csv</a></p></section>
<p class="kecil"><b>Sumber data:</b> Satu Data Surabaya (Pemerintah Kota Surabaya, Dinas Kebudayaan,
Kepemudaan dan Olah Raga serta Pariwisata). Halaman dibuat otomatis oleh generate_static.sh
pada $(date '+%F %T').</p>
</main></body></html>
HTML
install -m 644 "$TMP" "$OUT"
echo "Halaman ringkas dibuat: $OUT"
