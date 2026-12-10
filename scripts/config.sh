#!/bin/bash
BASE_DIR="${BASE_DIR:-$HOME/wisata-pipeline}"
HOST="ckan.surabaya.go.id"
SLUG="banyaknya-kunjungan-wisatawan-nusantara-dan-wisatawan-mancanegara-menurut-tempat-wisata-tahun-2025"
API_PKG="https://$HOST/api/3/action/package_show?id=$SLUG"
DATA_URL="${DATA_URL:-https://$HOST/dataset/5c1cb1a5-8b39-42df-a8c3-48fff07fec6e/resource/3a969972-e959-462d-b37b-cbdd14830f0b/download/banyaknya-wisman-wisnus-2026.csv}"
RAW_DIR="$BASE_DIR/data/raw"
CLEAN_DIR="$BASE_DIR/data/clean"
SUMMARY_DIR="$BASE_DIR/data/summary"
LOG_DIR="$BASE_DIR/logs"
WEB_DATA_DIR="${WEB_DATA_DIR:-/var/www/html/data}"
TGL=$(date +%F)
JAM=$(date +%H%M)
mkdir -p "$RAW_DIR/$TGL" "$CLEAN_DIR/$TGL" "$SUMMARY_DIR" "$LOG_DIR"
log() { echo "$(date '+%F %T') [$1] $2" >> "$LOG_DIR/pipeline.log"; }



