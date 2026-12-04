#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
engine="${GODOT_BIN:-godot}"
mkdir -p build/web
touch build/.gdignore
"$engine" --headless --editor --path . --import --quit
"$engine" --headless --path . --script res://tests/test_game.gd
"$engine" --headless --path . --script res://tests/test_ui.gd
"$engine" --headless --path . --script res://tests/playthrough.gd
"$engine" --headless --path . --export-release Web build/web/index.html
cp assets/studio-splash.png assets/icon.svg build/web/
cp docs/STORY.md build/web/story.txt
touch build/web/.nojekyll
