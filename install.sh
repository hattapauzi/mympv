#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
DEFAULT_TARGET="${XDG_CONFIG_HOME:-$HOME/.config}/mpv"

TARGET_DIR="$DEFAULT_TARGET"
USE_SYMLINK=false
DO_BACKUP=true

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Install mympv configuration files (mpv.conf, input.conf, scripts/, script-opts/) on Linux.

Options:
  -t, --target DIR   Install to a custom mpv config directory
                     (default: $DEFAULT_TARGET)
  -s, --symlink      Symlink files from this repository instead of copying
      --no-backup    Skip backing up existing files before overwriting
  -h, --help         Show this help message
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -t|--target)
            if [[ $# -lt 2 || -z "$2" || "$2" == -* ]]; then
                echo "Error: $1 requires a non-empty directory argument." >&2
                exit 1
            fi
            TARGET_DIR="$2"
            shift 2
            ;;
        -s|--symlink)
            USE_SYMLINK=true
            shift
            ;;
        --no-backup)
            DO_BACKUP=false
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Error: Unknown option '$1'" >&2
            usage >&2
            exit 1
            ;;
    esac
done

# Verify required source files exist
for required in "mpv.conf" "input.conf" "scripts" "script-opts"; do
    if [[ ! -e "$SCRIPT_DIR/$required" ]]; then
        echo "Error: Expected '$required' in $SCRIPT_DIR" >&2
        exit 1
    fi
done

# Prevent overwriting the repository itself
if [[ -e "$TARGET_DIR" && ! -d "$TARGET_DIR" ]]; then
    echo "Error: Target path exists and is not a directory: $TARGET_DIR" >&2
    exit 1
fi

if [[ -d "$TARGET_DIR" ]]; then
    TARGET_DIR_REAL="$(cd "$TARGET_DIR" && pwd -P)"
    if [[ "$TARGET_DIR_REAL" == "$SCRIPT_DIR" ]]; then
        echo "Error: Target directory cannot be the same as the repository directory ($SCRIPT_DIR)." >&2
        exit 1
    fi
fi

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="$TARGET_DIR/backup-$TIMESTAMP"
BACKED_UP=false

backup_if_exists() {
    local dest="$1"
    local rel="$2"
    if [[ "$DO_BACKUP" == true && ( -e "$dest" || -L "$dest" ) ]]; then
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        cp -a "$dest" "$BACKUP_DIR/$rel"
        BACKED_UP=true
    fi
}

install_item() {
    local src="$1"
    local rel="$2"
    local dest="$TARGET_DIR/$rel"

    mkdir -p "$(dirname "$dest")"

    if [[ "$USE_SYMLINK" == true && -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
        echo "  [skip] $rel (already linked)"
        return
    fi

    backup_if_exists "$dest" "$rel"

    if [[ "$USE_SYMLINK" == true ]]; then
        rm -f "$dest"
        ln -s "$src" "$dest"
        echo "  [link] $rel"
    else
        rm -f "$dest"
        cp -p "$src" "$dest"
        echo "  [copy] $rel"
    fi
}

echo "Installing mympv configs to: $TARGET_DIR"
mkdir -p "$TARGET_DIR/scripts" "$TARGET_DIR/script-opts"

install_item "$SCRIPT_DIR/mpv.conf" "mpv.conf"
install_item "$SCRIPT_DIR/input.conf" "input.conf"

shopt -s nullglob
for file in "$SCRIPT_DIR/scripts"/*; do
    [[ -f "$file" ]] || continue
    install_item "$file" "scripts/$(basename "$file")"
done

for file in "$SCRIPT_DIR/script-opts"/*; do
    [[ -f "$file" ]] || continue
    install_item "$file" "script-opts/$(basename "$file")"
done
shopt -u nullglob

echo ""
if [[ "$BACKED_UP" == true ]]; then
    echo "Existing files were backed up to: $BACKUP_DIR"
fi
echo "Done! mympv configs have been installed."

if ! command -v mpv >/dev/null 2>&1; then
    echo ""
    echo "Note: 'mpv' was not found in your PATH."
    echo "Install mpv from https://mpv.io/installation/ or your distribution's package manager."
fi
