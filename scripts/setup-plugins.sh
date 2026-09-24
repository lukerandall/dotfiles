#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
use_homebrew
need fish
[[ $HOME/.config/fish -ef $DOTFILES_ROOT/fish ]] || fail 'Run the links stage before installing plugins.'
[[ -z ${XDG_CONFIG_HOME:-} || $XDG_CONFIG_HOME == "$HOME/.config" ]] || fail 'This manifest uses ~/.config; unset a conflicting XDG_CONFIG_HOME.'
# Keep the declaration intact: Fisher rewrites fish_plugins, including on failure.
workspace=$(mktemp -d)
cp "$DOTFILES_ROOT/fish/fish_plugins" "$workspace/fish_plugins"
restore_manifest() {
    if ! cmp -s "$workspace/fish_plugins" "$DOTFILES_ROOT/fish/fish_plugins"; then
        cp "$workspace/fish_plugins" "$DOTFILES_ROOT/fish/fish_plugins"
    fi
    rm -rf -- "$workspace"
}
trap restore_manifest EXIT
manager=$HOME/.config/fish/functions/fisher.fish
if [[ ! -f $manager ]]; then
    need curl
    manager=$workspace/fisher.fish
    curl --fail --silent --show-error --location \
        https://raw.githubusercontent.com/jorgebucaran/fisher/a6bf0e5b9e356d57d666bc6def114f16f1e5e209/functions/fisher.fish -o "$manager"
fi
# Fish, not Bash, expands the variables in this program.
# shellcheck disable=SC2016
DOTFILES_BOOTSTRAP=1 fish -c '
    source "$argv[1]"; or exit 1
    set wanted (string match -rv "^\\s*(#|\$)" < "$argv[2]")
    function reconciled --argument-names declaration
        set wanted (string match -rv "^\\s*(#|\$)" < "$declaration")
        set installed (fisher list)
        test (count $wanted) = (count $installed); or return 1
        for plugin in $wanted
            contains -- $plugin $installed; or return 1
            set key _fisher_(string escape --style=var -- $plugin)_files
            set -q $key; or return 1
            for file in $$key
                test -e (string replace -- "~" "$HOME" "$file"); or return 1
            end
        end
        return 0
    end
    if not reconciled "$argv[2]"
        fisher update; or exit 1
        reconciled "$argv[2]"; or begin
            echo "Fisher did not restore the declared plugins. Check download errors or file conflicts." >&2
            exit 1
        end
    end
' "$manager" "$workspace/fish_plugins"
# The tracked lockfile defines the Neovim revisions to restore, not update.
need nvim
[[ $HOME/.config/nvim -ef $DOTFILES_ROOT/nvim ]] || fail 'Run the links stage before restoring Neovim plugins.'
nvim --headless '+Lazy! restore' +qa
