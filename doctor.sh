#!/usr/bin/env bash
# Read-only checks: no installation, authentication probes, or network requests.
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/scripts/common.sh"
[[ $# == 0 ]] || fail 'Usage: ./doctor.sh'
issues=0
ok() { printf 'OK: %s\n' "$*"; }
missing() {
    printf 'CHECK: %s\n' "$*"
    issues=$((issues + 1))
}
for tool in brew fish jj gh mise nvim starship shade shellcheck shfmt; do
    if command -v "$tool" >/dev/null 2>&1; then
        ok "$tool is on PATH"
    else
        missing "$tool is missing from PATH"
    fi
done
while IFS='|' read -r source destination; do
    [[ -z $source || $source == \#* ]] && continue
    if [[ -L $HOME/$destination && $HOME/$destination -ef $DOTFILES_ROOT/$source ]]; then
        ok "link $destination"
    else
        missing "link $destination; review ./link-dotfiles.sh --dry-run"
    fi
done <"$DOTFILES_ROOT/links.tsv"
if command -v mise >/dev/null 2>&1; then
    # Run outside a project so local tool declarations cannot change this check.
    if pending=$(cd "$HOME" && MISE_OFFLINE=1 mise ls --global --missing --no-header 2>/dev/null); then
        if [[ -z $pending ]]; then
            ok 'global mise tools are installed'
        else
            missing 'global mise tools are missing; review mise ls --global --missing'
        fi
    else
        missing 'could not inspect global mise tools'
    fi
fi
for plugin in fisher fzf_configure_bindings; do
    if [[ -f $HOME/.config/fish/functions/$plugin.fish ]]; then
        ok "fish plugin function $plugin"
    else
        missing "fish plugin function $plugin; review ./setup.sh plugins"
    fi
done
if [[ $(uname -s) == Darwin ]]; then
    fish_shell=/opt/homebrew/bin/fish
    if [[ -x $fish_shell ]] && rg -qxF "$fish_shell" /etc/shells; then
        ok 'stable fish path is registered'
    else
        missing 'stable fish path is missing or unregistered; run ./setup.sh shell'
    fi
    if current_shell=$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null) && [[ $current_shell == "UserShell: $fish_shell" ]]; then
        ok 'login shell uses the stable fish path'
    else
        missing 'login shell is not the stable fish path; run ./setup.sh shell'
    fi
fi
printf '\n%s issue(s). No changes made.\n' "$issues"
[[ $issues == 0 ]]
