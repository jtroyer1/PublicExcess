#!/usr/bin/env bash
# web/build.sh <out folder> [godot]   builds the browser version, ready to upload anywhere that serves plain files
set -euo pipefail
cd "$(dirname "$0")/.."
out=${1:?where to put it}; godot=${2:-godot}
mkdir -p "$out"; out=$(cd "$out" && pwd)
# The recordings are normally loose files that Godot ignores. A browser has no folder to keep them in, so in a
# scratch copy they are marked "keep", which packs them as they are.
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
git ls-files -z --cached --others --exclude-standard | xargs -0 cp --parents -t "$tmp"
rm "$tmp/voice/.gdignore"
for f in "$tmp"/voice/*.ogg; do printf '[remap]\n\nimporter="keep"\n' > "$f.import"; done
"$godot" --headless --path "$tmp" --import
"$godot" --headless --path "$tmp" --script res://web/bake.gd
"$godot" --headless --path "$tmp" --export-release Web "$out/index.html"
cp web/title.jpg web/licenses.txt "$out/"
rm -f "$out"/*.png
grep -aq "voice/$(ls voice | grep -m1 ogg)" "$out/index.pck"
