#!/bin/bash
# Regenerates report/figures from _source/data. Needs Python 3 and Google Chrome.
#   bash _source/tools/make_figures.sh
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$(dirname "$HERE")"
FIG="$(dirname "$SRC")/figures"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
python3 -I "$HERE/figures.py" "$TMP" "$SRC/data"
PROFILE="$TMP/chrome-profile" bash "$HERE/render.sh" "$TMP"
cp "$TMP"/fig_*.png "$TMP"/fig_*.svg "$FIG"/
cp "$TMP/sizes.json" "$SRC/data/sizes.json"
echo "Figures written to $FIG"
