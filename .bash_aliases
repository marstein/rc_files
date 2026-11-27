# ~/.bash_aliases: interactive shell aliases.

if [ -x "$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox" ]; then
    jetbrains-toolbox() {
        "$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox" &
    }
fi
