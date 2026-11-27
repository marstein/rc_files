#!/usr/bin/env sh
# Archive existing dotfiles and configs from $HOME into a compressed archive
# before symlinking rc_files or cleaning up ~/dotfiles and old *.bak files.
# Defaults to .tar.gz (preserves POSIX permissions & symlinks on WSL, Linux,
# macOS, and Git Bash). Use --zip for a .zip archive.

set -eu

usage() {
    cat <<'EOF'
Usage: backup.sh [OPTIONS]

Options:
  -o, --out PATH         Output archive path (default: ~/dotfiles-backup-YYYYMMDD-HHMMSS.tar.gz)
  -z, --zip              Create a .zip archive instead of .tar.gz
      --include-emacs-d  Include ~/.emacs.d (skipped by default because caches/packages can be large)
  -n, --dry-run          Print the files that would be archived without writing anything
  -h, --help             Show this help message
EOF
}

format="targz"
out=""
dry_run=0
include_emacs_d=0

while [ $# -gt 0 ]; do
    case "$1" in
        -o|--out)
            [ $# -ge 2 ] || { echo "Missing argument for $1" >&2; exit 2; }
            out="$2"
            shift 2
            ;;
        -z|--zip)
            format="zip"
            shift
            ;;
        --include-emacs-d)
            include_emacs_d=1
            shift
            ;;
        -n|--dry-run)
            dry_run=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

ts=$(date +%Y%m%d-%H%M%S)
if [ -z "$out" ]; then
    if [ "$format" = "zip" ]; then
        out="$HOME/dotfiles-backup-$ts.zip"
    else
        out="$HOME/dotfiles-backup-$ts.tar.gz"
    fi
fi

# Collect existing paths relative to $HOME (preserve symlinks; don't follow into /mnt/c).
items_file=$(mktemp)
trap 'rm -f "$items_file"' EXIT

add_glob() {
    pattern="$1"
    for p in $HOME/$pattern; do
        # Unmatched globs remain literal when nullglob is unavailable in POSIX sh.
        if [ -e "$p" ] || [ -L "$p" ]; then
            rel=${p#"$HOME/"}
            printf '%s\n' "$rel" >> "$items_file"
        fi
    done
}

add_glob ".shell_env"
add_glob ".profile"
add_glob ".profile~"
add_glob ".profile.bak*"
add_glob ".bash_profile"
add_glob ".bashrc"
add_glob ".bashrc~"
add_glob ".bashrc.bak*"
add_glob ".bash_aliases"
add_glob ".bash_logout"
add_glob ".bash_history"
add_glob ".gitconfig"
add_glob ".global-gitignore"
add_glob ".emacs"
add_glob ".emacs~"
add_glob ".emacs.OLD"
add_glob ".toprc"
add_glob ".claude.omp.json"
add_glob ".antigravity.omp.json"
add_glob ".claude/settings.json"
add_glob ".claude/CLAUDE.md"
add_glob ".gemini/antigravity-cli/settings.json"
add_glob ".codex/config.toml"
add_glob ".codex/AGENTS.md"
add_glob ".ssh"
add_glob "dotfiles"

if [ "$include_emacs_d" -eq 1 ]; then
    add_glob ".emacs.d"
fi

# Deduplicate while preserving order.
dedup_file=$(mktemp)
awk '!seen[$0]++' "$items_file" > "$dedup_file"
mv "$dedup_file" "$items_file"

if [ ! -s "$items_file" ]; then
    echo "No matching dotfiles found in $HOME."
    exit 0
fi

if [ "$dry_run" -eq 1 ]; then
    echo "[dry-run] Would create ($format): $out"
    echo "[dry-run] Entries (relative to $HOME):"
    sed 's/^/  /' "$items_file"
    [ "$include_emacs_d" -eq 0 ] && [ -d "$HOME/.emacs.d" ] && \
        echo "[dry-run] Note: ~/.emacs.d skipped (pass --include-emacs-d to include)"
    exit 0
fi

out_dir=$(dirname -- "$out")
mkdir -p "$out_dir"

if [ "$format" = "targz" ]; then
    # Use -T with newline-separated entries; exclude ephemeral ssh-agent state/sockets.
    (
        cd "$HOME"
        umask 077
        tar --exclude='.ssh/agent-environment' --exclude='.ssh/agent' -czf "$out" -T "$items_file"
    )
elif [ "$format" = "zip" ]; then
    if command -v zip >/dev/null 2>&1; then
        (
            cd "$HOME"
            umask 077
            # shellcheck disable=SC2046
            zip -ry -q "$out" $(cat "$items_file") -x '.ssh/agent-environment' '.ssh/agent/*'
        )
    elif command -v python3 >/dev/null 2>&1; then
        umask 077
        python3 - "$HOME" "$out" "$items_file" <<'PY'
import os, stat, sys, zipfile

home, out_path, list_path = sys.argv[1], sys.argv[2], sys.argv[3]
with open(list_path, "r", encoding="utf-8") as f:
    entries = [line.rstrip("\n") for line in f if line.strip()]

def add_path(zf, full, arc):
    st = os.lstat(full)
    if stat.S_ISLNK(st.st_mode):
        info = zipfile.ZipInfo(arc)
        info.create_system = 3
        info.external_attr = (0o120777 << 16)
        zf.writestr(info, os.readlink(full))
    elif stat.S_ISREG(st.st_mode):
        zf.write(full, arc)
    # Skip sockets, FIFOs, and device nodes.

with zipfile.ZipFile(out_path, "w", compression=zipfile.ZIP_DEFLATED) as zf:
    for rel in entries:
        full = os.path.join(home, rel)
        if os.path.islink(full) or not os.path.isdir(full):
            add_path(zf, full, rel)
        else:
            for root, dirs, files in os.walk(full, followlinks=False):
                dirs[:] = [d for d in dirs if not (rel == ".ssh" and d == "agent")]
                for name in files:
                    if rel == ".ssh" and name == "agent-environment":
                        continue
                    fp = os.path.join(root, name)
                    add_path(zf, fp, os.path.relpath(fp, home))
PY
    else
        echo "Neither 'zip' nor 'python3' is installed; omit --zip to use .tar.gz." >&2
        exit 1
    fi
fi

chmod 600 "$out" 2>/dev/null || true
echo "Backup created: $out"
echo "WARNING: This archive may contain private SSH keys (~/.ssh); keep it out of git."
