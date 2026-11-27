# ~/.bash_profile: executed by bash(1) for login shells (macOS, Git Bash, Linux).
# Delegates to ~/.profile, which loads ~/.shell_env and (if interactive) ~/.bashrc.

if [ -r "$HOME/.profile" ]; then
    . "$HOME/.profile"
fi
