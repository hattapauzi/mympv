# Bundled Scripts Reference

This document details every Lua script included in **mympv**, its bundled version, and key features. For all active shortcuts, see the **[Keybinds Reference](keybinds.md)**.

---

## Overview

| Script | Bundled Version | Purpose | Config File | Upstream |
| :--- | :--- | :--- | :--- | :--- |
| [Shortcut Help](#shortcut-help) | — | In-player cheat sheet with live key lookup | [`input.conf`](../input.conf) (optional remap) | Built-in (`mympv`) |
| [SmartSkip](#smartskip) | `1.2` | Auto-skip intros/outros, silence skip, chapter editing, autoload | [SmartSkip.conf](../script-opts/SmartSkip.conf) | [Eisa01/mpv-scripts](https://github.com/Eisa01/mpv-scripts#smartskip) |
| [SmartCopyPaste_II](#smartcopypaste_ii) | `3.2.1` | Smart clipboard copy/paste with timestamps and LogManager | [SmartCopyPaste_II.conf](../script-opts/SmartCopyPaste_II.conf) | [Eisa01/mpv-scripts](https://github.com/Eisa01/mpv-scripts#smartcopypaste_ii) |
| [SimpleHistory](#simplehistory) | `1.1.6` | Playback history, auto-resume, incognito mode, and LogManager | [SimpleHistory.conf](../script-opts/SimpleHistory.conf) | [Eisa01/mpv-scripts](https://github.com/Eisa01/mpv-scripts#simplehistory) |
| [UndoRedo](#undoredo) | `2.2` | Undo and redo accidental timeline seeks | *(in-script)* | [Eisa01/mpv-scripts](https://github.com/Eisa01/mpv-scripts#undoredo) |
| [thumbfast](#thumbfast) | — | High-performance on-the-fly timeline thumbnailer | [thumbfast.conf](../script-opts/thumbfast.conf) | [po5/thumbfast](https://github.com/po5/thumbfast) |
| [osc.lua](#osclua-vanilla-osc-for-thumbfast) | — | Vanilla mpv OSC patched with `thumbfast` thumbnails and `quality-menu` button | *(optional `osc.conf`)* | [po5/thumbfast (vanilla-osc)](https://github.com/po5/thumbfast/blob/vanilla-osc/player/lua/osc.lua) |
| [quality-menu](#quality-menu) | `4.2.1` | Interactive on-the-fly video/audio stream quality switcher (yt-dlp) | [quality-menu.conf](../script-opts/quality-menu.conf) | [christoph-heinrich/mpv-quality-menu](https://github.com/christoph-heinrich/mpv-quality-menu) |
| [discord_rpc](#discord_rpc) | `1.0` | Cross-platform Discord Rich Presence via native IPC (Windows & Linux) | [discord_rpc.conf](../script-opts/discord_rpc.conf) | Built-in (`mympv`) |

---

## Shortcut Help

Press `?` to see common playback and mympv shortcuts. The overlay reads active keys from the running player every time it opens. `?` or `Esc` closes it without interrupting playback. See [In-player help](keybinds.md#in-player-help) for remapping instructions.

## SmartSkip

Automatically or manually skip openings, intros, outros, and previews, detect silence in unchaptered videos, manage chapters, and autoload sibling files into the playlist.

![SmartSkip Demo](https://raw.githubusercontent.com/Eisa01/mpv-scripts/master/.misc/smartskip_demo1.webp)

### Key Features

- **Smart Next / Prev:** Chains silence-skip, chapter navigation, and playlist navigation based on configurable rules.
- **Skip to Silence:** Detects audio silence to skip intros/outros in videos without chapters, automatically adding a chapter marker when found.
- **Auto-Skip:** Automatically skips chapters matching configured categories (`opening`, `ending`, `preview`) after a 3-second countdown.
- **Chapter Editing:** Add, remove, and save chapters to external files (stored globally in `<mpv-config>/chapters/`).
- **Playlist Autoload:** Automatically loads sibling media files in the same directory into the playlist.

See **[SmartSkip Keybinds](keybinds.md#smartskip)** for all controls.

---

## SmartCopyPaste_II

Copy and paste media paths, URLs, playlists, subtitles, and timestamps directly into mpv, backed by a searchable clipboard log ([LogManager](https://github.com/Eisa01/mpv-scripts#logmanager)).

![SmartCopyPaste_II Demo](https://raw.githubusercontent.com/Eisa01/mpv-scripts/master/.misc/smartcopypaste_ii_demo1.webp)

### Key Features

- **Copy & Paste with Timestamps:** Copies file paths or URLs along with the current playback timestamp (with site-specific formats for YouTube, Twitch, and Twitter).
- **Multi-Paste:** Paste newline-separated lists of files or URLs to build a playlist automatically.
- **Protocol & Subtitle Support:** Works with local files, `http(s)://`, `magnet:`, `rtmp:`, `file:`, and subtitle extensions (`.srt`, `.ass`, `.vtt`, etc.).
- **Clipboard Log:** Saves copy/paste history to `<mpv-config>/mpvClipboard.log`, browsable in-player via LogManager.

See **[SmartCopyPaste_II Keybinds](keybinds.md#smartcopypaste_ii)** and **[LogManager Controls](keybinds.md#logmanager-controls)**.

---

## SimpleHistory

Logs playback history and timestamps so you can resume where you left off, browse watch history inside mpv, or toggle incognito mode.

![SimpleHistory Demo](https://raw.githubusercontent.com/Eisa01/mpv-scripts/master/.misc/simplehistory_demo1.webp)

### Key Features

- **Idle Launch:** Opens Recents without starting playback (`startup_idle_behavior=none`, `auto_run_list_idle=recents`).
- **Position Resume:** Saves playback positions to `<mpv-config>/mpvHistory.log` and prompts to resume when reopening a file (`resume_offset=-0.65`s).
- **Incognito Mode:** Temporarily pauses history logging, removes the current entry when toggled on, and notifies `discord_rpc` to hide Discord Rich Presence automatically.
- **Blacklist / Whitelist:** Exclude (or exclusively include) specific paths, extensions, domains, or protocols.
- **History LogManager:** Search, filter (`all`, `recents`, `distinct`, `protocols`, `playing`, `fileonly`, `titleonly`, `keywords`), sort, and queue items directly inside mpv.

See **[SimpleHistory Keybinds](keybinds.md#simplehistory)** and **[LogManager Controls](keybinds.md#logmanager-controls)**.

---

## UndoRedo

Undo and redo accidental timeline seeks with OSD feedback.

![UndoRedo Demo](https://raw.githubusercontent.com/Eisa01/mpv-scripts/master/.misc/undoredo_demo1.webp)

See **[UndoRedo Keybinds](keybinds.md#undoredo)**.

---

## thumbfast

High-performance, on-the-fly timeline thumbnail previewer with no background pre-generation and no external dependencies.

[Preview of thumbfast on different UIs](https://user-images.githubusercontent.com/42466980/199102896-65f9e989-4189-4734-82a7-bda8ee63c7a6.webm)

- **Usage:** Hover over the timeline seek bar to view live thumbnails.
- **Note:** `thumbfast.lua` only generates thumbnails; it requires a compatible UI script to display them, which is provided by the bundled `scripts/osc.lua`.

---

## osc.lua (Vanilla OSC for thumbfast)

A drop-in replacement for mpv's built-in On Screen Controller (`osc`) with `thumbfast` thumbnail rendering and the `quality-menu` OSC button (`≚`) integrated. It automatically disables mpv's built-in `osc` (`osc=no`) and loads itself in its place.

---

## quality-menu

Interactive OSD menu for switching streamed video and audio formats (`ytdl-format`) on the fly without losing your playback position (requires mpv `0.39.0+` and `yt-dlp`).

### Key Features

- **Live Format List:** Queries `yt-dlp` for all available resolutions, frame rates, codecs, bitrates, and sizes, automatically hiding columns identical across all formats.
- **Per-URL Session Memory:** Remembers your chosen format for each URL during the current session.
- **Keyboard & OSC Controls:** Open with `F` (video) or `Alt+f` (audio) via [`input.conf`](../input.conf), or click the `≚` button on the OSC bottombar (left-click: video, right-click: audio).

See **[quality-menu Keybinds](keybinds.md#quality-menu)** and **[quality-menu Configuration](configuration.md#quality-menu-script-optsquality-menuconf)** for details.

---

## discord_rpc

Cross-platform Discord Rich Presence script that connects directly to the local Discord desktop app over IPC without requiring external binaries or `pip` packages.

### Key Features

- **Cross-Platform Native IPC:** Uses LuaJIT FFI directly against Windows Named Pipes (`\\.\pipe\discord-ipc-*`) and Linux/macOS Unix Domain Sockets (including native, Flatpak, and Snap Discord paths). Automatically falls back to Python 3's standard library on non-LuaJIT Linux builds (such as stock Debian/Ubuntu `liblua5.2` mpv packages).
- **Smart Activity Types:** Automatically displays **Watching** for video files and **Listening** for audio-only tracks (configurable to `watching`, `listening`, or `playing`).
- **Live Progress Bar & Playback State:** Shows live elapsed/remaining timestamps while playing, pauses the timer with a `Paused (MM:SS / MM:SS)` indicator when paused, and reflects buffering, looping, chapters, playlist position, and playback speed.
- **Filename Cleanup:** Automatically strips extensions, `[ReleaseGroup]` tags, resolution/codec tags, and dot separators from raw filenames while preserving embedded titles and stream titles.
- **Privacy Controls:** Toggle live with `Ctrl+Shift+d`, automatically hides when `SimpleHistory` incognito mode (`Ctrl+Shift+n`) is active (`incognito_mode_behavior=hide|mask|ignore`), hide titles (`hide_title=yes`), hide when idle/paused, or exclude specific folders with `exclude_paths`.

See **[discord_rpc Keybinds](keybinds.md#discord_rpc)** and **[discord_rpc Configuration](configuration.md#discord_rpc-script-optsdiscord_rpcconf)** for details.
