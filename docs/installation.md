# Installation & Maintenance Guide

This guide covers prerequisites, automatic and manual installation, symlink workflows, backups, rollback, and platform-specific troubleshooting for **mympv**.

---

## Prerequisites

| Requirement | Linux | Windows | Notes |
| :--- | :--- | :--- | :--- |
| **[mpv](https://mpv.io/installation/)** | Required | Required | Must be installed and available in `PATH` |
| **Git** | Required | Required | Used to clone and update this repository |
| **`wl-clipboard`** | Recommended | Not needed | Required by `SmartCopyPaste_II` on Wayland (see [X11 note](#linux-clipboard-x11-vs-wayland)) |
| **PowerShell** | Not needed | Included | Used by `install.ps1` and `SmartCopyPaste_II` |

---

## Quick Install

Clone the repository first:

```sh
git clone https://github.com/HattaPauzi/mympv.git
cd mympv
```

### Linux

```sh
./install.sh
```

By default, `install.sh` installs `mpv.conf`, `input.conf`, `scripts/`, and `script-opts/` into `${XDG_CONFIG_HOME:-$HOME/.config}/mpv`.

#### Options (`install.sh`)

| Flag | Description |
| :--- | :--- |
| `-t, --target DIR` | Install to a custom mpv config directory instead of the default |
| `-s, --symlink` | Symlink files from this repository instead of copying them |
| `--no-backup` | Skip backing up existing files before overwriting |
| `-h, --help` | Display usage help |

**Examples:**

```sh
# Install using symlinks so `git pull` updates your config automatically
./install.sh --symlink

# Install to a custom directory without creating backups
./install.sh --target /path/to/mpv-config --no-backup
```

### Windows (PowerShell)

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

By default, `install.ps1` installs `mpv.conf`, `input.conf`, `scripts/`, and `script-opts/` into `%APPDATA%\mpv`.

#### Options (`install.ps1`)

| Flag | Description |
| :--- | :--- |
| `-Target <dir>` | Install to a custom mpv config directory (e.g., `C:\mpv\portable_config`) |
| `-Symlink` | Create symbolic links to this repository instead of copying (requires Administrator privileges or Windows Developer Mode) |
| `-NoBackup` | Skip backing up existing files before overwriting |

**Examples:**

```powershell
# Install to a portable mpv configuration folder
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target "C:\mpv\portable_config"

# Install using symlinks (requires Developer Mode or elevated PowerShell)
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Symlink
```

---

## Manual Installation

If you prefer not to run the installer scripts, copy `mpv.conf`, `input.conf`, `scripts/`, and `script-opts/` into your mpv configuration directory (create it if it does not exist):

- **Linux:** `~/.config/mpv/` (or `$XDG_CONFIG_HOME/mpv/`)
- **Windows:** `%APPDATA%\mpv\` (or `<mpv-folder>\portable_config\` for portable builds)

---

## Updating

- **If installed with `--symlink` / `-Symlink`:**
  Run `git pull` inside your cloned `mympv` directory. Existing linked files update immediately. Re-run the installer if new scripts or config files were added to the repository.
- **If installed by copying:**
  Run `git pull` and re-run `./install.sh` or `install.ps1`. Existing files will be backed up automatically before being replaced.

---

## Backups, Rollback & Uninstalling

### Automatic Backups

Unless `--no-backup` / `-NoBackup` is passed, both installers back up any existing conflicting files before overwriting them into a timestamped folder inside your mpv config directory:

- **Linux:** `~/.config/mpv/backup-YYYYMMDD-HHMMSS/`
- **Windows:** `%APPDATA%\mpv\backup-YYYYMMDD-HHMMSS\`

### Rolling Back

To restore your previous configuration:

**Linux:**
```sh
# Replace the timestamp with your actual backup folder name
cp -a ~/.config/mpv/backup-YYYYMMDD-HHMMSS/. ~/.config/mpv/
```

**Windows (PowerShell):**
```powershell
# Replace the timestamp with your actual backup folder name
Copy-Item -Path "$env:APPDATA\mpv\backup-YYYYMMDD-HHMMSS\*" -Destination "$env:APPDATA\mpv\" -Recurse -Force
```

### Uninstalling

Remove the installed files from your mpv config directory:
- `mpv.conf`, `input.conf`
- `scripts/`: `SimpleHistory.lua`, `SmartCopyPaste_II.lua`, `SmartSkip.lua`, `UndoRedo.lua`, `discord_rpc.lua`, `osc.lua`, `quality-menu.lua`, `thumbfast.lua`
- `script-opts/`: `SimpleHistory.conf`, `SmartCopyPaste_II.conf`, `SmartSkip.conf`, `discord_rpc.conf`, `quality-menu.conf`, `thumbfast.conf`

*(Optional)* Also remove generated log/chapter files if you no longer need them: `mpvHistory.log`, `mpvClipboard.log`, and the `chapters/` directory.

---

## Platform-Specific Notes & Troubleshooting

### Windows: Recommended mpv Build & `PATH`

On Windows, use a recent mpv build for best compatibility with all bundled scripts:

1. Download [mpv-x86_64-windows-msvc](https://nightly.link/mpv-player/mpv/workflows/build/master/mpv-x86_64-windows-msvc.zip) from the [official GitHub CI builds](https://nightly.link/mpv-player/mpv/workflows/build/master).
2. Extract it to a permanent location (e.g., `C:\mpv`).
3. Add that directory to your Windows **Environment Variables → `Path`** so `mpv` works from PowerShell and scripts like `thumbfast` can locate the `mpv` executable.

### Windows: `-Symlink` Permission Error

Creating symbolic links on Windows requires either:
- Enabling **Windows Developer Mode** (*Settings → Privacy & security → For developers → Developer Mode*), or
- Running PowerShell **as Administrator**.

If neither is available, run `install.ps1` without `-Symlink` to copy files instead.

### Linux: Clipboard (`X11` vs `Wayland`)

`SmartCopyPaste_II` defaults to `wl-clipboard` (Wayland) on Linux:

```ini
linux_copy=wl-copy
linux_paste=wl-paste -n
```

- **Wayland users:** Ensure `wl-clipboard` is installed via your package manager (e.g., `sudo apt install wl-clipboard`, `sudo pacman -S wl-clipboard`).
- **X11 users:** Install `xclip` and update `script-opts/SmartCopyPaste_II.conf`:
  ```ini
  linux_copy=xclip -silent -selection clipboard -in
  linux_paste=xclip -selection clipboard -o
  ```

### Thumbnails Not Appearing (`thumbfast`)

- Ensure `scripts/osc.lua` is installed alongside `scripts/thumbfast.lua` (both are installed automatically by `install.sh` / `install.ps1`).
- Ensure `mpv` is in your system `PATH`, or set `mpv_path` in `script-opts/thumbfast.conf`.
- Network stream thumbnails (e.g., YouTube) are disabled by default; set `network=yes` in `script-opts/thumbfast.conf` to enable them.

### Discord Rich Presence Not Showing (`discord_rpc`)

- You must use the **Discord desktop app** (Rich Presence uses local IPC and does not work with Discord in a browser).
- In Discord, enable **Settings → Activity Privacy → Share your detected activities with others**.
- **Linux (Debian/Ubuntu):** Stock `apt` builds of `mpv` are often linked against `liblua5.2` (without LuaJIT FFI). `discord_rpc.lua` automatically falls back to `python3` (standard library only, no `pip` packages needed) — ensure `python3` is installed.
- **Linux (Flatpak/Snap Discord):** Supported automatically (`$XDG_RUNTIME_DIR/app/com.discordapp.Discord` and `$XDG_RUNTIME_DIR/snap.discord` are checked alongside `$XDG_RUNTIME_DIR` and `/tmp`). If Discord runs in a sandboxed Flatpak and still cannot be reached, make sure `mpv` itself is not isolated from `$XDG_RUNTIME_DIR` (for Flatpak `mpv`, grant access via `flatpak override --user --filesystem=xdg-run/app/com.discordapp.Discord:create io.mpv.Mpv`).
