#!/bin/bash
# render.sh <fig_dir> [name...] : HTML -> PNG at 2x with headless Chrome (own profile dir). Run with bash.
DIR="$1"; shift
CHROME="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PROFILE="${PROFILE:-$(mktemp -d)}"  # throwaway Chrome profile
names="$@"; [ -z "$names" ] && names=$(python3 -I -c "import json,sys;print(' '.join(json.load(open(sys.argv[1]))))" "$DIR/sizes.json")
for n in $names; do
  read W H < <(python3 -I -c "import json,sys;w,h=json.load(open(sys.argv[1]))[sys.argv[2]];print(w,h)" "$DIR/sizes.json" "$n")
  "$CHROME" --headless=new --disable-gpu --hide-scrollbars --no-first-run --no-default-browser-check \
    --user-data-dir="$PROFILE" --force-device-scale-factor=2 --window-size=$W,$H \
    --screenshot="$DIR/$n.png" "file://$DIR/$n.html" >/dev/null 2>&1
  echo "$n $(sips -g pixelWidth -g pixelHeight "$DIR/$n.png" 2>/dev/null | awk '/pixel/{printf "%s ", $2}')"
done
