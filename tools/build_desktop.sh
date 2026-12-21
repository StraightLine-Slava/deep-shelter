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
if [[ -d "$root/.tools/desktop/godot/export_templates" ]]; then
  export XDG_DATA_HOME="$root/.tools/desktop"
fi
dest="$root/.artifacts/build"
mkdir -p "$dest"
stage="$(mktemp -d "$dest/tmp.XXXXXXXX")"
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/empty"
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
    grep -x 'BUNKER_READY items=7752 shelves=80 slot=none held=1' "$dest/Linux-bunker.log"
  fi
  archive="DeepShelter-$target-x86_64.zip"
  (cd "$out" && zip -1 -q -r "$stage/$archive" .)
  unzip -tq "$stage/$archive"
  mv "$stage/$archive" "$dest/$archive"
  (cd "$dest" && sha256sum "$archive" | tee "$archive.sha256")
done
