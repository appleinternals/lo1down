#!/usr/bin/env bash
pkill -f iproxy 2>/dev/null || true
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
GASTER="${GASTER:-$DIR/gaster/gaster}"
[ ! -x "$GASTER" ] && GASTER="$(command -v gaster || true)"

is_dfu() {
  grep -q '^1227$' /sys/bus/usb/devices/*/idProduct 2>/dev/null
}

is_pwnd() {
  grep -q 'PWND:\[' /sys/bus/usb/devices/*/serial 2>/dev/null
}

cleanup() {
  if [ -n "${GPID:-}" ] && kill -0 "$GPID" 2>/dev/null; then
    kill "$GPID" 2>/dev/null || true
    wait "$GPID" 2>/dev/null || true
  fi
}
trap cleanup EXIT INT TERM

if ! is_pwnd; then
  if [ -z "$GASTER" ] || [ ! -x "$GASTER" ]; then
    echo "[-] gaster binary not found" >&2
    exit 1
  fi

  if ! is_dfu; then
    echo "[*] Waiting for device in DFU mode (05ac:1227)..."
    until is_dfu || is_pwnd; do
      sleep 1
    done
    sleep 1
  fi

  if ! is_pwnd; then
    echo "[*] DFU detected, running gaster..."
    "$GASTER" pwn >/tmp/gaster_run.log 2>&1 &
    GPID=$!

    OK=0
    for _ in $(seq 1 60); do
      if is_pwnd; then
        OK=1
        break
      fi
      if ! kill -0 "$GPID" 2>/dev/null; then
        sleep 1
        is_pwnd && OK=1
        break
      fi
      sleep 1
    done

    cleanup
    GPID=""

    if [ "$OK" -ne 1 ]; then
      echo "[-] Timed out waiting for PWND state. Log:" >&2
      cat /tmp/gaster_run.log >&2 || true
      exit 1
    fi
  fi

  echo "[+] Device ready in PWND mode, continuing..."
  sleep 2
else
  echo "[+] Device already in PWND mode, skipping gaster."
fi

cd "$DIR"
exec ./downr1n.sh "$@"
