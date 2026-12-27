#!/bin/sh
# Exports room/ to room/build. GODOT must be a Godot 4.7.2 binary with web templates installed.
set -e
cd "$(dirname "$0")/../room"; mkdir -p build
"${GODOT:-godot}" --headless --path . --import
"${GODOT:-godot}" --headless --path . --export-release Web build/index.html
for room in library gallery worlds; do "${GODOT:-godot}" --headless --path . --export-pack "$room" "build/$room.pck"; test -s "build/$room.pck"; done      # rooms that arrive while people walk
test -s build/index.pck
