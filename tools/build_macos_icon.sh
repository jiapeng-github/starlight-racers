#!/bin/bash
# Package the transparent macOS artwork into a multi-resolution native icon.
set -euo pipefail
project_dir="$(cd "$(dirname "$0")/.." && pwd)"
source_icon="$project_dir/assets/ui/app_icon_macos.png"
output_icon="$project_dir/assets/ui/app_icon_macos.icns"
temp_dir="$(mktemp -d "${TMPDIR:-/tmp}/starlight-icon.XXXXXX")"
trap 'rm -rf "$temp_dir"' EXIT
iconset="$temp_dir/Starlight.iconset"
mkdir -p "$iconset"

while read -r filename pixels; do
    sips -z "$pixels" "$pixels" "$source_icon" --out "$iconset/$filename.png" >/dev/null
done <<'SIZES'
icon_16x16 16
icon_16x16@2x 32
icon_32x32 32
icon_32x32@2x 64
icon_128x128 128
icon_128x128@2x 256
icon_256x256 256
icon_256x256@2x 512
icon_512x512 512
icon_512x512@2x 1024
SIZES

iconutil --convert icns --output "$output_icon" "$iconset"
printf 'Built %s\n' "$output_icon"
