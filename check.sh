#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/scripts/common.sh"
cd -- "$DOTFILES_ROOT"
need shellcheck
need shfmt
need fish
need zsh
need starship
need jj
zsh -n zshrc
bash_files=(./*.sh scripts/*.sh tests/*.sh)
shellcheck --external-sources --source-path=SCRIPTDIR --source-path=. "${bash_files[@]}"
shfmt -d -i 4 -ci "${bash_files[@]}"
# Check only authored fish code, not downloaded plugins or generated completions.
fish_files=(fish/conf.d/mise-activate.fish fish/completions/{rustup,jj,fx,acli}.fish fish/config.fish fish/functions/jj.fish fish/functions/take.fish bin/jjpr)
for file in "${fish_files[@]}"; do fish --no-execute "$file"; done
fish_indent --check "${fish_files[@]}"
bash tests/run.sh
bash tests/fish-startup.sh
bash tests/prompt.sh

bash tests/doctor.sh

bash tests/keyboard.sh

bash tests/portable-config.sh
