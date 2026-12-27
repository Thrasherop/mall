#!/bin/sh
# Exports room/ to room/build. GODOT must be a Godot 4.7.2 binary with web templates installed.
set -e
cd "$(dirname "$0")/../room"; mkdir -p build
"${GODOT:-godot}" --headless --path . --import
"${GODOT:-godot}" --headless --path . --export-release Web build/index.html
test -s build/index.pck
