#!/usr/bin/env bash
set -euo pipefail

# Keep Homebrew's stable symlink; resolving it would pin a fish version.
fish_shell=/opt/homebrew/bin/fish
if [ ! -x "$fish_shell" ]; then
    echo "Install fish with Homebrew before configuring the login shell." >&2
    exit 1
fi

if rg -qxF "$fish_shell" /etc/shells; then
    :
else
    status=$?
    if [ "$status" -ne 1 ]; then
        echo "Could not read /etc/shells." >&2
        exit "$status"
    fi
    printf '%s\n' "$fish_shell" | sudo tee -a /etc/shells >/dev/null
fi

account=$(id -un)
current_shell=$(dscl . -read "/Users/$account" UserShell)
if [ "$current_shell" != "UserShell: $fish_shell" ]; then
    chsh -s "$fish_shell"
fi

current_shell=$(dscl . -read "/Users/$account" UserShell)
if [ "$current_shell" != "UserShell: $fish_shell" ]; then
    echo "Login shell verification failed: $current_shell" >&2
    exit 1
fi
printf 'Login shell: %s\nOpen a new terminal session to use it.\n' "$fish_shell"
