#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -n "${GODOT_BIN:-}" ]]; then
  exec "$GODOT_BIN" --path .
elif command -v godot >/dev/null 2>&1; then
  exec godot --path .
elif [[ -x /Applications/Godot.app/Contents/MacOS/Godot ]]; then
  exec /Applications/Godot.app/Contents/MacOS/Godot --path .
else
  echo '请安装 Godot 4.6.3，或使用 GODOT_BIN=/path/to/Godot bash tools/run.sh。' >&2
  exit 1
fi

