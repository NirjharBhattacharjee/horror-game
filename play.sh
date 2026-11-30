#!/usr/bin/env bash
# Play the game from source on macOS or Linux: ./play.sh [godot args]
# tools/godot.sh downloads the pinned Godot once and checks its SHA-512.
set -euo pipefail
cd "$(dirname "$0")"
# Import every time, so assets that changed since the last pull are picked up.
tools/godot.sh --path . --headless --import --quit
exec tools/godot.sh --path . "$@"
