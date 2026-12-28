#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
use_homebrew
need mise
[[ $HOME/.config/mise/config.toml -ef $DOTFILES_ROOT/mise/config.toml ]] || fail 'Run the links stage before installing runtimes.'
# Run outside the checkout so a repository-local config cannot override globals.
cd -- "$HOME"
mise install
