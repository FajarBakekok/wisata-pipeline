#!/bin/bash
source "$(dirname "$0")/config.sh"
IN="$RAW_DIR/latest.csv"
[ -s "$IN" ] || { log ERROR "Belum ada data mentah ($IN)"; exit 1; }
OUT="$CLEAN_DIR/$TGL/wisata_clean.csv"
REJ="$CLEAN_DIR/$TGL/wisata_rejected.txt"
QC="$CLEAN_DIR/$TGL/qc_report.csv"
P1=$(mktemp); P2=$(mktemp); QCT=$(mktemp)
: > "$REJ"
# Tahap 1: rapikan, validasi, ubah bulan teks jadi angka, beri kategori
awk -F';' -v qc="$QCT" '
BEGIN {
  OFS=","; cr=sprintf("%c", 13);
  split("januari februari maret april mei juni juli agustus september oktober november desember", nm, " ");
  for (i=1; i<=12; i++) bln[substr(nm[i], 1, 3)]=sprintf("%02d", i);
  bln["agt"]="08"; bln["may"]="05"; bln["aug"]="08"; bln["oct"]="10"; bln["dec"]="12";
}
NR==1 { next }
{
  gsub(cr, "");
  if ($0 ~ /^[ ;]*$/) next;
  raw++;
  dest=$5; wm=$6; wn=$7; per=$8; thn=$9;
  gsub(/^ +| +$/, "", dest); gsub(/ +/, " ", dest); gsub(/,/, " ", dest);
  dest=toupper(dest);
  if (dest != $5) rapi++;
  gsub(/^ +| +$/, "", wm); gsub(/^ +| +$/, "", wn); gsub(/^ +| +$/, "", per);
  gsub(/^ +| +$/, "", thn);
  m=bln[tolower(substr(per, 1, 3))];
  if (dest=="" || m=="" || thn !~ /^[0-9][0-9][0-9][0-9]$/ || wm !~ /^[0-9]+$/ || wn !~ /^[0-9]+$/) { print $0 > "/dev/stderr"; tolak++; next }
  kat="Rekreasi dan kota";
  if (dest ~ /^MUSEUM/) kat="Museum";
  else if (dest ~ /^MAKAM/) kat="Makam";
  else if (dest ~ /^ARCA/ || dest ~ /^RUMAH LAHIR/) kat="Situs sejarah";
  print thn "-" m "-01", thn, m+0, dest, kat, wm+0, wn+0;
}
END { print "baris_mentah," raw+0 > qc; print "nama_dirapikan," rapi+0 > qc; print "baris_ditolak," tolak+0 > qc }
' "$IN" 2>> "$REJ" | LC_ALL=C sort -t, -s -u -k4,4 -k1,1 > "$P1"
# Tahap 2: hitung total dan persentase, tandai nilai mencurigakan
awk -F, '
BEGIN { OFS="," }
{
  tot=$6+$7;
  pct=(tot>0 ? sprintf("%.2f", 100*$6/tot) : "0.00");
  nol=(tot==0 ? "Ya" : "Tidak");
  sama=($4==pd && $6==pw && $7==pn && tot>0 ? "Ya" : "Tidak");
  pd=$4; pw=$6; pn=$7;
  print $1, $2, $3, $4, $5, $6, $7, tot, pct, nol, sama;
}' "$P1" | LC_ALL=C sort -t, -k1,1 -k4,4 > "$P2"
echo "tanggal,tahun,bulan,destinasi,kategori,wisman,wisnus,total,persen_wisman,flag_nol,flag_sama_bulan_lalu" > "$OUT"
cat "$P2" >> "$OUT"
# Laporan kualitas data (bukti before/after untuk laporan)
MENTAH=$(awk -F, '$1=="baris_mentah" {print $2}' "$QCT")
TOLAK=$(awk -F, '$1=="baris_ditolak" {print $2}' "$QCT")
BERSIH=$(wc -l < "$P2")
{
  echo "metrik,nilai"
  cat "$QCT"
  echo "duplikat_kunci,$((MENTAH-TOLAK-BERSIH))"
  echo "baris_bersih,$BERSIH"
  awk -F, '$10=="Ya" {a++} $11=="Ya" {b++} END {print "flag_nol," a+0; print "flag_sama_bulan_lalu," b+0}' "$P2"
  echo "destinasi_unik,$(cut -d, -f4 "$P2" | sort -u | wc -l)"
  echo "periode_awal,$(head -n 1 "$P2" | cut -d, -f1)"
  echo "periode_akhir,$(tail -n 1 "$P2" | cut -d, -f1)"
} | awk 'NR==1 || !seen[$0]++' > "$QC"
cp "$OUT" "$CLEAN_DIR/wisata_clean.csv"
cp "$QC" "$SUMMARY_DIR/qc_report.csv"
log INFO "Cleaning: mentah=$MENTAH ditolak=$TOLAK bersih=$BERSIH"
rm -f "$P1" "$P2" "$QCT"
