# mympv

A curated, cross-platform **mpv** configuration bundle for **Linux** and **Windows**, pre-configured with quality-of-life Lua scripts, tuned script options, and one-command installers with automatic backups.

---

## What's Included

| Component | Description | Config |
| :--- | :--- | :--- |
| **[SmartSkip](docs/scripts.md#smartskip)** | Auto-skip intros/outros/previews, skip to silence, chapter editing, and playlist autoload | [`SmartSkip.conf`](script-opts/SmartSkip.conf) |
| **[SmartCopyPaste_II](docs/scripts.md#smartcopypaste_ii)** | Copy/paste media paths, URLs, playlists, and timestamps with a searchable clipboard log | [`SmartCopyPaste_II.conf`](script-opts/SmartCopyPaste_II.conf) |
| **[SimpleHistory](docs/scripts.md#simplehistory)** | Playback history, auto-resume on launch, incognito mode, and in-player history browser | [`SimpleHistory.conf`](script-opts/SimpleHistory.conf) |
| **[UndoRedo](docs/scripts.md#undoredo)** | Undo and redo accidental timeline seeks | *(in-script)* |
| **[thumbfast](docs/scripts.md#thumbfast)** + **[osc.lua](docs/scripts.md#osclua-vanilla-osc-for-thumbfast)** | On-the-fly timeline hover thumbnails with a drop-in patched vanilla OSC | [`thumbfast.conf`](script-opts/thumbfast.conf) |
| **[discord_rpc](docs/scripts.md#discord_rpc)** | Cross-platform Discord Rich Presence (title, progress bar, play/pause, auto Watching/Listening) | [`discord_rpc.conf`](script-opts/discord_rpc.conf) |
| **[`mpv.conf`](mpv.conf)** | Baseline player settings (`fs=yes`, `hwdec=auto`, `input-default-bindings=yes`) | [`mpv.conf`](mpv.conf) |

---

## Quick Start

### Prerequisites

- **[mpv](https://mpv.io/installation/)** installed and available in your `PATH`.
- **Git** to clone this repository.
- **Linux (Wayland):** `wl-clipboard` (`wl-copy` / `wl-paste`) installed for clipboard support (X11 users: see [X11 clipboard setup](docs/installation.md#linux-clipboard-x11-vs-wayland)).
- **Windows:** A recent mpv build is recommended (e.g., [mpv-x86_64-windows-msvc](https://nightly.link/mpv-player/mpv/workflows/build/master/mpv-x86_64-windows-msvc.zip) from [GitHub CI builds](https://nightly.link/mpv-player/mpv/workflows/build/master)).

### Install

Clone the repository and run the installer for your platform. Existing conflicting files are backed up automatically to `backup-YYYYMMDD-HHMMSS/`.

```sh
git clone https://github.com/HattaPauzi/mympv.git
cd mympv
```

**Linux:**
```sh
./install.sh
```
*Common flags: `--target <dir>`, `--symlink`, `--no-backup` (`./install.sh --help` for details).*

**Windows (PowerShell):**
```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```
*Common flags: `-Target <dir>`, `-Symlink`, `-NoBackup`.*

> [!TIP]
> Pass `--symlink` (Linux) or `-Symlink` (Windows, requires Developer Mode or Administrator) so `git pull` updates your active mpv configuration automatically.

For manual installation, rollback instructions, and troubleshooting, see the **[Installation & Maintenance Guide](docs/installation.md)**.

---

## Documentation

- **[Installation & Maintenance Guide](docs/installation.md)** — Prerequisites, installer flags, symlink workflow, backup/rollback, and platform troubleshooting.
- **[Keybinds Reference](docs/keybinds.md)** — Complete cheat sheet of all active shortcuts and LogManager controls.
- **[Bundled Scripts Reference](docs/scripts.md)** — Features, bundled versions, and demos for all included scripts.
- **[Configuration Guide](docs/configuration.md)** — Core `mpv.conf` settings, notable `script-opts` customizations, and runtime files.

---

## Repository Structure

```text
mympv/
├── mpv.conf                    # Core mpv player configuration
├── install.sh                  # Linux installer (copy/symlink + auto-backup)
├── install.ps1                 # Windows PowerShell installer (copy/symlink + auto-backup)
├── scripts/                    # Bundled Lua scripts
│   ├── SimpleHistory.lua
│   ├── SmartCopyPaste_II.lua
│   ├── SmartSkip.lua
│   ├── UndoRedo.lua
│   ├── discord_rpc.lua         # Cross-platform Discord Rich Presence
│   ├── osc.lua                 # Vanilla OSC with thumbfast integration
│   └── thumbfast.lua
├── script-opts/                # Pre-configured options for each script
│   ├── SimpleHistory.conf
│   ├── SmartCopyPaste_II.conf
│   ├── SmartSkip.conf
│   ├── discord_rpc.conf
│   └── thumbfast.conf
└── docs/                       # Detailed documentation
    ├── installation.md         # Install options, updates, rollback & troubleshooting
    ├── keybinds.md             # Complete keybinds cheat sheet
    ├── scripts.md              # Script features, versions & demos
    └── configuration.md        # Player & script-opts configuration guide
```

---

## Contributing

Contributions, bug fixes, and script updates are welcome:

1. Fork the repository and create a feature branch.
2. Keep script changes and matching `script-opts/*.conf` updates in sync.
3. Update the relevant guide in `docs/` (and `README.md` if adding/removing scripts or changing top-level usage).
4. Test installation on your target platform (`./install.sh --target /tmp/mpv-test` on Linux or `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Target "$env:TEMP\mpv-test"` on Windows).
5. Open a Pull Request describing the change and why it helps.

---

## Credits & License

This repository bundles and configures scripts created by:

- **[Eisa01/mpv-scripts](https://github.com/Eisa01/mpv-scripts)** — `SmartSkip`, `SmartCopyPaste_II`, `SimpleHistory`, `UndoRedo` *(BSD 2-Clause)*
- **[po5/thumbfast](https://github.com/po5/thumbfast)** — `thumbfast` and patched `osc.lua` *(MPL 2.0)*

This repository's configuration and installer scripts are licensed under the [MIT License](LICENSE).
