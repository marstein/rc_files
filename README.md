# rc_files

Cross-platform Bash RC files for **WSL**, **Linux**, **Git Bash (Windows)**, and **macOS**.

## Files

- `.shell_env` — POSIX `sh` environment and deduplicated `PATH` setup (toolchains, nvm default `node`, OS-specific paths, WSL-only AWS login cache).
- `.profile` — Login shell entry point (loads `.shell_env`, then `.bashrc` for interactive bash).
- `.bash_profile` — Login shell entry point for macOS and Git Bash (delegates to `.profile`).
- `.bashrc` — Interactive Bash config (completion, `nvm`/`fnm`, portable `ssh-agent`, `oh-my-posh`, Covalent portal helpers, Intelligent Terminal integration).
- `.bash_aliases` — Personal aliases.
- `.bash_logout` — Console clear on exit.
- `.emacs` — Portable Emacs config (packages, `casual-suite`, font fallback, SSM TRAMP, Windows-only TRAMP pipe overrides guarded by `system-type`).
- `.claude.omp.json` & `claude/` — Claude Code `settings.json` (with `oh-my-posh claude` statusline) and `CLAUDE.md`.
- `.antigravity.omp.json` & `antigravity-cli/` — Antigravity CLI (`agy`) `settings.json` (with `oh-my-posh antigravity` statusline).
- `codex/` — Codex CLI `config.toml` and `AGENTS.md`. (Codex manages its footer natively via `[tui] status_line` / `/statusline`, as Oh My Posh does not provide a `codex` subcommand.)
- `powershell/Microsoft.PowerShell_profile.ps1` — PowerShell `$PROFILE` (`oh-my-posh`, Covalent portal helpers, `dbstage`/`dbprod`, Chocolatey completion, Intelligent Terminal integration, and missing-tool warnings).
- `backup.sh` — Archives existing dotfiles and configs (`~/.bashrc*`, `~/.profile*`, `~/dotfiles`, `~/.ssh`, `~/.gitconfig`, `~/.emacs*`, and Claude/Agy/Codex configs) into a `600`-permission `.tar.gz` (default, preserves permissions/symlinks) or `.zip` before cleaning up.
- `install.sh` — Safe installer for WSL/Linux/macOS/Git Bash with `--dry-run`, `--check`, timestamped backups, and OS-specific install warnings if `oh-my-posh` or `emacs` is missing.
- `install.ps1` — Windows/PowerShell installer (supports `-WhatIf` and `-CheckOnly`) for `$PROFILE`, `.emacs`, and Claude/Agy/Codex configs.

## Backup Existing Configs

Before cleaning up `~/dotfiles` or old `.bak` files:

```sh
./backup.sh --dry-run
./backup.sh          # creates ~/dotfiles-backup-YYYYMMDD-HHMMSS.tar.gz (mode 600)
./backup.sh --zip    # creates a .zip archive instead
```

> **Note:** Backups include `~/.ssh` and are ignored by `.gitignore` — do not commit them to git.

## Install

```sh
./install.sh --dry-run
./install.sh
```

On Git Bash (Windows), `install.sh` falls back to copying if native symlinks are not enabled.

## Note for WSL IDE / Plugin Hosts (e.g., Antigravity `swarm`)

GUI/IDE hosts launched directly from Windows via WSL `/init` do not run a login or interactive shell, so `~/.profile` and `~/.bashrc` are bypassed. To make `node` available to those processes, symlink your default `nvm` binaries into `/usr/local/bin`:

```sh
sudo ln -sf "$HOME/.nvm/versions/node/v20.20.2/bin/node" /usr/local/bin/node
sudo ln -sf "$HOME/.nvm/versions/node/v20.20.2/bin/npm"  /usr/local/bin/npm
sudo ln -sf "$HOME/.nvm/versions/node/v20.20.2/bin/npx"  /usr/local/bin/npx
```
