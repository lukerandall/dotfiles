#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/scripts/common.sh"
dry_run=false
case ${1:-} in
    '') ;;
    --dry-run)
        dry_run=true
        shift
        ;;
    *) fail 'Usage: link-dotfiles.sh [--dry-run]' ;;
esac
[[ $# == 0 ]] || fail 'Usage: link-dotfiles.sh [--dry-run]'
[[ -n ${HOME:-} && $HOME == /* ]] || fail 'HOME must be an absolute path.'

# Validate the entire manifest before creating anything.
conflicts=0
while IFS='|' read -r relative destination extra; do
    [[ -n $relative && $relative != \#* ]] || continue
    [[ -n $destination && -z $extra && $relative != /* && $destination != /* && /$relative/ != */../* && /$destination/ != */../* ]] || fail 'Invalid link manifest entry.'
    source_path=$DOTFILES_ROOT/$relative
    target=$HOME/$destination
    [[ -e $source_path ]] || fail "Missing source: $source_path"
    if [[ -L $target && $target -ef $source_path ]]; then
        continue
    fi
    if [[ -e $target || -L $target ]]; then
        printf 'Conflict: %s (expected link to %s)\n' "$target" "$source_path" >&2
        conflicts=1
    fi
    parent=$(dirname -- "$target")
    while [[ $parent != / ]]; do
        if [[ (-e $parent || -L $parent) && ! -d $parent ]]; then
            printf 'Conflict: parent is not a directory: %s\n' "$parent" >&2
            conflicts=1
            break
        fi
        parent=$(dirname -- "$parent")
    done
done <"$DOTFILES_ROOT/links.tsv"
[[ $conflicts == 0 ]] || fail 'Resolve or back up conflicts yourself, then rerun. No links were changed.'

while IFS='|' read -r relative destination _; do
    [[ -n $relative && $relative != \#* ]] || continue
    source_path=$DOTFILES_ROOT/$relative
    target=$HOME/$destination
    if [[ -L $target && $target -ef $source_path ]]; then
        printf 'OK: %s\n' "$target"
    else
        printf 'Link: %s -> %s\n' "$target" "$source_path"
        if [[ $dry_run == false ]]; then
            mkdir -p -- "$(dirname -- "$target")"
            ln -s -- "$source_path" "$target"
        fi
    fi
done <"$DOTFILES_ROOT/links.tsv"
