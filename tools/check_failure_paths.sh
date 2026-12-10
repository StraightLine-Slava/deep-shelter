#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
source_root="$PWD"
isolated_project="$(mktemp -d)"
trap 'rm -rf "$isolated_project"' EXIT
reports="$source_root/.artifacts/failure-paths"
mkdir -p "$reports"
# Copy only project-owned inputs. Do not copy caches, uploads, personal files or Git state.
cp -a .godot-version .gutconfig.json project.godot default_bus_layout.tres \
  addons assets data scenes scripts shaders tests tools "$isolated_project/"
cd "$isolated_project"
CHECK_ARTIFACT_DIR="$reports/clean" ./tools/check.sh > "$reports/clean.log" 2>&1
cat > tests/unit/test_expected_failure.gd <<'GD'
extends GutTest
func test_expected_failure() -> void:
	assert_eq(1, 2, "intentional harness failure")
GD
if CHECK_ARTIFACT_DIR="$reports/assertion" ./tools/check.sh > "$reports/assertion.log" 2>&1; then
  echo 'Harness incorrectly accepted a failing test' >&2
  exit 1
fi
grep -q 'intentional harness failure' "$reports/assertion.log"
rm -f tests/unit/test_expected_failure.gd tests/unit/test_expected_failure.gd.uid
cat > scripts/untyped_canary.gd <<'GD'
extends RefCounted
var forbidden_untyped = 1
GD
if CHECK_ARTIFACT_DIR="$reports/untyped" ./tools/check.sh > "$reports/untyped.log" 2>&1; then
  echo 'Harness incorrectly accepted an untyped declaration' >&2
  exit 1
fi
grep -q 'untyped_canary.gd' "$reports/untyped.log"
grep -q 'Warning treated as error' "$reports/untyped.log"
echo 'Fresh-project checks passed; failing tests and untyped declarations were rejected.'
