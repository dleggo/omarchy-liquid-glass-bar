#!/bin/bash
# Rebuild the .qsb shaders after editing a .frag (needs qt6-shadertools).
set -euo pipefail
cd "$(dirname "$0")"
for f in press sheen; do
  /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$f.frag.qsb" "$f.frag"
done
