#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
source_project="$PWD"
bake_project="$(mktemp -d)"
trap 'rm -rf "$bake_project"' EXIT
# Isolate editor bookkeeping and GUT's optional network update check. The actual
# built-in LightmapGI editor baker still runs, with the same project inputs.
cp -a .godot-version .gutconfig.json project.godot default_bus_layout.tres \
  addons assets data scenes scripts shaders tests tools "$bake_project/"
python3 - "$bake_project/project.godot" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text()
s=s.replace('"res://addons/gut/plugin.cfg", ', '').replace(', "res://addons/gut/plugin.cfg"','')
p.write_text(s)
PY
if [[ -d .godot/shader_cache ]]; then
  mkdir -p "$bake_project/.godot"
  cp -a .godot/shader_cache "$bake_project/.godot/"
fi
godot --headless --editor --path "$bake_project" --import
godot --editor --path "$bake_project" --audio-driver Dummy -- --bake-pantry
godot --headless --path "$bake_project" --script tools/verify_pantry_bake.gd
# Copy only the verified bake and its matching room kit. Unrelated resources in
# the caller's project are never reserialized by the editor save operation.
cp -a "$bake_project"/assets/placeholder/pantry/pantry* "$source_project/assets/placeholder/pantry/"
cp -a "$bake_project/scenes/props/kit/pantry_kit.tscn" "$source_project/scenes/props/kit/pantry_kit.tscn"
