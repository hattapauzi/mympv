# Configuration Guide

This guide explains the core mpv settings and script options pre-configured in **mympv**, and how to customize them for your setup.

---

## Core `mpv.conf` Settings

[mpv.conf](../mpv.conf) contains four baseline player settings:

```ini
input-default-bindings=yes
fs=yes
hwdec=auto
ytdl-format=bestvideo[height<=?1080]+bestaudio/best[height<=?1080]
```

| Option | Value | Effect |
| :--- | :--- | :--- |
| `input-default-bindings` | `yes` | Keeps mpv's default keyboard bindings enabled alongside script keybinds |
| `fs` | `yes` | Launches mpv in fullscreen mode by default |
| `hwdec` | `auto` | Enables automatic hardware video decoding when supported |
| `ytdl-format` | `bestvideo[height<=?1080]+bestaudio/best[height<=?1080]` | Caps initial network streams (e.g., YouTube) at 1080p; you can still switch higher (e.g., 4K) or lower on the fly via `quality-menu` (`F`) |

To disable fullscreen on startup, change `fs=yes` to `fs=no` in `mpv.conf`.

---

## Script Options (`script-opts/`)

Each major script reads its configuration from a matching `.conf` file inside `script-opts/`. If you installed using `--symlink` / `-Symlink`, edits in your local repository take effect on the next mpv launch.

### SmartSkip ([`script-opts/SmartSkip.conf`](../script-opts/SmartSkip.conf))

Notable settings enabled in **mympv**:

| Option | Value | Behavior |
| :--- | :--- | :--- |
| `autoskip_chapter` | `yes` | Automatically skips chapters matching configured categories |
| `autoskip_countdown` | `3` | 3-second countdown before auto-skipping (set `0` for instant skip) |
| `skip` (internal chapters) | `toggle;toggle_idx;opening;ending;preview` | Auto-skips openings, endings, previews, and manually toggled chapters |
| `silence_audio_level` | `-40` | Silence threshold in dB (lower = more sensitive) |
| `silence_duration` | `0.65` | Minimum silence length (seconds) to stop skipping |
| `max_skip_duration` | `130` | Maximum seconds silence-skip will advance before stopping |
| `add_chapter_on_skip` | `yes` | Automatically adds a chapter marker where silence is detected |
| `global_chapters` | `yes` | Saves external chapter files centrally in `<mpv-config>/chapters/` |
| `hash_global_chapters` | `yes` | Hashes filenames so files with identical names don't collide |
| `autoload_playlist` | `yes` | Automatically loads sibling media files in the same folder |

### SimpleHistory ([`script-opts/SimpleHistory.conf`](../script-opts/SimpleHistory.conf))

Notable settings enabled in **mympv**:

| Option | Value | Behavior |
| :--- | :--- | :--- |
| `startup_idle_behavior` | `resume` | Automatically resumes the last played file when launching mpv idle |
| `auto_run_list_idle` | `recents` | Opens the recent history list when mpv is idle |
| `resume_option` | `notification` | Shows an OSD prompt to resume previously watched files |
| `resume_offset` | `-0.65` | Rewinds 0.65s before the saved resume point for context |
| `resume_option_threshold` | `2` | Triggers resume only between 2% and 98% of video duration |
| `log_path` / `log_file` | `/:dir%mpvconf%` / `mpvHistory.log` | Stores history in your mpv config directory |
| `open_list_keybind` | `[ ["shift+H", "all"] ]` | Opens history overlay with `Shift+H` |
| `history_incognito_mode_keybind` | `["ctrl+shift+n"]` | Toggles incognito mode with `Ctrl+Shift+n` |

> [!TIP]
> If you prefer mpv to stay on the blank idle screen when launched without a file, set `startup_idle_behavior=none` and `auto_run_list_idle=none` in `script-opts/SimpleHistory.conf`.

### SmartCopyPaste_II ([`script-opts/SmartCopyPaste_II.conf`](../script-opts/SmartCopyPaste_II.conf))

Notable settings enabled in **mympv**:

| Option | Value | Behavior |
| :--- | :--- | :--- |
| `device` | `auto` | Auto-detects Linux, Windows, or macOS |
| `linux_copy` / `linux_paste` | `wl-copy` / `wl-paste -n` | Uses `wl-clipboard` on Linux/Wayland (switch to `xclip` on X11) |
| `windows_copy` / `windows_paste` | `powershell` | Uses PowerShell clipboard commands on Windows |
| `copy_time_method` | `all` | Includes current playback timestamp when copying local files and URLs |
| `running_paste_behavior` | `playlist` | Appends pasted items to the playlist when a video is already playing |
| `log_path` / `log_file` | `/:dir%mpvconf%` / `mpvClipboard.log` | Stores clipboard history in your mpv config directory |

### thumbfast ([`script-opts/thumbfast.conf`](../script-opts/thumbfast.conf))

Notable settings enabled in **mympv**:

| Option | Value | Behavior |
| :--- | :--- | :--- |
| `max_height` / `max_width` | `200` / `200` | Maximum thumbnail dimensions in pixels |
| `tone_mapping` | `auto` | Applies HDR tone-mapping to thumbnails automatically |
| `network` | `no` | Disabled for network streams (set `yes` to enable for YouTube, etc.) |
| `audio` | `no` | Disabled for audio-only files |
| `hwdec` | `no` | Software decoding for thumbnailer (more reliable across GPUs) |
| `mpv_path` | `mpv` | Executable name/path used to spawn the thumbnailer |

### quality-menu ([`script-opts/quality-menu.conf`](../script-opts/quality-menu.conf))

Uses upstream defaults in **mympv**, with `F` / `Alt+f` bound in [`input.conf`](../input.conf):

| Option | Value | Behavior |
| :--- | :--- | :--- |
| `fetch_formats` | `yes` | Queries `yt-dlp` for live available formats |
| `start_with_menu` | `no` | Opens only on demand via `F`, `Alt+f`, or the OSC `≚` button |
| `menu_timeout` | `6` | Auto-closes the menu after 6 seconds of inactivity (`0` to disable) |
| `hide_identical_columns` | `yes` | Hides format columns that are identical across all entries |
| `sort_video` / `sort_audio` | `height,fps,tbr,size,format_id` / `asr,tbr,size,format_id` | Default format sort order |

### UndoRedo ([`scripts/UndoRedo.lua`](../scripts/UndoRedo.lua))

`UndoRedo` does not use a `script-opts` file. To disable OSD messages or change keybinds, edit `local osd_messages = true` (line 25) or the `mp.add_key_binding` calls at the bottom of `scripts/UndoRedo.lua`.

### discord_rpc ([`script-opts/discord_rpc.conf`](../script-opts/discord_rpc.conf))

Notable settings enabled in **mympv**:

| Option | Value | Behavior |
| :--- | :--- | :--- |
| `enabled` | `yes` | Enables Discord Rich Presence on startup |
| `toggle_keybind` | `Ctrl+Shift+d` | Toggles Discord Rich Presence on/off during playback |
| `client_id` | `737663962677510245` | Discord Application ID (`mpv` with `mpv`/`play`/`pause`/`loop`/`stop`/`buffer` assets) |
| `activity_type` | `auto` | Uses `Watching` for video/idle and `Listening` for audio-only files (`auto`, `watching`, `listening`, `playing`) |
| `status_display_type` | `name` | Controls member-list header text: `name` (`Watching mpv`), `details` (`Watching <Title>`), or `state` |
| `clean_filename` | `yes` | Strips extensions, `[Group]` tags, and scene/resolution tags from filenames |
| `show_time` | `yes` | Displays a live progress bar / elapsed timer during playback |
| `show_chapter` / `show_playlist` | `yes` / `yes` | Shows current chapter title and playlist index (`[pos/total]`) in the state line |
| `hide_when_idle` / `hide_when_paused` | `no` / `no` | Set to `yes` to clear Discord status while idle or paused |
| `hide_title` | `no` | Privacy mode: shows generic `"Watching a video"` / `"Listening to audio"` |
| `incognito_mode_behavior` | `hide` | Reaction to `SimpleHistory` incognito mode (`Ctrl+Shift+n`): `hide` (clear presence), `mask` (hide title), or `ignore` |
| `exclude_paths` | *(empty)* | Semicolon-separated path substrings to exclude from Discord Rich Presence |

---

## Log & Data Files Created at Runtime

Once installed and in use, the scripts store their runtime data inside your mpv config directory:

| Path | Created By | Purpose |
| :--- | :--- | :--- |
| `mpvHistory.log` | `SimpleHistory` | Playback history and saved timestamps |
| `mpvClipboard.log` | `SmartCopyPaste_II` | Clipboard copy/paste log |
| `chapters/` | `SmartSkip` | Saved external chapter files (hashed by default) |
