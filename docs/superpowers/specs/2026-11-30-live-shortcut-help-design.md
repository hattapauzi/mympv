# Live shortcut help

## Goal

Press `?` to look up common mympv and playback shortcuts without leaving the player. Show the keys mpv actually uses, not a second copy of their configuration. This is a quick reference, not an exhaustive binding inspector or a key editor.

## Behavior

- `?` opens or closes the overlay by default. Register it as a weak Lua binding so `input.conf` can override it. `Esc` dismisses it while open and is released when it closes. Playback continues and other shortcuts keep working.
- Show a compact list grouped into playback and mympv actions, with labels such as “Play / pause”, “Open history”, and “Skip to silence”. Omit actions that have no displayed binding. Leave media keys and mouse buttons off playback rows to keep the cheat sheet compact; keep ordinary keyboard aliases. Group known script aliases under one label. Collapse case-only keys when both bind the same action (`Ctrl+z` / `Ctrl+Z` → `Ctrl+z`); retain genuinely distinct alternatives (`Ctrl+c` / `Meta+c`) and uppercase keys with no lowercase equivalent.
- Move SmartSkip's configured silence skip from `?` to `Alt+/`. Document both shortcuts and how to remap help in `docs/keybinds.md`. Add the local script to `README.md` and `docs/scripts.md`.

## Approaches

- **Chosen: curated labels with live key lookup.** A small Lua overlay reads mpv's `input-bindings` property each time it opens. Resolve which binding wins per key before matching the curated actions, using the precedence in mpv's own binding viewer: skip inactive sections, prefer strong bindings over weak ones, then compare priority. Keep the first entry in mpv's returned order on exact ties. A winning `ignore` or empty command blocks fallbacks but isn't displayed. Normalize whitespace and command prefixes (such as `no-osd`, `repeatable`, and `nonscalable`) before matching either playback commands or `script-binding` targets. An edit to a config file appears once mpv loads it; the overlay does not reload files.
- **Built-in binding viewer.** Less code, but displays a full list rather than the requested quick reference.
- **Shared binding registry or script rewrites.** Duplicates information mpv already provides and couples otherwise independent scripts. Keep the bundled scripts intact; change only the SmartSkip config for the remap. Both installers already include new Lua scripts.

## Verification

Check remaps, weak and strong conflicts, `ignore` and empty winners, equal-priority ties, prefix and alias matching, case-only alias collapse, media/mouse filtering, and missing or empty binding data. Verify that `?` and `Esc` dismiss without leaving a temporary binding behind and that overriding `?` in `input.conf` works. Check readability in a normal window and fullscreen.
