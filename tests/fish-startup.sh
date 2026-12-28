#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
fish_bin=$(command -v fish)
mkdir -p "$fixture/bin" "$fixture/home/.config/fish" "$fixture/home/.orbstack/shell" "$fixture/home/.op"
mkdir -p "$fixture/home/Code/argc-completions/completions/macos"
: >"$fixture/home/Code/argc-completions/completions/macos/example.sh"
printf 'set -gx LOCAL_LOADED yes\n' >"$fixture/home/.config/fish/local.fish"
printf 'set -gx ORB_LOADED yes\n' >"$fixture/home/.orbstack/shell/init2.fish"
printf 'set -gx OP_LOADED yes\n' >"$fixture/home/.op/plugins.sh"
for tool in mise atuin starship zoxide shade rustup fx acli jj argc; do
    cat >"$fixture/bin/$tool" <<'MOCK'
#!/bin/sh
printf '%s %s\n' "${0##*/}" "$*" >> "$CALLS"
printf '# mock initialization\n'
MOCK
    chmod +x "$fixture/bin/$tool"
done
: >"$fixture/calls"
# Prevent the config's real machine PATH additions from bypassing our mocks.
# shellcheck disable=SC2016
env -i HOME="$fixture/home" PATH="$fixture/bin:/usr/bin:/bin" CALLS="$fixture/calls" TERM=dumb \
    "$fish_bin" --no-config -c '
        function fish_add_path; end
        source "$argv[1]/fish/config.fish"
        test "$EDITOR" = nvim; or exit 1
        test "$LOCAL_LOADED" = yes; or exit 1
        test "$ORB_LOADED" = yes; or exit 1
        set -q OP_LOADED; and exit 1
        functions -q cat; and exit 1
        abbr --query nv; and exit 1
        exit 0
    ' "$root"
[[ $(cat "$fixture/calls") == 'mise activate fish --shims' ]]
printf 'PASS: noninteractive fish loads environment without UI integrations\n'

: >"$fixture/calls"
# shellcheck disable=SC2016
env -i HOME="$fixture/home" PATH="$fixture/bin:/usr/bin:/bin" CALLS="$fixture/calls" TERM=dumb \
    "$fish_bin" --no-config --interactive -c '
        function fish_add_path; end
        source "$argv[1]/fish/config.fish"
        test "$OP_LOADED" = yes; or exit 1
        functions -q cat; or exit 1
        abbr --query nv; or exit 1
        test "$ARGC_COMPLETIONS_ROOT" = "$HOME/Code/argc-completions"; or exit 1
    ' "$root"
for tool in mise atuin starship zoxide shade argc; do
    rg -q "^$tool " "$fixture/calls"
done
if rg -q '^(rustup|fx|acli|jj) ' "$fixture/calls"; then
    echo 'Completion generators ran at startup' >&2
    exit 1
fi
printf 'PASS: interactive fish retains integrations and defers completion generators\n'

: >"$fixture/calls"
# shellcheck disable=SC2016
env -i HOME="$fixture/home" PATH="$fixture/bin:/usr/bin:/bin" CALLS="$fixture/calls" TERM=dumb \
    "$fish_bin" --no-config -c '
        set -p fish_complete_path "$argv[1]/fish/completions"
        for tool in rustup fx acli jj
            complete -C "$tool " >/dev/null
        end
    ' "$root"
for tool in rustup fx acli jj; do
    rg -q "^$tool " "$fixture/calls"
done
printf 'PASS: first completion request loads each deferred generator\n'
