#!/usr/bin/env bash
# Play the game from source on macOS or Linux: ./play.sh [godot args]
# tools/godot.sh downloads the pinned Godot once and checks its SHA-512.
set -euo pipefail
cd "$(dirname "$0")"
if [[ ! -d .godot ]]; then
  tools/godot.sh --path . --headless --import --quit
fi
exec tools/godot.sh --path . "$@"
