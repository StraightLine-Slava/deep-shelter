#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
GODOT_BIN="${GODOT_BIN:-godot}"
expected_version="$(cat .godot-version)"
actual_version="$("$GODOT_BIN" --version)"
if [[ "$actual_version" != "$expected_version" ]]; then
  echo "Engine mismatch: expected $expected_version, got $actual_version" >&2
  exit 1
fi
artifact_dir="${CHECK_ARTIFACT_DIR:-$PWD/.artifacts/check}"
mkdir -p "$artifact_dir"
artifact_dir="$(cd "$artifact_dir" && pwd)"
test_home="$(mktemp -d)"
trap 'rm -rf "$test_home"' EXIT
export XDG_DATA_HOME="$test_home/data"
export XDG_CONFIG_HOME="$test_home/config"
export XDG_CACHE_HOME="$test_home/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
# Seed GUT's isolated update cache from its pinned vendored compatibility table.
# Editor import must not depend on GitHub availability or a changing release list.
# This does not modify the addon or suppress engine diagnostics.
python3 - "$XDG_DATA_HOME/DeepShelter/gut_temp_directory/versions.json" <<'PY'
import json
import pathlib
import sys
import time
versions = json.loads(pathlib.Path('addons/gut/versions.json').read_text())
versions['fetch_timestamp'] = time.time()
destination = pathlib.Path(sys.argv[1])
destination.parent.mkdir(parents=True, exist_ok=True)
destination.write_text(json.dumps(versions))
PY
run_checked() {
  local label="$1"
  shift
  local limit=180
  # The first editor import also compresses the eight-layer bunker lightmap.
  if [[ "$label" == import ]]; then
    limit=360
  fi
  timeout "$limit" "$@" 2>&1 | tee "$artifact_dir/$label.log"
  if grep -E '(^|[[:space:]])(SCRIPT ERROR|ERROR|WARNING):|\[DEPRECATED\]' "$artifact_dir/$label.log"; then
    echo "$label produced engine diagnostics" >&2
    return 1
  fi
}
run_checked import "$GODOT_BIN" --headless --path "$PWD" --editor --import
run_checked scripts "$GODOT_BIN" --headless --path "$PWD" --script tools/validate_scripts.gd
rm -f "$artifact_dir/junit.xml"
run_checked tests "$GODOT_BIN" --headless --path "$PWD" --script addons/gut/gut_cmdln.gd \
  -gdir=res://tests -ginclude_subdirs -gexit -glog=1 \
  "-gjunit_xml_file=$artifact_dir/junit.xml" -gdisable_colors
python3 - "$artifact_dir/junit.xml" <<'PY'
import sys
import xml.etree.ElementTree as ET
root = ET.parse(sys.argv[1]).getroot()
cases = list(root.iter('testcase'))
assert cases, 'GUT must execute at least one test'
assert not list(root.iter('failure')), 'Test failures found'
assert not list(root.iter('error')), 'Test errors found'
assert not list(root.iter('skipped')), 'Pending tests are not acceptance evidence'
print(f'Validated JUnit report: {len(cases)} executed test cases')
PY
run_checked smoke "$GODOT_BIN" --headless --path "$PWD" -- --smoke-test
grep -qx FOUNDATION_READY "$artifact_dir/smoke.log"
run_checked room "$GODOT_BIN" --headless --path "$PWD" res://scenes/rooms/training_room.tscn -- --room-smoke
grep -q '^ROOM_READY items=' "$artifact_dir/room.log"
run_checked stress "$GODOT_BIN" --headless --path "$PWD" res://scenes/rooms/stress_room.tscn -- --room-smoke
grep -qx 'ROOM_READY items=10000 sections=3' "$artifact_dir/stress.log"
run_checked pantry "$GODOT_BIN" --headless --path "$PWD" res://scenes/rooms/pantry_room.tscn -- --room-smoke
grep -qx 'ROOM_READY items=30 sections=3' "$artifact_dir/pantry.log"
run_checked progression "$GODOT_BIN" --headless --path "$PWD" res://scenes/rooms/progression_room.tscn -- --room-smoke
grep -qx 'ROOM_READY items=60 sections=6' "$artifact_dir/progression.log"
run_checked lightmap "$GODOT_BIN" --headless --path "$PWD" --script tools/verify_pantry_bake.gd
run_checked bunker_lightmap "$GODOT_BIN" --headless --path "$PWD" --script tools/verify_pantry_bake.gd -- --bunker
run_checked bunker "$GODOT_BIN" --headless --path "$PWD" res://scenes/rooms/bunker.tscn -- --room-smoke
grep -qx 'ROOM_READY items=7752 sections=80' "$artifact_dir/bunker.log"
run_checked bunker_content "$GODOT_BIN" --headless --path "$PWD" --script tools/validate_bunker.gd -- --playthrough
grep -q '^BUNKER_CONTENT_OK ' "$artifact_dir/bunker_content.log"
run_checked bunker_navigation "$GODOT_BIN" --headless --path "$PWD" --fixed-fps 60 res://tools/verify_bunker_navigation.tscn
grep -qx 'BUNKER_NAVIGATION_OK checkpoints=44' "$artifact_dir/bunker_navigation.log"
run_checked bunker_access "$GODOT_BIN" --headless --path "$PWD" --fixed-fps 60 res://tools/verify_bunker_access.tscn
grep -qx 'BUNKER_ACCESS_OK items=7752 shelves=80 devices=3' "$artifact_dir/bunker_access.log"
echo "All checks passed. Reports: $artifact_dir"
