#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
godot_bin="${GODOT_BIN:-godot}"
test "$("$godot_bin" --version)" = "$(cat .godot-version)"
mkdir -p .artifacts/m6
scratch="$(mktemp -d "$PWD/.artifacts/m6/session.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
export XDG_DATA_HOME="$scratch/data" XDG_CONFIG_HOME="$scratch/config" XDG_CACHE_HOME="$scratch/cache"
for mode in create resume recover temp; do
  log=".artifacts/m6/$mode.log"
  timeout 180 "$godot_bin" --headless --path . --fixed-fps 60 res://tools/verify_saves.tscn -- "$mode" 2>&1 | tee "$log"
  grep -q "^SAVE_CHECK_OK $mode" "$log"
  if grep -Eq '(SCRIPT ERROR|ERROR|WARNING):' "$log"; then exit 1; fi
done
