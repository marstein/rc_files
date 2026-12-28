# ~/.bashrc: executed by bash(1) for interactive non-login shells
# (and sourced by ~/.profile for interactive login shells).

# Ensure environment & PATH are loaded even in non-login shells.
if [ -r "$HOME/.shell_env" ]; then
    . "$HOME/.shell_env"
fi

# If not running interactively, don't do anything else.
case $- in
    *i*) ;;
      *) return;;
esac

# If the terminal is "dumb" (used by Emacs TRAMP and Emacs M-x shell/comint):
# - For TRAMP (and other non-comint dumb terminals), keep a bare '$ ' prompt
#   and exit early so TRAMP prompt detection never hangs.
# - For Emacs M-x shell (INSIDE_EMACS contains "comint"), continue loading
#   .bashrc and set a plain git-aware PS1 below instead of oh-my-posh.
if [ "${TERM:-}" = "dumb" ]; then
    case "${INSIDE_EMACS:-}" in
        *comint*) ;;
        *)
            PS1='$ '
            return
            ;;
    esac
fi

# --- History & shell options ----------------------------------------------
HISTCONTROL=ignoreboth
shopt -s histappend
HISTSIZE=5000
HISTFILESIZE=10000
shopt -s checkwinsize
# shopt -s globstar

# Make less more friendly for non-text input files (Linux/WSL).
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

# Identify chroot in prompt if present (Debian/Ubuntu).
if [ -z "${debian_chroot:-}" ] && [ -r /etc/debian_chroot ]; then
    debian_chroot=$(cat /etc/debian_chroot)
fi

# --- Colors & basic aliases -----------------------------------------------
case "${TERM:-}" in
    xterm-color|*-256color) color_prompt=yes ;;
esac

if command -v dircolors >/dev/null 2>&1; then
    if [ -r "$HOME/.dircolors" ]; then
        eval "$(dircolors -b "$HOME/.dircolors")"
    else
        eval "$(dircolors -b)"
    fi
    alias ls='ls --color=auto'
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
elif [ "${_SHELL_OS:-}" = "macos" ]; then
    export CLICOLOR=1
    alias ls='ls -G'
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

alias ll='ls -alFh'
alias la='ls -A'
alias l='ls -CF'

if command -v notify-send >/dev/null 2>&1; then
    alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(history|tail -n1|sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'
fi

if [ -r "$HOME/.bash_aliases" ]; then
    . "$HOME/.bash_aliases"
fi

# --- Programmable bash completion -----------------------------------------
if ! shopt -oq posix; then
    if [ -r /usr/share/bash-completion/bash_completion ]; then
        . /usr/share/bash-completion/bash_completion
    elif [ -r /etc/bash_completion ]; then
        . /etc/bash_completion
    elif [ -n "${HOMEBREW_PREFIX:-}" ] && [ -r "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh" ]; then
        . "$HOMEBREW_PREFIX/etc/profile.d/bash_completion.sh"
    elif [ -r /usr/local/etc/profile.d/bash_completion.sh ]; then
        . /usr/local/etc/profile.d/bash_completion.sh
    elif [ -r /mingw64/share/bash-completion/bash_completion ]; then
        . /mingw64/share/bash-completion/bash_completion
    fi
fi

# --- Node.js version manager (interactive features & completion) ----------
export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
if [ -s "$NVM_DIR/nvm.sh" ]; then
    . "$NVM_DIR/nvm.sh"
    [ -s "$NVM_DIR/bash_completion" ] && . "$NVM_DIR/bash_completion"
elif command -v fnm >/dev/null 2>&1; then
    eval "$(fnm env --shell bash)"
fi

# --- WSL D-Bus helper -----------------------------------------------------
if [ "${_SHELL_OS:-}" = "wsl" ]; then
    start-dbus() {
        sudo service dbus restart
        export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:=/run/user/$(id -u)}"
        if [ ! -d "$XDG_RUNTIME_DIR" ]; then
            sudo mkdir -p "$XDG_RUNTIME_DIR"
            sudo chmod 700 "$XDG_RUNTIME_DIR"
            sudo chown "$(id -un):$(id -gn)" "$XDG_RUNTIME_DIR"
        fi
        if [ -d /mnt/wslg/runtime-dir ]; then
            sudo chmod 700 /mnt/wslg/runtime-dir
            sudo chown "$(id -un):$(id -gn)" /mnt/wslg/runtime-dir
        fi
        export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
        dbus-daemon --session --address="$DBUS_SESSION_BUS_ADDRESS" --nofork --nopidfile --syslog-only &
    }
fi

# --- SSH agent ------------------------------------------------------------
# Skip on macOS (managed by launchd) and reuse any already-working agent socket.
if [ "${_SHELL_OS:-}" != "macos" ]; then
    _ssh_agent_usable() {
        [ -n "${SSH_AUTH_SOCK:-}" ] || return 1
        ssh-add -l >/dev/null 2>&1
        [ "$?" -ne 2 ]
    }

    if ! _ssh_agent_usable; then
        SSH_ENV="$HOME/.ssh/agent-environment"
        if [ -f "$SSH_ENV" ]; then
            . "$SSH_ENV" >/dev/null
        fi
        if ! _ssh_agent_usable; then
            echo "Initializing new SSH agent..."
            mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
            rm -f "$SSH_ENV"
            (umask 077 && ssh-agent | sed 's/^echo/#echo/' > "$SSH_ENV")
            . "$SSH_ENV" >/dev/null
            [ -t 0 ] && ssh-add
        fi
    fi
    unset -f _ssh_agent_usable
fi

# --- Covalent portal & AWS SSM helpers ------------------------------------
export CM_REGION="${CM_REGION:-us-west-1}"
export CM_ENV="${CM_ENV:-stage}"

# Git Bash only: stop MSYS rewriting /cm-portal/... into a Windows path
case "${_SHELL_OS:-$(uname -s)}" in
    gitbash|MINGW*|MSYS*) export MSYS_NO_PATHCONV=1 ;;
esac

cmenv()  { [ -n "${1:-}" ] && export CM_ENV="$1"; echo "CM_ENV=$CM_ENV  CM_REGION=$CM_REGION"; }
_cmclu() { echo "cm-portal-$CM_ENV"; }
_cmgrp() { echo "/cm-portal/$CM_ENV"; }

# service name -> container name; they deliberately differ
_cmcon() {
    case "$1" in
        dp-backend) echo dp-api ;;
        dl-backend) echo dl-api ;;
        quote-backend) echo quote-api ;;
        *) echo "$1" ;;
    esac
}

cmstatus() {
    aws ecs describe-services --region "$CM_REGION" --cluster "$(_cmclu)" \
        --services dp-backend dl-backend quote-backend covalent-web dp-services \
        --query 'services[].{svc:serviceName,desired:desiredCount,running:runningCount,rollout:deployments[0].rolloutState}' \
        --output table
}

cmtask() {
    aws ecs list-tasks --region "$CM_REGION" --cluster "$(_cmclu)" \
        --service-name "${1:?service}" --desired-status RUNNING \
        --query 'taskArns[0]' --output text
}

cmimage() {
    local td
    td=$(aws ecs describe-services --region "$CM_REGION" --cluster "$(_cmclu)" \
        --services "${1:?service}" --query 'services[0].taskDefinition' --output text) || return 1
    aws ecs describe-task-definition --region "$CM_REGION" --task-definition "$td" \
        --query 'taskDefinition.containerDefinitions[].image' --output text
}

cmsh() {
    local svc="${1:?service}" con="${2:-$(_cmcon "$1")}" task
    task=$(cmtask "$svc") || return 1
    [ "$task" = "None" ] && { echo "no running task for $svc in $CM_ENV" >&2; return 1; }
    aws ecs execute-command --region "$CM_REGION" --cluster "$(_cmclu)" \
        --task "$task" --container "$con" --interactive --command "/bin/sh"
}

cmhealth() {
    local h code
    for h in "portalapi:/health" "dlapi:/health" "customer:/api/health"; do
        code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 \
            "https://${h%%:*}.${CM_ENV}.covalent.com${h#*:}")
        printf '%-10s %s\n' "${h%%:*}" "$code"
    done
}

cmlog()    { aws logs tail "$(_cmgrp)" --region "$CM_REGION" --format short --since "${1:-15m}"; }
cmfollow() { aws logs tail "$(_cmgrp)" --region "$CM_REGION" --format short --follow; }

cmlogs() {
    aws logs tail "$(_cmgrp)" --region "$CM_REGION" --format short \
        --since "${2:-15m}" --log-stream-name-prefix "ecs/${1:?container, e.g. dp-api}"
}
cmtail() {
    aws logs tail "$(_cmgrp)" --region "$CM_REGION" --format short --follow \
        --log-stream-name-prefix "ecs/${1:?container, e.g. dp-api}"
}
cmerr() {
    aws logs tail "$(_cmgrp)" --region "$CM_REGION" --format short \
        --since "${1:-1h}" --filter-pattern '?Fatal ?Error ?Exception'
}
cmgrep() {
    aws logs tail "$(_cmgrp)" --region "$CM_REGION" --format short \
        --since "${2:-1h}" --filter-pattern "${1:?pattern}"
}

_cmdbp()     { case "$CM_ENV" in prod) echo dp_db ;; *) echo "dp_db_$CM_ENV" ;; esac; }
cmbak()      { aws s3 ls "s3://portaldb-backups/$(_cmdbp)/" --human-readable | tail -"${1:-10}"; }
cmbakgraph() { aws s3 ls s3://cm-portal-iac-deploy-staging/neo4j/backups/ --human-readable \
                   | grep "${CM_ENV}_neo4j_" | tail -"${1:-10}"; }
cmbakseed()  { aws s3 ls s3://cm-portal-iac-deploy-staging/neo4j/seed/ --human-readable; }

cmneo4jid() {
    aws ec2 describe-instances --region "$CM_REGION" \
        --filters "Name=tag:Name,Values=cm-portal-${CM_ENV}-neo4j" \
                  "Name=instance-state-name,Values=running" \
        --query 'Reservations[].Instances[].InstanceId' --output text
}
cmneo4j() { aws ssm start-session --region "$CM_REGION" --target "$(cmneo4jid)"; }

dbstage() {
    aws ssm start-session \
        --target i-09fd9c7669176b9c4 \
        --document-name AWS-StartPortForwardingSessionToRemoteHost \
        --parameters "host=portal-db-stage-std.cyzwznq8vobl.us-west-1.rds.amazonaws.com,portNumber=1433,localPortNumber=14330"
}

dbprod() {
    aws ssm start-session \
        --target i-09fd9c7669176b9c4 \
        --document-name AWS-StartPortForwardingSessionToRemoteHost \
        --parameters "host=portal-db-std.cyzwznq8vobl.us-west-1.rds.amazonaws.com,portNumber=1433,localPortNumber=14331"
}

ec2portal() {
    aws ssm start-session --target i-02a038e443ab1844c
}

cm-docker() {
    local iid
    iid=$(aws ec2 describe-instances --region us-west-1 \
        --filters "Name=tag:Name,Values=cm-portal-${1:?env}-docker-host" \
                  "Name=instance-state-name,Values=running" \
        --query 'Reservations[0].Instances[0].InstanceId' --output text) || return 1
    aws ssm start-session --region us-west-1 --target "$iid"
}

# --- Tool checks & install hints --------------------------------------------
_print_install_hint() {
    local tool="$1" os="${_SHELL_OS:-}"
    if [ -z "$os" ]; then
        case "$(uname -s 2>/dev/null)" in
            Darwin) os="macos" ;;
            MINGW*|MSYS*|CYGWIN*) os="gitbash" ;;
            Linux)
                if [ -n "${WSL_DISTRO_NAME:-}" ] || grep -qi microsoft /proc/version 2>/dev/null; then
                    os="wsl"
                else
                    os="linux"
                fi
                ;;
            *) os="unknown" ;;
        esac
    fi
    case "$tool:$os" in
        oh-my-posh:wsl|oh-my-posh:linux)
            echo "  Install: curl -s https://ohmyposh.dev/install.sh | bash -s -- -d ~/.local/bin" >&2
            ;;
        oh-my-posh:macos)
            echo "  Install: brew install jandedobbeleer/oh-my-posh/oh-my-posh" >&2
            ;;
        oh-my-posh:gitbash)
            echo "  Install: winget install JanDeDobbeleer.OhMyPosh -s winget" >&2
            ;;
        emacs:wsl|emacs:linux)
            echo "  Install: sudo apt-get update && sudo apt-get install -y emacs  (or emacs-nox)" >&2
            ;;
        emacs:macos)
            echo "  Install: brew install --cask emacs  (or brew install emacs)" >&2
            ;;
        emacs:gitbash)
            echo "  Install: winget install GNU.Emacs" >&2
            ;;
        *)
            echo "  See https://ohmyposh.dev or https://www.gnu.org/software/emacs/ for install instructions." >&2
            ;;
    esac
}

rc-check() {
    local missing=0
    if ! command -v oh-my-posh >/dev/null 2>&1; then
        echo "[warn] oh-my-posh is not installed (needed for bash prompt and claude/agy statusline)." >&2
        _print_install_hint oh-my-posh
        missing=1
    fi
    if ! command -v emacs >/dev/null 2>&1; then
        echo "[warn] emacs is not installed." >&2
        _print_install_hint emacs
        missing=1
    fi
    return "$missing"
}

# --- Prompt (oh-my-posh, or git-aware PS1 for Emacs M-x shell) -------------
if [ "${TERM:-}" = "dumb" ]; then
    _rc_git_branch() {
        command -v git >/dev/null 2>&1 || return 0
        local branch
        branch=$(git symbolic-ref --quiet --short HEAD 2>/dev/null \
            || git rev-parse --short HEAD 2>/dev/null) || return 0
        [ -n "$branch" ] && printf ' (%s)' "$branch"
    }
    PS1='\[\033[01;32m\]\u@\h\[\033[00m\]:\[\033[01;34m\]\w\[\033[01;33m\]$(_rc_git_branch)\[\033[00m\]\$ '
elif command -v oh-my-posh >/dev/null 2>&1; then
    if [ -r "$HOME/.config/oh-my-posh/catppuccin.omp.json" ]; then
        _omp_cfg="$HOME/.config/oh-my-posh/catppuccin.omp.json"
    elif [ -n "${POSH_THEMES_PATH:-}" ] && [ -r "$POSH_THEMES_PATH/catppuccin.omp.json" ]; then
        _omp_cfg="$POSH_THEMES_PATH/catppuccin.omp.json"
    else
        _omp_cfg="https://raw.githubusercontent.com/JanDeDobbeleer/oh-my-posh/main/themes/catppuccin.omp.json"
    fi
    eval "$(oh-my-posh init bash --config "$_omp_cfg")"
    unset _omp_cfg
fi

# Warn in interactive shells if oh-my-posh or emacs is missing (with OS-specific instructions).
rc-check || true

# >>> intelligent-terminal shell-integration >>>
# Auto-generated by Intelligent Terminal. Do not edit between markers.
# Sources a versioned script under $HOME so this is machine-portable
# and a silent no-op when the script file is missing.
if [ -n "${BASH_VERSION:-}" ]; then
    __it_si="${HOME:-}/.intelligent-terminal/shell-integration_v3.sh"
    [ -f "$__it_si" ] && . "$__it_si"
    unset __it_si
fi
# <<< intelligent-terminal shell-integration <<<
. "$HOME/.cargo/env"




export NVM_DIR="$HOME/.nvm"
  [ -s "/opt/homebrew/opt/nvm/nvm.sh" ] && \. "/opt/homebrew/opt/nvm/nvm.sh"  # This loads nvm
  [ -s "/opt/homebrew/opt/nvm/etc/bash_completion.d/nvm" ] && \. "/opt/homebrew/opt/nvm/etc/bash_completion.d/nvm"  # This loads nvm bash_completion

