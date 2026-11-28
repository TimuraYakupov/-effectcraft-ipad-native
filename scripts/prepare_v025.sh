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
# Adapt the native host to 0.25.1's shared memory accountant and Result-based picker.
python3 - <<'PY'
from pathlib import Path
import re
root = Path("effectcraft")
ios = root / "apps/effectcraft-ios/src"
def edit(path, fn):
    old = path.read_text()
    new = fn(old)
    assert new != old, f"Missing adaptation site: {path}"
    path.write_text(new)
def once(s, old, new):
    assert s.count(old) == 1, f"Expected exactly one occurrence of {old!r}, found {s.count(old)}"
    return s.replace(old, new, 1)
def settings(s):
    s = once(s, 'pub fn configure(session: &mut Session, documents: &Path) -> bool {', '''// Separate native cap; all caches still participate in the upstream shared accountant.
const CACHE_KEY: &str = "ipadCacheLimitMb";
pub fn cache_limit_mb(session: &Session) -> u32 {
    session.prefs.memory.extra.get(CACHE_KEY).and_then(|v| v.as_u64())
        .unwrap_or(2048).clamp(256, 2048) as u32
}
pub fn set_cache_limit_mb(session: &mut Session, mib: u32) {
    session.prefs.memory.extra.insert(CACHE_KEY.into(), serde_json::json!(mib.clamp(256, 2048)));
}

pub fn configure(session: &mut Session, documents: &Path) -> bool {''')
    s = once(s, '    session.load_settings();', '''    // Read the old value before upstream migration removes the obsolete key.
    let legacy_limit = session.config.as_ref()
        .and_then(|c| c.read(effectcraft_engine::prefs::PREFS_FILE))
        .and_then(|text| serde_json::from_str::<serde_json::Value>(&text).ok())
        .and_then(|v| v.pointer("/memory/previewCacheMb").and_then(|n| n.as_u64()))
        .map(|n| n.clamp(256, 2048) as u32);
    session.load_settings();''')
    for line in ['        session.prefs.memory.layer_cache_mb = 64;\n','        session.prefs.memory.media_cache_mb = 64;\n','        session.prefs.memory.preview_cache_mb = 2048;\n']:
        s = once(s, line, '')
    s = once(s, '    if !migrated { session.prefs.memory.preview_cache_mb = 2048; }', '''    let limit = if !migrated { 2048 } else if session.prefs.memory.extra.contains_key(CACHE_KEY) {
        cache_limit_mb(session)
    } else { legacy_limit.unwrap_or(2048) };
    set_cache_limit_mb(session, limit);
    #[cfg(target_os = "ios")]
    if first_launch {
        session.prefs.memory.gpu_frames_in_flight = "1".into();
    }''')
    s = re.sub(r'(\w+)\.prefs\.memory\.preview_cache_mb = (\d+);', r'set_cache_limit_mb(&mut \1, \2);', s)
    s = re.sub(r'(\w+)\.prefs\.memory\.preview_cache_mb', r'cache_limit_mb(&\1)', s)
    assert 'preview_cache_mb' not in s
    # Ensure migration of old persisted preferences is tested, not only new values.
    s = once(s, '        assert_eq!(cache_limit_mb(&next), 512);', '''        assert_eq!(cache_limit_mb(&next), 512);
        assert!(next.prefs.memory_budget(None, false).bytes <= 512 << 20);''')
    s = once(s, '    #[test]\n    fn relaunch_keeps_cache_and_autosave_choices()', '''    #[test]
    fn imports_legacy_preview_limit_without_resetting_it() {
        let root = std::env::temp_dir().join(format!("ec-cache-legacy-{}", std::process::id()));
        let _ = std::fs::remove_dir_all(&root);
        let dir = root.join("Settings");
        std::fs::create_dir_all(&dir).unwrap();
        std::fs::write(dir.join(effectcraft_engine::prefs::PREFS_FILE),
            r#"{"version":4,"memory":{"previewCacheMb":1024}}"#).unwrap();
        std::fs::write(dir.join("ipad-preview-cache-v13"), "2048").unwrap();
        let mut session = Session::default();
        configure(&mut session, &root);
        assert_eq!(cache_limit_mb(&session), 1024);
        assert!(session.prefs.memory_budget(None, false).bytes <= 1024 << 20);
        let _ = std::fs::remove_dir_all(root);
    }
    #[test]
    fn relaunch_keeps_cache_and_autosave_choices()''')
    return s
edit(ios / "settings.rs", settings)
def memory(s):
    return once(s, '        let bytes = bytes.max(MIN_MEMORY_BUDGET);', '''        let bytes = bytes.max(MIN_MEMORY_BUDGET);
        // The native host stores its cap in the preserved settings extension.
        // On iOS also enforce a safe default before loading the host preferences.
        // Never increase the upstream low-memory budget.
        let native_limit = self.memory.extra.get("ipadCacheLimitMb").and_then(|v| v.as_u64());
        let bytes = if cfg!(target_os = "ios") || native_limit.is_some() {
            let cap = native_limit.unwrap_or(2048).clamp(256, 2048) << 20;
            bytes.min(cap)
        } else { bytes };''')
edit(root / "crates/engine/src/settings/prefs/queries.rs", memory)
def diagnostics(s):
    s = once(s, 'self.app.session.prefs.memory.preview_cache_mb = mib;', 'crate::settings::set_cache_limit_mb(&mut self.app.session, mib);')
    s = once(s, 'self.app.frames.set_budget((mib as usize) << 20);', 'self.app.frames.set_budget(self.app.session.memory_budget().bytes);')
    s = once(s, 'let current = self.app.frames.budget() >> 20;', 'let current = crate::settings::cache_limit_mb(&self.app.session) as usize;')
    s = once(s, 'One render worker · layer/media caches: 64 MiB each', 'Shared adaptive RAM cache · one preview worker')
    s = s.replace('ui.label("Preview cache:");', 'ui.label("Shared cache cap:");')
    return s
edit(ios / "diagnostics.rs", diagnostics)
def main(s):
    s = once(s, 'session.prefs.memory.preview_cache_mb', 'crate::settings::cache_limit_mb(&session)')
    s = re.sub(r'EffectCraft · build \d+\. RAM:', 'EffectCraft · build 35. RAM cap:', s)
    return s
edit(ios / "main.rs", main)
def files(s):
    s = once(s, '            if let Err(e) = send.try_send(Request { kind, done }) {', '''            // Script dialogs require a different lifetime/path contract (the
            // script itself writes the file). Do not send an ephemeral export path.
            if matches!(&kind, FileDialog::Script { .. } | FileDialog::ScriptFolder { .. } | FileDialog::ScriptSave { .. }) {
                done(Err("Script file dialogs are not supported by the native iPad host yet".into()));
                return;
            }
            if let Err(e) = send.try_send(Request { kind, done }) {''')
    s = once(s, '(request.done)(vec![]);', '(request.done)(Err("File dialog queue unavailable".into()));')
    s = once(s, '(request.done)(paths);', '(request.done)(Ok(paths));')
    s = once(s, '(request.done)(vec![path.to_string_lossy().into_owned()]);', '(request.done)(Ok(vec![path.to_string_lossy().into_owned()]));')
    s = once(s, '                    FileDialog::Save { .. } => true,', '''                    FileDialog::Save { .. } => true,
                    FileDialog::Script { .. } | FileDialog::ScriptFolder { .. } | FileDialog::ScriptSave { .. } => false,''')
    s = once(s, '            FileDialog::Folder => self.native.folder()?,', '''            FileDialog::Folder => self.native.folder()?,
            FileDialog::Script { .. } | FileDialog::ScriptFolder { .. } | FileDialog::ScriptSave { .. } =>
                return Err("Script file dialogs are not supported by the native iPad host yet".into()),''')
    assert s.count('received.recv().unwrap().is_empty()') == 2
    s = s.replace('received.recv().unwrap().is_empty()', 'received.recv().unwrap().unwrap().is_empty()')
    return s
edit(ios / "files.rs", files)
print("Adapted shared iPad RAM cap, legacy settings and Result-based Files callbacks", flush=True)
PY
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
