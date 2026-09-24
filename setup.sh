#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/scripts/common.sh"
usage() {
    cat <<'HELP'
Usage: ./setup.sh [--dry-run] STAGE...
Stages: homebrew packages links runtimes plugins shell macos
Use "all" to run every stage in that order. No arguments shows this help.
Stages can also be run individually. Existing packages are not upgraded.
Dry-run describes stages and validates links without changing anything.
HELP
}
dry_run=false
if [[ ${1:-} == --dry-run ]]; then
    dry_run=true
    shift
fi
if [[ $# == 0 || ${1:-} == --help ]]; then
    usage
    exit 0
fi
if [[ $1 == all ]]; then
    [[ $# == 1 ]] || fail 'Use all by itself.'
    set -- homebrew packages links runtimes plugins shell macos
fi
# Reject invalid input before starting any stage.
for stage in "$@"; do
    case $stage in homebrew | packages | links | runtimes | plugins | shell | macos) ;; *) fail "Unknown stage: $stage" ;; esac
done
for stage in "$@"; do
    printf '\n==> %s\n' "$stage"
    case $stage in
        links) command_path=$DOTFILES_ROOT/link-dotfiles.sh ;;
        shell) command_path=$DOTFILES_ROOT/setup-shell.sh ;;
        macos) command_path=$DOTFILES_ROOT/settings.sh ;;
        *) command_path=$DOTFILES_ROOT/scripts/setup-$stage.sh ;;
    esac
    if [[ $dry_run == true ]]; then
        if [[ $stage == links ]]; then
            bash "$command_path" --dry-run
        else printf 'Would run: %s\n' "$command_path"; fi
    else
        bash "$command_path"
    fi
done
