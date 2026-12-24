#!/bin/sh
# Builds the browser version into build/web. Usage: tools/build_web.sh <path to godot>
set -e
cd "$(dirname "$0")/.."
mkdir -p build/web && touch build/.gdignore
"${1:-godot}" --headless --path . --export-release Web build/web/index.html
base64 -w0 build/web/index.pck > build/web/city.txt
rm -f build/web/index.pck build/web/index.png build/web/*icon*
