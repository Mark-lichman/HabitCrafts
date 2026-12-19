#!/usr/bin/env bash
# Render one sheet: render.sh <dir>/sheet.html -> sheet.pdf (and sheet.png when --png).
set -euo pipefail
html="$1"; dir=$(cd "$(dirname "$html")" && pwd -W); base=$(basename "$html" .html)
CH="/c/Program Files/Google/Chrome/Application/chrome.exe"
"$CH" --headless=new --disable-gpu --no-pdf-header-footer --print-to-pdf="$dir/$base.pdf" "file:///$dir/$base.html" 2>/dev/null
if [ "${2:-}" = "--png" ]; then
  "$CH" --headless=new --disable-gpu --hide-scrollbars --window-size=1240,1754 --screenshot="$dir/$base.png" "file:///$dir/$base.html" 2>/dev/null
fi
ls -la "$dir/$base".* | awk '{print $5, $9}'
