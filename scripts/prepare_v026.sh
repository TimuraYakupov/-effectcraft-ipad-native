#!/usr/bin/env bash
# Build the genuine v0.26.0 on the passing v0.25.1 Build 35 overlay.
set -euo pipefail
export GIT_TERMINAL_PROMPT=0
UPSTREAM_025=f5ce0dc56803a47ea9e483f400ab1c24426caa50
UPSTREAM_026=c9339144c4ed1c5fc58292273b1c2c81c6116b58
bash scripts/prepare_v025.sh
git -C effectcraft add -A
git -C effectcraft -c user.name="EffectCraft Native iPad CI" -c user.email="effectcraft-ipad@users.noreply.github.com" commit -m "Preserve passing Build 35 native platform overlay"
git -C effectcraft fetch --depth 5000 origin "${UPSTREAM_026}"
git -C effectcraft merge-base --is-ancestor "${UPSTREAM_025}" "${UPSTREAM_026}"
if ! git -C effectcraft -c user.name="EffectCraft Native iPad CI" -c user.email="effectcraft-ipad@users.noreply.github.com" merge --no-ff -X ours -m "Merge official v0.26.0 into native iPad" "${UPSTREAM_026}"; then
  git -C effectcraft status --short >&2
  git -C effectcraft diff --name-only --diff-filter=U >&2
  exit 1
fi
# Do not retain stale 0.25 scheduler or disk cache changes where upstream
# changed GPU retirement, preview and profile management.
python3 scripts/reconcile_v026_disk_cache.py effectcraft "${UPSTREAM_026}"
python3 scripts/reconcile_v026_frames.py effectcraft "${UPSTREAM_026}"
python3 - <<'PY'
from pathlib import Path
import re, subprocess, tomllib
root = Path("effectcraft")
manifest = tomllib.loads((root / "Cargo.toml").read_text())
assert manifest["workspace"]["package"]["version"] == "0.26.0", "Not the official 0.26.0 workspace"
upstream = tomllib.loads(subprocess.check_output(["git", "-C", str(root), "show", "c9339144c4ed1c5fc58292273b1c2c81c6116b58:Cargo.toml"], text=True))
# Keep the release's dependency revisions rather than the old merge's.
for name, spec in upstream["workspace"]["dependencies"].items():
    if isinstance(spec, dict) and "rev" in spec:
        actual = manifest["workspace"]["dependencies"].get(name, {})
        assert actual.get("rev") == spec["rev"], f"Stale workspace dependency {name}: {actual}"
for rel, tokens in {
    "apps/effectcraft-ios/src/keyboard.rs": ["primary_y_scale", "indirect_drag_active", "scroll_events_received", "calibration_active"],
    "apps/effectcraft-ios/src/files.rs": ["to_file_json_with_view(", "(request.done)(Ok(paths))", "FileDialog::ScriptSave"],
    "apps/effectcraft-ios/src/bridge.rs": ["to_file_json_with_view("],
    "apps/effectcraft-ios/src/settings.rs": ["ipadCacheLimitMb", "legacy_limit", "cache_limit_mb"],
    "crates/engine/src/settings/prefs/queries.rs": ["ipadCacheLimitMb", "HEADLESS_MEDIA_CACHE"],
    "apps/effectcraft-ios/src/render_files.rs": ["pick_render_output"],
    "crates/ui-egui/src/hooks.rs": ["pick_render_output"],
    "crates/ui-egui/src/panels/render_queue.rs": ["pick_render_output"],
    "apps/effectcraft-ios/src/diagnostics.rs": ["self.renders.prepare", "cache_limit_mb"],
    "crates/ui-egui/src/frames.rs": ["Accountant::global()", "IPAD_PREVIEW_MAX", "cache_usage", "gpu_retired"],
    "crates/render/src/disk_cache.rs": ["FRAME_QUEUE_BYTES: usize = 32 << 20", "set_profile_root"],
}.items():
    text = (root / rel).read_text()
    for token in tokens:
        assert token in text, f"Native/upstream integration missing: {rel}: {token}"
for rel in ["apps/effectcraft-ios/src/main.rs", "apps/effectcraft-ios/src/diagnostics.rs"]:
    path = root / rel
    source = path.read_text()
    source = re.sub(r"build[ =]\d+", lambda m: "build" + m.group(0)[5] + "36", source)
    path.write_text(source)
print("Verified official v0.26.0 workspace and native Build 35 integration")
PY
git -C effectcraft status --short
