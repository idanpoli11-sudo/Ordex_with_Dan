#!/usr/bin/env bash
# Screenshot a URL at an exact size with headless Chrome (no extra installs).
# Usage: capture.sh <url> <out.png> <width> <height>
set -euo pipefail

url="$1"; out="$2"; w="${3:-1440}"; h="${4:-1024}"

find_chrome() {
  # 1) Chromium that Playwright already downloaded
  local c
  c=$(find "$HOME/Library/Caches/ms-playwright" -maxdepth 6 -type f -perm +111 \
        \( -name "Google Chrome for Testing" -o -name "Chromium" \) 2>/dev/null | sort -r | head -1 || true)
  [ -n "$c" ] && { echo "$c"; return; }
  # 2) Regular Chrome
  for c in "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
           "/Applications/Chromium.app/Contents/MacOS/Chromium"; do
    [ -x "$c" ] && { echo "$c"; return; }
  done
  command -v google-chrome chromium 2>/dev/null | head -1
}

chrome=$(find_chrome)
[ -z "$chrome" ] && { echo "No Chrome/Chromium found. Install Google Chrome or run: npx playwright install chromium" >&2; exit 1; }

mkdir -p "$(dirname "$out")"
profile=$(mktemp -d)
"$chrome" --headless=new --disable-gpu --hide-scrollbars --no-first-run \
  --user-data-dir="$profile" --force-device-scale-factor=1 \
  --window-size="${w},${h}" --virtual-time-budget=5000 \
  --screenshot="$out" "$url" >/dev/null 2>&1 || true
rm -rf "$profile"

[ -s "$out" ] || { echo "Screenshot failed for $url" >&2; exit 1; }
echo "$out (${w}x${h})"
