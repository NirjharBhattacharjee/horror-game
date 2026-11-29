#!/usr/bin/env bash
# The whole `checks` CI job. Run it before every push:
#   uv run --with-requirements requirements-dev.txt tools/check.sh
set -euo pipefail
cd "$(dirname "$0")/.."

# Every GDScript file outside hidden folders (.godot, .worktrees, .venv, ...).
gd_files() { find . -name '*.gd' -not -path '*/.*' -print0; }

echo "== format"
gd_files | xargs -0 -r gdformat --check
echo "== lint"
gd_files | xargs -0 -r gdlint
echo "== tests"
# The import builds .godot/ (the class_name cache the tests need).
tools/godot.sh --headless --import
tools/godot.sh --headless --script res://tests/run.gd
