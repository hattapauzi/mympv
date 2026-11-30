# Keybinds Reference

Complete list of **effective keybinds** configured in **mympv**. All shortcuts reflect the active settings in [`script-opts/`](../script-opts/) (with deviations from upstream defaults noted).

---

## In-player help

Press `?` to open the Cheatsheet for common playback and mympv shortcuts. Press it again or press `Esc` to close. The Cheatsheet reads the keys from the running player each time it opens; it doesn't reload configuration files.

Press `Ctrl+?` to toggle mpv’s full viewer of currently active bindings, including default and custom shortcuts. Use `Up` and `Down` to scroll. Opening either help view closes the other.

To move the quick cheat sheet to another key, add these lines to [`input.conf`](../input.conf):

```conf
g script-binding shortcut_help/toggle
? ignore
```

## SmartSkip

Configured in [`script-opts/SmartSkip.conf`](../script-opts/SmartSkip.conf).

| Keybind | Action | Description |
| :--- | :--- | :--- |
| `>` | `smart-next` | Smart skip: silence-skip → next chapter → next playlist item (also proceeds an active auto-skip countdown) |
| `<` | `smart-prev` | Smart previous: beginning → previous chapter → previous playlist item (also cancels an active auto-skip countdown) |
| `Alt+/` | `silence-skip` | Fast-forward until audio silence is detected (press again to cancel) |
| `Ctrl+Right` | `chapter-next` | Jump to next chapter, or next playlist item if none |
| `Ctrl+Left` | `chapter-prev` | Jump to previous chapter, beginning of file, or previous playlist item |
| `Enter` / `y` / `>` | Proceed Auto-Skip | Immediately skip during an active auto-skip countdown |
| `Esc` / `n` / `<` / Pause | Cancel Auto-Skip | Cancel an active auto-skip countdown |
| `Ctrl+.` | `toggle-autoskip` | Toggle Auto-Skip on/off for the current session |
| `Alt+.` | `toggle-category-autoskip` | Toggle Auto-Skip for the current chapter/category in this session |
| `n` | `add-chapter` | Add a chapter at the current playback position |
| `Alt+n` | `remove-chapter` | Remove the current chapter |
| `Ctrl+n` | `write-chapters` | Save chapter changes to an external chapter file |
| *(unbound)* | `toggle-autoload` | Toggle autoload for the current session |
| *(unbound)* | `edit-chapter` | Rename the current chapter (requires [mpv-user-input](https://github.com/CogentRedTester/mpv-user-input); disabled in `mympv`) |
| *(unbound)* | `bake-chapters` | Merge chapter changes directly into an MKV file |

---

## SmartCopyPaste_II

Configured in [`script-opts/SmartCopyPaste_II.conf`](../script-opts/SmartCopyPaste_II.conf).

| Keybind | Action | Description |
| :--- | :--- | :--- |
| `Ctrl+c` / `Meta+c` | `copy` | Copy current file path or URL with playback timestamp |
| `Ctrl+v` / `Meta+v` | `paste` | Paste and open from clipboard (appends to playlist if a video is already playing) |
| `Ctrl+Alt+c` / `Meta+Alt+c` | `copy-specific` | Copy file path only (without timestamp) |
| `Ctrl+Alt+v` / `Meta+Alt+v` | `paste-specific` | Paste and append item to the current playlist |
| `c` / `C` | `open-list` | Open the Clipboard LogManager overlay |

---

## SimpleHistory

Configured in [`script-opts/SimpleHistory.conf`](../script-opts/SimpleHistory.conf).

| Keybind | Action | Description |
| :--- | :--- | :--- |
| `Ctrl+r` / `Ctrl+R` | `history-resume` | **Playing:** Resume last saved position for current file. **Idle:** Load and resume last played item. |
| `Alt+r` / `Alt+R` | `history-load-last` | **Playing:** Append last closed video to playlist. **Idle:** Load last closed video from the beginning. |
| `Ctrl+Shift+n` | `history-incognito-mode` | Toggle incognito mode — pauses history logging and hides Discord Rich Presence *(customized in `mympv`; upstream default is `Ctrl+H`)* |
| `Shift+H` | `open-list` | Open the History LogManager overlay *(customized in `mympv`; upstream defaults are `h` and `r`)* |

---

## LogManager Controls

Active whenever the History (`Shift+H`) or Clipboard (`c`) overlay is open.

| Keybind | Action |
| :--- | :--- |
| `Up` / `Down` / Mouse Wheel | Move cursor up or down |
| `PgUp` / `PgDn` / `Home` / `End` | Page up/down or jump to first/last item |
| `Left` / `Right` / Mouse Back & Forward | Switch between filters |
| `h` (History) / `c` (Clipboard) | Jump to `all` filter (press again to close list) |
| `r` / `d` / `f` | Jump to `recents` / `distinct` / `fileonly` filter (case-insensitive; press active filter key again to close) |
| `0`–`9` | Quick-select visible list item |
| `Enter` / Middle Click | Load selected item |
| `Ctrl+Enter` | Append selected item to playlist |
| `Shift` + Navigation / `Ctrl+a` / `Ctrl+d` | Multi-select items / select all / clear selection |
| `Shift+Enter` | Append all highlighted items to playlist |
| `Del` / `Shift+Del` | Delete selected / highlighted entries from log |
| `Ctrl+f` | Activate search (`Alt+Enter` exits typing mode while keeping results) |
| `Alt+s` | Cycle sort order |
| `Esc` / Right Click | Close search or close list |

---

## UndoRedo

Configured directly in [`scripts/UndoRedo.lua`](../scripts/UndoRedo.lua).

| Keybind | Action | Description |
| :--- | :--- | :--- |
| `Ctrl+z` / `Ctrl+Z` | `undo` | Return to the previous playback position before seeking |
| `Ctrl+y` / `Ctrl+Y` | `redo` | Restore a seek that was undone |
| `Ctrl+Alt+z` / `Ctrl+Alt+Z` | `undoLoop` | Toggle back and forth between the current and previous position |

---

## thumbfast + osc.lua

- **Hover over timeline seek bar** — Displays on-the-fly video preview thumbnails.
- **Click `≚` button on OSC bar** — Left-click opens the video quality menu; right-click opens the audio quality menu.

---

## quality-menu

Configured in [`input.conf`](../input.conf) and [`script-opts/quality-menu.conf`](../script-opts/quality-menu.conf).

| Keybind | Action | Description |
| :--- | :--- | :--- |
| `F` | `quality_menu/video_formats_toggle` | Open/close the video stream quality menu |
| `Alt+f` | `quality_menu/audio_formats_toggle` | Open/close the audio stream quality menu |
| `Up` / `Down` / Mouse Wheel | Move cursor | Navigate formats while the menu is open |
| `Enter` / Left Click | Select format | Switch to the highlighted format and reload at current timestamp |
| `Esc` / Right Click | Close menu | Close the quality menu |

---

## discord_rpc

Configured in [`script-opts/discord_rpc.conf`](../script-opts/discord_rpc.conf).

| Keybind | Action | Description |
| :--- | :--- | :--- |
| `Ctrl+Shift+d` | `discord-rpc-toggle` | Toggle Discord Rich Presence on/off for the current session |

---

## Customizing Keybinds

- For `SmartSkip`, `SmartCopyPaste_II`, `SimpleHistory`, and `discord_rpc`, edit the `*_keybind` entries in their matching [`script-opts/`](../script-opts/) `.conf` file.
- For `quality-menu`, edit [`input.conf`](../input.conf) for open/toggle bindings and [`script-opts/quality-menu.conf`](../script-opts/quality-menu.conf) for in-menu navigation bindings.
- For `UndoRedo`, edit the `mp.add_key_binding(...)` lines at the bottom of [`scripts/UndoRedo.lua`](../scripts/UndoRedo.lua).
- Default mpv keybinds remain active via `input-default-bindings=yes` in [`mpv.conf`](../mpv.conf).
