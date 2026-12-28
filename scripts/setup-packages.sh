#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
macos_only
use_homebrew
HOMEBREW_NO_AUTO_UPDATE=1 brew bundle install --no-upgrade --file="$DOTFILES_ROOT/Brewfile"
