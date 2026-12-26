#!/usr/bin/env bash
# Linux host. Stage unsigned builds and keep only validated archives.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
root="$PWD"
godot_bin="${GODOT_BIN:-godot}"
godot_bin="$(realpath "$(command -v "$godot_bin")")"
test "$("$godot_bin" --version)" = "$(cat .godot-version)"
case "${1:-all}" in
  linux) targets=(Linux) ;;
  windows) targets=(Windows) ;;
  all) targets=(Linux Windows) ;;
  *) echo "Usage: tools/build_desktop.sh [linux|windows|all]" >&2; exit 2 ;;
esac
templates="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates"
if [[ -d "$root/.tools/desktop/godot/export_templates" ]]; then
  templates="$root/.tools/desktop/godot/export_templates"
fi
dest="$root/.artifacts/build"
mkdir -p "$dest"
stage="$(mktemp -d "$dest/tmp.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
# The import activates GUT. Seed its pinned compatibility table in a
# disposable editor profile so offline builds can pass the diagnostic checks.
export XDG_DATA_HOME="$stage/editor" XDG_CONFIG_HOME="$stage/editor-config" XDG_CACHE_HOME="$stage/editor-cache"
mkdir -p "$stage/empty" "$XDG_DATA_HOME/godot" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
ln -s "$(realpath "$templates")" "$XDG_DATA_HOME/godot/export_templates"
python3 - "$XDG_DATA_HOME/DeepShelter/gut_temp_directory/versions.json" <<'PYTHON'
import json
from pathlib import Path
import sys
import time

versions = json.loads(Path("addons/gut/versions.json").read_text())
versions["fetch_timestamp"] = time.time()
destination = Path(sys.argv[1])
destination.parent.mkdir(parents=True, exist_ok=True)
destination.write_text(json.dumps(versions))
PYTHON
run_clean() {
  local log="$dest/$1.log"
  shift
  "$@" > "$log" 2>&1 || { tail -40 "$log"; return 1; }
  if grep -E '(^|[[:space:]])(SCRIPT ERROR|ERROR|WARNING):' "$log"; then
    return 1
  fi
}
run_clean import "$godot_bin" --headless --editor --path . --import
for target in "${targets[@]}"; do
  ext=x86_64
  if [[ "$target" = Windows ]]; then ext=exe; fi
  out="$stage/$target"
  mkdir "$out"
  run_clean "$target" "$godot_bin" --headless --path . --export-release "$target" "$out/DeepShelter.$ext"
  test -s "$out/DeepShelter.$ext"
  test -s "$out/DeepShelter.pck"
  run_clean "$target-pack" "$godot_bin" --headless --path "$stage/empty" --script "$root/tools/audit_desktop_pack.gd" -- "$out/DeepShelter.pck"
  grep '^PACK_OK' "$dest/$target-pack.log"
  cp assets/ui/fonts/OFL.txt "$out/JetBrainsMono-OFL.txt"
  if [[ "$target" = Linux ]]; then
    run_clean Linux-start env XDG_DATA_HOME="$stage/profile" XDG_CONFIG_HOME="$stage/config" XDG_CACHE_HOME="$stage/cache" \
      timeout 90 "$out/DeepShelter.x86_64" --headless -- --smoke-test
    grep '^FOUNDATION_READY' "$dest/Linux-start.log"
    run_clean Linux-bunker env XDG_DATA_HOME="$stage/profile" XDG_CONFIG_HOME="$stage/config" XDG_CACHE_HOME="$stage/cache" \
      timeout 120 "$out/DeepShelter.x86_64" --headless -- --verify-bunker
    grep -x 'RECOVERY_OK format=DSZ2 backup=preserved held=1 conserved=7752' "$dest/Linux-bunker.log"
    grep -x 'BUNKER_READY items=7752 shelves=80 slot=none held=1' "$dest/Linux-bunker.log"
  else
    # Use CRLF for cmd.exe and a UTF-8 signature for older Windows text viewers.
    sed 's/$/\r/' tools/windows/DeepShelter-OpenGL.cmd > "$out/DeepShelter-OpenGL.cmd"
    { printf '\xef\xbb\xbf'; sed 's/$/\r/' tools/windows/START-HERE.txt; } > "$out/START-HERE.txt"
  fi
  archive="DeepShelter-$target-x86_64.zip"
  (cd "$out" && zip -1 -q -r "$stage/$archive" .)
  unzip -tq "$stage/$archive"
  mv "$stage/$archive" "$dest/$archive"
  (cd "$dest" && sha256sum "$archive" | tee "$archive.sha256")
done
