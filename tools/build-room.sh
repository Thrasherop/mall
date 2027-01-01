#!/bin/sh
# Exports room/ to room/build. GODOT must be a Godot 4.7.2 binary with web templates installed.
set -e
cd "$(dirname "$0")/.."; [ ! -f node_modules/roomkit/roomkit.mjs ] || node node_modules/roomkit/roomkit.mjs; [ -s room/kit/VERSION ] || { echo "The room kit isn't here yet: run npm ci" >&2; exit 1; }
node tools/presets.mjs; node tools/pictures.mjs; cd room; mkdir -p build; rm -f build/*.pck build/index.html      # so that a failed export can't pass for a finished one
"${GODOT:-godot}" --headless --path . --import
"${GODOT:-godot}" --headless --path . --export-release Web build/index.html
for room in library gallery worlds horses arcade; do "${GODOT:-godot}" --headless --path . --export-pack "$room" "build/$room.pck"; test -s "build/$room.pck"; done      # rooms that arrive while people walk
test -s build/index.pck
