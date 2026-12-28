# The following lines were added by Docker Desktop to add commands to your PATH.
export PATH="$PATH:/Users/martin/.docker/bin"
# End of Docker Desktop section.

export PATH="$PATH:/Users/martin/.local/bin"

# ~/.profile: executed by the command interpreter for login shells.
# This file is not read by bash(1) if ~/.bash_profile or ~/.bash_login exists,
# so ~/.bash_profile sources this file to keep behavior consistent across
# WSL, Linux, macOS, and Git Bash on Windows.

# Load shared environment and PATH (POSIX sh compatible, no stdout output).
if [ -r "$HOME/.shell_env" ]; then
    . "$HOME/.shell_env"
fi

# If running interactive bash, include ~/.bashrc (after PATH/env are set).
if [ -n "${BASH_VERSION:-}" ]; then
    case $- in
        *i*)
            if [ -r "$HOME/.bashrc" ]; then
                . "$HOME/.bashrc"
            fi
            ;;
    esac
fi
. "$HOME/.cargo/env"
