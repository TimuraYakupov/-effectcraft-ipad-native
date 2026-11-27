#!/usr/bin/env bash
# Reconstruct Build 34, then merge the genuine upstream 0.25.1 source.
set -euo pipefail
export GIT_TERMINAL_PROMPT=0
UPSTREAM_023=921bc496cc839447f899a83652a38975007afc55
UPSTREAM_025=f5ce0dc56803a47ea9e483f400ab1c24426caa50
bash scripts/prepare_v023.sh
git -C effectcraft add -A
git -C effectcraft -c user.name="EffectCraft Native iPad CI" -c user.email="effectcraft-ipad@users.noreply.github.com" commit -m "Preserve complete Build 34 iPad overlay and render export"
git -C effectcraft fetch --depth 5000 origin "${UPSTREAM_025}"
git -C effectcraft merge-base --is-ancestor "${UPSTREAM_023}" "${UPSTREAM_025}"
if ! git -C effectcraft -c user.name="EffectCraft Native iPad CI" -c user.email="effectcraft-ipad@users.noreply.github.com" merge --no-ff -X ours -m "Merge upstream v0.25.1 into native iPad" "${UPSTREAM_025}"; then
  git -C effectcraft status --short >&2
  git -C effectcraft diff --name-only --diff-filter=U >&2
  exit 1
fi
# The new upstream memory accountant and preview lanes must remain coherent.
# Restore complete upstream frame and disk modules, reapplying only iPad bounds
# and compatibility methods, not the old desktop implementation.
python3 scripts/reconcile_v025_disk_cache.py effectcraft "${UPSTREAM_025}"
python3 scripts/reconcile_v025_frames.py effectcraft "${UPSTREAM_025}"
python3 - <<'PY'
from pathlib import Path
import tomllib
root = Path("effectcraft")
manifest = tomllib.loads((root / "Cargo.toml").read_text())
assert manifest["workspace"]["package"]["version"] == "0.25.1"
for rel, tokens in {
    "apps/effectcraft-ios/src/keyboard.rs": ["primary_y_scale", "indirect_drag_active", "scroll_events_received", "calibration_active"],
    "apps/effectcraft-ios/src/files.rs": ["to_file_json_with_view("],
    "apps/effectcraft-ios/src/bridge.rs": ["to_file_json_with_view("],
    "apps/effectcraft-ios/src/render_files.rs": ["pick_render_output"],
    "crates/ui-egui/src/hooks.rs": ["pick_render_output"],
    "crates/ui-egui/src/panels/render_queue.rs": ["pick_render_output"],
    "apps/effectcraft-ios/src/diagnostics.rs": ["self.renders.prepare"],
    "crates/ui-egui/src/frames.rs": ["Accountant::global()", "IPAD_PREVIEW_MAX", "cache_usage"],
}.items():
    text = (root / rel).read_text()
    for token in tokens:
        assert token in text, f"Native/upstream integration missing: {rel}: {token}"
print("Verified v0.25.1 workspace, memory accountant and Build 34 platform integration")
PY
git -C effectcraft status --short
