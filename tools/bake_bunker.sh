#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
source_project="$PWD"
bake_project="$(mktemp -d)"
trap 'rm -rf "$bake_project"' EXIT
cp -a .godot-version .gutconfig.json project.godot default_bus_layout.tres addons assets data scenes scripts shaders tests tools "$bake_project/"
python3 - "$bake_project/project.godot" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1]);s=p.read_text().replace('"res://addons/gut/plugin.cfg", ', '').replace(', "res://addons/gut/plugin.cfg"','');p.write_text(s)
PY
if [[ -d .godot/shader_cache ]]; then
  mkdir -p "$bake_project/.godot"
  cp -a .godot/shader_cache "$bake_project/.godot/"
fi
godot --headless --editor --path "$bake_project" --import
godot --editor --path "$bake_project" --audio-driver Dummy -- --bake-bunker
godot --headless --path "$bake_project" --script tools/verify_pantry_bake.gd -- --bunker
cp -a "$bake_project"/assets/placeholder/bunker/bunker* "$source_project/assets/placeholder/bunker/"
cp -a "$bake_project/scenes/props/kit/bunker_kit.tscn" "$source_project/scenes/props/kit/bunker_kit.tscn"
