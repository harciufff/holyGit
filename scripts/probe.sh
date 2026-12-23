#!/bin/sh
# Run the Kitty graphics probe inside a real terminal (Ghostty).
set -eu
BIN="${1:-./holy}"
case "$BIN" in /*) ;; *) BIN="$(pwd)/$BIN" ;; esac
exec "$BIN" --probe-graphics
