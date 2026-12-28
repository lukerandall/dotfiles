#!/usr/bin/env bash
# Shared by Bash 3.2-compatible entrypoints (including macOS's system Bash).
set -euo pipefail
DOTFILES_ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
export DOTFILES_ROOT

fail() {
    printf 'Error: %s\n' "$*" >&2
    exit 1
}
need() { command -v "$1" >/dev/null 2>&1 || fail "Missing command: $1"; }
macos_only() { [[ $(uname -s) == Darwin ]] || fail 'This setup stage requires macOS.'; }

use_homebrew() {
    if ! command -v brew >/dev/null 2>&1; then
        if [[ -x /opt/homebrew/bin/brew ]]; then
            eval "$(/opt/homebrew/bin/brew shellenv)"
        elif [[ -x /usr/local/bin/brew ]]; then
            eval "$(/usr/local/bin/brew shellenv)"
        else
            fail 'Homebrew is missing; run ./setup.sh homebrew first.'
        fi
    fi
}
