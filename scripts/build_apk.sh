#!/usr/bin/env bash
# Runs "flutter build apk" with the given options. When the servers that hold the
# build tools are too busy, it waits and tries again. Other errors stop at once.
set -uo pipefail
cd "$(dirname "$0")/../app"
log=$(mktemp)
for wait in 30 60 120 0; do
  flutter build apk "$@" 2>&1 | tee "$log" && exit 0
  if [ "$wait" -eq 0 ] || ! grep -qE "status code (429|5[0-9][0-9])|Could not (GET|HEAD)|Read timed out|Connection reset" "$log"; then
    exit 1
  fi
  echo "The download server is busy. Trying again in $wait seconds."
  sleep "$wait"
done
