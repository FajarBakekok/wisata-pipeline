#!/bin/bash
source "$(dirname "$0")/config.sh"
M="$CLEAN_DIR/wisata_clean.csv"
[ -s "$M" ] || { log ERROR "Data bersih tidak ada, statistik dilewati"; exit 1; }

awk -F, -v out="$SUMMARY_DIR" '
NR>1 {
  n++; w=$6; s=$7;
  TW+=w; TS+=s;
  yw[$2]+=w; ys[$2]+=s;
  mw[$1]+=w; ms[$1]+=s;
  dw[$4]+=w; ds[$4]+=s; dk[$4]=$5;
  kw[$5]+=w; ks[$5]+=s;
  if (n==1 || $1<mn) mn=$1;
  if (n==1 || $1>mx) mx=$1;
}
END {
  f=out "/ringkasan_wisata.csv";
  nd=0; for (d in dw) nd++;
  print "metrik,nilai" > f;
  print "total_baris," n > f;
  print "jumlah_destinasi," nd > f;
  print "periode_awal," mn > f;
  print "periode_akhir," mx > f;
  print "total_wisman," TW > f;
  print "total_wisnus," TS > f;
  print "persen_wisman," sprintf("%.2f", 100*TW/(TW+TS)) > f;
  f=out "/per_tahun.csv";      print "tahun,wisman,wisnus,total" > f; for (k in yw) print k "," yw[k] "," ys[k] "," yw[k]+ys[k] > f;
  f=out "/per_bulan.csv";      print "tanggal,wisman,wisnus,total" > f; for (k in mw) print k "," mw[k] "," ms[k] "," mw[k]+ms[k] > f;
  f=out "/per_kategori.csv";   print "kategori,wisman,wisnus,total" > f; for (k in kw) print k "," kw[k] "," ks[k] "," kw[k]+ks[k] > f;
  f=out "/per_destinasi.csv";  print "destinasi,kategori,wisman,wisnus,total" > f; for (k in dw) print k "," dk[k] "," dw[k] "," ds[k] "," dw[k]+ds[k] > f;
}' "$M"

sortcsv() { { head -n 1 "$1"; tail -n +2 "$1" | LC_ALL=C sort -t, "${@:2}"; } > "$1.tmp" && mv "$1.tmp" "$1"; }
sortcsv "$SUMMARY_DIR/per_tahun.csv" -k1,1
sortcsv "$SUMMARY_DIR/per_bulan.csv" -k1,1
sortcsv "$SUMMARY_DIR/per_kategori.csv" -k4,4nr
sortcsv "$SUMMARY_DIR/per_destinasi.csv" -k5,5nr
{ head -n 1 "$SUMMARY_DIR/per_destinasi.csv"; tail -n +2 "$SUMMARY_DIR/per_destinasi.csv" | head -n 5; } > "$SUMMARY_DIR/top5_destinasi.csv"
log INFO "Statistik diperbarui"
