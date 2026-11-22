#!/usr/bin/env bash
# Full suite: import (class cache) + tests. Exit 0 = green.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
"$GODOT" --headless --import >/dev/null 2>&1 || true
"$GODOT" --headless --script res://tests/run_tests.gd -- "$@"
