# EffectCraft for iPad — 0.25.1 Build 35 (candidate)

Build 35 targets the genuine upstream v0.25.1 commit `f5ce0dc56803a47ea9e483f400ab1c24426caa50` from the complete native Build 34 (0.23.0). The bundle identifier is unchanged. The native files/export bridge, cursor calibration, trackpad scroll and drag, fonts, audio, recovery and 2 GiB preview limit are retained in the source integration; all must pass the existing CI gates. The upstream memory accountant is kept; iPad frame and disk write queue limits are reapplied. Do not install a candidate until CI publishes the unsigned ARM64 IPA. Real iPad export and input still require device verification.

[Build 34 fallback](https://github.com/TimuraYakupov/-effectcraft-ipad-native/releases/tag/ipad-v023-build-34).

## Historical notes

# EffectCraft for iPad — build 20

A native ARM64 iPad editor built from upstream EffectCraft 0.17.0 (`362474a843ddb67555d4c2d19ad6a590388aad0e`), with\nthe previously validated build 19 iPad overlay three-way merged. Rust/egui runs over Metal without a
WebView. Builds run on GitHub Actions macOS runners; a local Mac is not required.

## Build and install

Open Actions → Native iPad preview → the latest successful run. Download the
EffectCraft-Native-Preview artifact and extract `EffectCraft-0.17.0-iPad-Build-20.ipa`.
This is an unsigned device build for the existing LiveContainer installation
workflow. Keep the same app/container identity to retain projects and settings.
It is not an App Store or TestFlight distribution.

## Included

- Original licensed pink unicorn app icon.
- Touch, hardware keyboard shortcuts, pointer hover, right-click and timeline trim handles.
- Native Files opening, saving and importing, with coordinated provider access.
- File → Import AE ZIP, Export Project ZIP, Save ZIP to Files and Import Fonts.
- Persistent TTF/OTF/TTC/OTC fonts, matching Character controls and refreshed text caches.
- One render worker; RAM preview starts at 2 GiB, layer/media caches at 64 MiB each.
- RAM and disk preview caching, with green/blue timeline indicators and selectable budgets.
- Native CPAL audio output and iPad audio session handling for playback/interruption.
- Preferences in Documents/Settings; cache choices survive relaunch.
- Automatic recovery copies in Documents/Recovery, every minute by default and on focus loss.
  The next launch offers the latest auto-save after an unclean exit.
- Bookmarks restore external folder/save access on relaunch. If a provider revokes
  access, choose that location again in Files. The last 128 external locations are retained. Opening projects imports a persistent
  local copy; it does not use the unreliable LiveContainer open-in-place handoff.

## Render Queue

Render outputs default to Documents/Renders. Once rendering finishes, select the
completed queue item and press **Save to Files…** in the Render Queue footer.
Movies and audio are exported as files. Primary image sequences are streamed to ZIP,
limited to 4096 frames / 512 MiB. Original rendered files stay available after
cancelling the save picker. Additional output modules stay in their specified folders.

To exchange editable projects with After Effects, use the File-menu AE Bridge
commands rather than video export. Unsupported AE features still follow the
Bridge's validation rules; rendering a movie does not replace the project.

## Validation

CI builds the actual ARM64 iOS executable, validates its Mach-O platform, checks
IPA packaging and icon entries, exercises the production UIKit keyboard bridge in
an iPad Simulator, runs frontend tests, and checks MP4, movie audio and image-sequence
round trips. Physical iPad audio routes, provider permission restoration, suspension,
and playback still require device checks. See [VALIDATION.md](VALIDATION.md).

Third-party and original artwork notices are included in the IPA. No private
projects, media or Apple-proprietary artwork are bundled in this repository.



Build 15 fixes Project media drops into Composition and Timeline at release.
The native winit input path sends PointerGone after releasing a touch-backed
pointer. Drop targets now use interact_pos, which retains that release point,
rather than hover_pos, which is already empty. No UIKit touch handlers are
replaced. RAM preview remains 2 GiB and diagnostics stays in Help.

CI first reproduces both failed drops with the previous hover-only targets,
then runs the fixed frontend tests. Tests cover one editable, undoable layer
per drop, ordinary mouse input, native touch release, dropping outside and
cancellation. Physical iPad/LiveContainer validation remains necessary.

## Update to 0.13.0

Build 17 rebases the iPad frontend onto the upstream v0.13.0 release, not just
the package label. The native Files/AE ZIP bridge, custom fonts, keyboard and
mouse routing, touch-release media drop fix, 2 GiB RAM preview, disk cache,
audio, autosave/recovery, bookmarks and licensed app icon are retained.
The existing bundle ID and v13 one-time cache migration marker are preserved.

The upstream Copy Source Path media command and the native diagnostics/AE
commands all retain their menu dispatch. No UIKit touch interception is added.

The 0.13.0 variable-font named instances and metric-compatible font fallbacks
coexist with imported-font priority and Character cache refresh.

## Build 18 — selective upstream UIKit improvements

Build 18 adopts two low-risk display ideas from the contributor's native iOS
port ([upstream PR #1401](https://github.com/storytold/effectcraft/pull/1401)):

- **Small Screen** workspace on first launch, to provide a compact Project /
  Composition / Preview / Timeline layout. Existing user layouts are preserved.
- Native iOS **UI Scale 25–200%**, with 60% as the first-install preference.
  Existing installs retain their selected scale, and desktop versions continue
  to use their original 75–200% range.

The shared engine is still EffectCraft **0.13.0**. The LiveContainer bundle ID,
2 GiB RAM-preview budget, disk caching, keyboard/mouse and native media-drop fix,
Files + AE ZIP bridge, imports, autosave, native audio and existing icon remain
unchanged. We deliberately did **not** import the contributor port's 256 MiB
preview ceiling, its alternative keyboard implementation, or its different file
picker, as those would regress previously tested iPad behavior.

The CI gates must still pass before treating this as an installable build; the
physical iPad display layout and smaller-scale usability are separate device tests.

## Update to 0.14.0 — build 19

Build 19 uses the upstream v0.14.0 engine, preserving build 18's first-install
Small Screen layout, 25–200% iPad UI scale, and saved layouts and preferences.
All existing native iPad integrations, 2 GiB RAM preview, disk cache, AE Bridge,
fonts, files, input, audio, recovery and licensed app icon are retained.
The bundle ID and cache migration marker remain stable for updating in place.

## EffectCraft 0.17.0 — build 20

The source-preparation script merges the native iPad overlay (based on 0.14.0)
onto the actual upstream v0.17.0 commit. This is a source upgrade, not a bundle
version rename. Any upstream merge conflicts prefer the v0.17.0 implementation;
regression builds must verify that platform integrations still compile and work.

**Keyframe Velocity multi-selection fix:** The dialog no longer checks only the
first selected keyframe for the incoming/outgoing handle. If any selected key has
an eligible incoming or outgoing handle, that entire side can be edited and the
command changes both sides in one undoable operation. Endpoints without a segment
are not used as the source of the initial values. Unit tests reproduce the
first-key-is-an-endpoint failure and assert that both sides remain available.

The existing native file service, UIKit keyboard/mouse handling, touch release
drop fix, 2 GiB memory preview, disk cache, fonts, audio, and LiveContainer bundle
identity should be preserved, subject to CI and physical iPad validation.

## Build 21 (EffectCraft 0.17.0) — native File menu fix

The v0.17 menu merge accidentally dropped host-command enablement from `entry_enabled`: AE ZIP and Fonts entries were visible but always disabled. Build 21 explicitly routes `bridge.*` enablement through the installed native Bridge hook **before** the engine fallback. A native-host regression test asserts Import AE ZIP, Export Project ZIP and Import Fonts are enabled, Save ZIP is correctly conditional, and menu invocation reaches the Bridge action queue. The underlying iPad Files and ZIP handling remain unchanged.

## EffectCraft v0.18.0 — iPad build 22

Builds the authentic upstream v0.18.0 tag (`c3600f9b59b109da97871a43a6898683a0163cb1`) with our previously validated iPad overlay. The upstream UI module split moves custom native File/AE ZIP/Fonts and diagnostics hooks to `hooks.rs` and menu submodules. The adapter recreates the host-specific enablement, action dispatch and native menu items, and retains the incoming/outgoing multi-selection velocity correction. All native input, media drag/drop and project loading are regression tested. Builds require passing macOS ARM64 and Ubuntu integration tests.

## iPad Build 24 — macOS physical keyboard shortcuts

The native iPad app now uses the macOS modifier scheme for its *physical* keyboard: ⌘ Command, ⌥ Option, ⇧ Shift, and ⌃ Control remain distinct, including Ctrl+Cmd combinations. Menus show Mac key glyphs. The existing UIKit HID keyboard forwarding and Russian layout-independent shortcuts remain intact. iPadOS-reserved system shortcuts cannot be captured by the app. No on-screen keyboard is added. Includes Build 23 pointer hit-test correction.


### Native iPad 0.26.0 Build 36 candidate

Reconstructs the CI-passing 0.25.1 Build 35 port, merges pinned official v0.26.0 (`c9339144c4ed1c5fc58292273b1c2c81c6116b58`), restores the complete upstream frame scheduler and disk cache with iPad bounds, and validates native input, shared cache preferences and render destination hooks. All previous regression tests and unsigned IPA publication gates are retained. The candidate must pass CI and physical iPad testing; script file dialogs remain unsupported by the native host.
