#!/usr/bin/env sh
# Install rc_files into $HOME (and tool config dirs) via symlinks with
# timestamped backups. Works on WSL, Linux, macOS, and Git Bash on Windows
# (falls back to copying if Windows symlinks are not permitted).

set -eu

REPO_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
BACKUP_SUFFIX="bak.$(date +%Y%m%d-%H%M%S)"

# Source pairs: "<repo-relative>:<home-relative>"
MAPPINGS="
.shell_env:.shell_env
.profile:.profile
.bash_profile:.bash_profile
.bashrc:.bashrc
.bash_aliases:.bash_aliases
.bash_logout:.bash_logout
.emacs:.emacs
.claude.omp.json:.claude.omp.json
.antigravity.omp.json:.antigravity.omp.json
claude/settings.json:.claude/settings.json
claude/CLAUDE.md:.claude/CLAUDE.md
antigravity-cli/settings.json:.gemini/antigravity-cli/settings.json
codex/config.toml:.codex/config.toml
codex/AGENTS.md:.codex/AGENTS.md
"

dry_run=0
check_only=0

for arg in "$@"; do
    case "$arg" in
        -n|--dry-run) dry_run=1 ;;
        -c|--check)   check_only=1 ;;
        -h|--help)
            cat <<'EOF'
Usage: install.sh [OPTIONS]

Options:
  -n, --dry-run   Preview backups and symlinks without modifying files
  -c, --check     Only check for required/optional tools (oh-my-posh, emacs)
  -h, --help      Show this help message
EOF
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 2
            ;;
    esac
done

detect_os() {
    case "$(uname -s 2>/dev/null)" in
        Darwin) echo "macos" ;;
        MINGW*|MSYS*|CYGWIN*) echo "gitbash" ;;
        Linux)
            if [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; then
                echo "wsl"
            else
                echo "linux"
            fi
            ;;
        *) echo "unknown" ;;
    esac
}

check_tools() {
    # Load repo .shell_env temporarily if available so ~/bin and ~/.local/bin are checked.
    if [ -r "$REPO_DIR/.shell_env" ]; then
        _SHELL_ENV_LOADED=""
        . "$REPO_DIR/.shell_env"
    fi
    _os=${_SHELL_OS:-$(detect_os)}

    if ! command -v oh-my-posh >/dev/null 2>&1; then
        echo ""
        echo "WARNING: 'oh-my-posh' is not installed in PATH."
        echo "  Needed for: Bash prompt, Claude Code statusLine, and Antigravity CLI statusLine."
        case "$_os" in
            wsl|linux)
                echo "  Install (WSL/Linux):"
                echo "    curl -s https://ohmyposh.dev/install.sh | bash -s -- -d ~/.local/bin"
                ;;
            macos)
                echo "  Install (macOS):"
                echo "    brew install jandedobbeleer/oh-my-posh/oh-my-posh"
                ;;
            gitbash)
                echo "  Install (Windows / Git Bash):"
                echo "    winget install JanDeDobbeleer.OhMyPosh -s winget"
                ;;
            *)
                echo "  Install: https://ohmyposh.dev/docs/installation/linux"
                ;;
        esac
        echo "  Tip: Use a Nerd Font (e.g., CaskaydiaCove NF / MesloLGS NF) in your terminal for icons."
    fi

    if ! command -v emacs >/dev/null 2>&1; then
        echo ""
        echo "WARNING: 'emacs' is not installed in PATH."
        case "$_os" in
            wsl|linux)
                echo "  Install (WSL/Ubuntu/Debian):"
                echo "    sudo apt-get update && sudo apt-get install -y emacs   # or emacs-nox for terminal-only"
                ;;
            macos)
                echo "  Install (macOS):"
                echo "    brew install --cask emacs   # GUI + CLI (or: brew install emacs)"
                ;;
            gitbash)
                echo "  Install (Windows / Git Bash):"
                echo "    winget install GNU.Emacs"
                ;;
            *)
                echo "  Install: https://www.gnu.org/software/emacs/download.html"
                ;;
        esac
    fi
}

if [ "$check_only" -eq 1 ]; then
    check_tools
    exit 0
fi

for pair in $MAPPINGS; do
    src_rel=${pair%%:*}
    dst_rel=${pair#*:}
    src="$REPO_DIR/$src_rel"
    dst="$HOME/$dst_rel"

    if [ ! -e "$src" ]; then
        echo "Skipping missing $src"
        continue
    fi

    if [ -L "$dst" ] && [ "$(readlink "$dst" 2>/dev/null || true)" = "$src" ]; then
        echo "OK (already linked): $dst -> $src"
        continue
    fi

    if [ "$dry_run" -eq 1 ]; then
        [ -e "$dst" ] || [ -L "$dst" ] && echo "[dry-run] Would back up $dst -> $dst.$BACKUP_SUFFIX"
        echo "[dry-run] Would link $dst -> $src"
        continue
    fi

    mkdir -p "$(dirname -- "$dst")"

    if [ -e "$dst" ] || [ -L "$dst" ]; then
        mv "$dst" "$dst.$BACKUP_SUFFIX"
        echo "Backed up $dst -> $dst.$BACKUP_SUFFIX"
    fi

    if ln -s "$src" "$dst" 2>/dev/null; then
        echo "Linked $dst -> $src"
    else
        cp "$src" "$dst"
        echo "Copied $src -> $dst (symlinks unavailable on this filesystem)"
    fi
done

check_tools
