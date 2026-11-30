# Live Shortcut Help Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Open a compact shortcut reference with `?` that reflects mpv's active key bindings.

**Architecture:** A standalone `scripts/shortcut-help.lua` reads `input-bindings` on open, selects the winning binding for each key, and looks up the curated action label for each winner. A persistent ASS overlay displays those rows until dismissed. The only existing script configuration change is moving the SmartSkip silence-skip shortcut.

**Tech Stack:** mpv Lua scripting, ASS OSD, standalone Lua assertions.

**Spec:** `docs/superpowers/specs/2026-11-30-live-shortcut-help-design.md`

## Global Constraints

- No new dependencies or rewrites of bundled scripts. Both installers already pick up files in `scripts/`.
- `?` is a weak default binding; `Esc` is temporary. No pause, auto-close timer, or suppression of other shortcuts.
- Config edits appear once mpv loads them; this script does not reload files or attempt to interpret complex command chains.
- Keep primary help copy and remapping instructions in `docs/keybinds.md`; list the new script in `README.md` and `docs/scripts.md`.

## Review Focus

- An unrecognized strong command, `ignore`, or an empty command must still shadow a matching weak command.
- Exact ties keep the first entry in the property array, matching the stats viewer's strict `>` priority comparison. Disabled sections never win.
- Case-only keys collapse after resolution and only within one action; `f` and `F` can still display different actions.
- A missing or empty `input-bindings` property must show an empty-state message and still close.
- Normalize prefixes on script bindings as well as built-in playback commands. Default media and mouse keys must not crowd out ordinary keyboard aliases on playback rows.
- On reopen, re-read bindings and install exactly one temporary Escape handler; neither dismissal path leaves it active.

---

### Task 1: Ship the live shortcut cheat sheet

**Files:**
- Create `scripts/shortcut-help.lua`: binding resolution, action matching, rendering and key handlers.
- Create `tests/shortcut-help.lua`: exercise the script with a small stubbed `mp` table.
- Modify `script-opts/SmartSkip.conf`, `docs/keybinds.md`, `docs/scripts.md`, and `README.md`.

**Interfaces:** mpv's `input-bindings` array (`key`, `cmd`, `priority`, `is_weak`) is the source of truth. `collect_rows(bindings)` is local and returns ordered `{group, label, keys}` rows with string `group` and `label` and an array of key strings. The test invokes the registered handlers and inspects the overlay; no test-only exports. `script-binding shortcut_help/toggle` is the user-facing remap target.

- [ ] **Write the failing test** in `tests/shortcut-help.lua`. Stub `mp.get_property_native`, `mp.create_osd_overlay`, `mp.command_native` (ASS escaping), `mp.add_key_binding`, `mp.add_forced_key_binding`, and `mp.remove_key_binding`. Load `scripts/shortcut-help.lua` with `dofile`, capture handlers, and drive these assertions against the rendered overlay data. The test's `key_list(label)` helper reads the displayed keys for a label; `bound(key)` checks the stub's active registrations.

```lua
-- SPACE weak pause, strong ignore; p weak pause, strong empty;
-- Q weak pause, strong unrelated; P strong prefixed pause;
-- X pause has priority = -1. PAUSE, PLAY, PLAYPAUSE, MUTE, and
-- MBTN_LEFT_DBL are valid hardware bindings but omitted from playback rows.
open_help()
assert(key_list('Play / pause') == 'P')
-- Equal strong priorities: first f -> fullscreen, second f -> pause.
-- F -> video menu. A higher-priority weak f -> mute must also lose.
-- A lower-priority strong F -> fullscreen must not erase the video menu key.
assert(key_list('Fullscreen') == 'f')
assert(key_list('Video quality') == 'F')
assert(key_list('Mute') == nil)
-- 'nonscalable script-binding SimpleHistory/open-list2' -> H;
-- Clipboard copy + copy2 + copy3 -> Ctrl+c/Ctrl+C/Meta+c.
-- Undo undo + undoCaps -> Ctrl+z/Ctrl+Z.
assert(key_list('History') == 'H')
assert(key_list('Copy with timestamp') == 'Ctrl+c / Meta+c')
assert(key_list('Undo seek') == 'Ctrl+z')
assert(bound('ESC'))
press_escape()
assert(not bound('ESC') and not overlay_visible())
-- Replace bindings with an Alt+/ -> silence-skip row and reopen.
open_help()
assert(key_list('Skip to silence') == 'Alt+/')
assert(key_list('Play / pause') == nil)
press_toggle()
assert(not bound('ESC') and not overlay_visible())
-- Run this check with both a nil property and an empty binding array.
open_help()
assert(overlay_text():find('No supported shortcuts are currently bound.', 1, true))
press_escape()
```

- [ ] **Run the test to confirm it fails:** `lua tests/shortcut-help.lua` should fail loading the not-yet-created `scripts/shortcut-help.lua`.
- [ ] **Implement `collect_rows(bindings)` and the overlay** in `scripts/shortcut-help.lua`. Scan the property array in order (`ipairs`); keep any first active entry for a key, replace it only for higher strength or same strength and strictly greater priority. Skip `ignore`, empty, and other unrelated commands only after choosing winners. Normalize whitespace and strip recognized mpv prefixes (`nonscalable`, `no-osd`, `osd-msg`, `repeatable`, etc.) before matching any command, including `script-binding`. Omit the `PAUSE`, `PLAY`, `PLAYPAUSE`, and `MUTE` media keys and `MBTN_*` mouse keys from playback rows; keep ordinary keyboard aliases. Match the pause/fullscreen/mute cycle commands and five-second relative seeks (including `exact`); for scripts, match the full `script-binding` target, accepting the numbered aliases for SmartSkip, SimpleHistory, and SmartCopyPaste_II and the `Caps` aliases for UndoRedo. Include SmartSkip next/previous/silence, History and Clipboard overlays, copy/paste with timestamp, Undo/Redo seek, and video/audio quality. Sort aliases for predictable order and collapse ASCII case-only duplicates under the same label, preferring lowercase only when it is bound. Escape binding text with `mp.command_native({"escape-ass", text})`, use a persistent `ass-events` overlay, show only nonempty groups, and use the empty-state text above when there are no rows. Register weak `?` as `toggle` and temporary forced `ESC` as `close` while the overlay is visible. Remove the overlay and `close` binding on both dismissal paths.
- [ ] **Remap and document:** Set `silence_skip_keybind=["alt+/"]` in `script-opts/SmartSkip.conf`. In `docs/keybinds.md`, add Help above SmartSkip, update the silence-skip row, and show a full remap example (`g script-binding shortcut_help/toggle` plus `? ignore` to disable the weak default key). In `README.md`, add the feature to What's Included, Quick Start and the repository tree. In `docs/scripts.md`, add the local script to the overview and note that the overlay reads keys from the running player.
- [ ] **Run checks:** `lua tests/shortcut-help.lua` exits 0; `git -c core.whitespace=cr-at-eol diff --check` reports no issues (SmartSkip.conf uses CRLF). Run `./install.sh --target "$(mktemp -d)"`; confirm the target contains `scripts/shortcut-help.lua`. Launch mpv with that config and a local video in a normal window and fullscreen; verify the overlay is legible, closes on `?` and `Esc`, and playback/other shortcuts still work. Add `P no-osd cycle pause`, `SPACE ignore`, `p ignore` (to avoid case-only collapse), `g script-binding shortcut_help/toggle`, and `? ignore` to the temporary `input.conf`, restart, and verify `g` opens help, `?` no longer opens it, and Play / pause includes `P` but not `SPACE`.
- [ ] **Commit:** `git add scripts/shortcut-help.lua tests/shortcut-help.lua script-opts/SmartSkip.conf docs/keybinds.md docs/scripts.md README.md && git commit -m "feat: add live shortcut help overlay"`.
