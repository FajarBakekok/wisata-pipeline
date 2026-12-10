#!/bin/bash
source "$(dirname "$0")/config.sh"
ip route | grep -q '^default' || { log ERROR "Tidak ada default gateway"; exit 1; }
getent hosts "$HOST" > /dev/null || { log ERROR "DNS gagal untuk $HOST"; exit 1; }
curl -sI --max-time 10 "https://$HOST" > /dev/null || { log ERROR "HTTPS ke $HOST gagal"; exit 1; }
log INFO "Cek jaringan OK ($HOST)"
