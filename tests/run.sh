#!/usr/bin/env bash
# All effects are confined to temporary fixtures; account and installer commands are mocked.
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
export TEST_ROOT=$fixture
export TEST_REPO=$root
export TEST_CALLS=$fixture/calls
export TEST_ACCOUNT=$fixture/account
export TEST_SHELLS=$fixture/shells
export HOME=$fixture/home
export XDG_CONFIG_HOME=$HOME/.config
mkdir -p "$HOME" "$fixture/mocks"
: >"$TEST_CALLS"
export PATH="$fixture/mocks:$PATH"
pass=0
ok() {
    printf 'PASS: %s\n' "$1"
    pass=$((pass + 1))
}
reject() { if "$@" >"$fixture/rejected.out" 2>&1; then
    printf 'Unexpected success: %s\n' "$*" >&2
    exit 1
fi; }

# Test from outside the checkout, with spaces in both the checkout and home paths.
repo=$fixture/repo\ with\ spaces
mkdir -p "$repo/scripts"
cp "$root/link-dotfiles.sh" "$root/links.tsv" "$repo/"
cp "$root/scripts/common.sh" "$repo/scripts/"
while IFS='|' read -r source _; do
    [[ -n $source && $source != \#* ]] || continue
    mkdir -p "$repo/$(dirname -- "$source")"
    if [[ -d $root/$source ]]; then mkdir -p "$repo/$source"; else : >"$repo/$source"; fi
done <"$root/links.tsv"
export HOME=$fixture/home\ with\ spaces
mkdir -p "$HOME"
cd -- "$fixture"
bash "$repo/link-dotfiles.sh" --dry-run >/dev/null
[[ ! -e $HOME/.config ]]
ok 'link dry-run makes no directories'
bash "$repo/link-dotfiles.sh" >/dev/null
bash "$repo/link-dotfiles.sh" >/dev/null
[[ -L $HOME/.local/bin/jjpr && ! -e $HOME/.tests && ! -e $HOME/.setup-shell.sh && ! -e $HOME/.zsh ]]
ok 'explicit links are repeatable, work from any directory, and handle spaces'
[[ $HOME/.claude/CLAUDE.md -ef $HOME/.codex/AGENTS.md ]]
[[ $HOME/.codex/AGENTS.md -ef $repo/agents/instructions.md ]]
ok 'Claude and Codex link to one shared instruction source'
rm "$HOME/.gitconfig"
printf 'keep me' >"$HOME/.gitconfig"
rm "$HOME/.ackrc"
reject bash "$repo/link-dotfiles.sh"
[[ $(cat "$HOME/.gitconfig") == 'keep me' && ! -e $HOME/.ackrc ]]
ok 'conflicts prevent all link writes and preserve existing files'
rm "$HOME/.gitconfig"
ln -s "$fixture/absent" "$HOME/.gitconfig"
reject bash "$repo/link-dotfiles.sh"
[[ -L $HOME/.gitconfig && ! -e $HOME/.ackrc ]]
ok 'dangling symlinks are conflicts'
rm "$HOME/.gitconfig"
rm "$HOME/.local/bin/jjpr"
rmdir "$HOME/.local/bin"
: >"$HOME/.local/bin"
reject bash "$repo/link-dotfiles.sh"
[[ ! -e $HOME/.ackrc ]]
ok 'a non-directory parent prevents partial linking'

export HOME=$fixture/home
export XDG_CONFIG_HOME=$HOME/.config
cat >"$fixture/mocks/sudo" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'sudo\n' >> "$TEST_CALLS"
[[ ${TEST_SUDO_FAIL:-0} == 0 ]] || exit 1
exec "$@"
MOCK
cat >"$fixture/mocks/dscl" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'UserShell: %s\n' "$(cat "$TEST_ACCOUNT")"
MOCK
cat >"$fixture/mocks/chsh" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
printf 'chsh\n' >> "$TEST_CALLS"
[[ ${TEST_CHSH_FAIL:-0} == 0 ]] || exit 1
[[ ${TEST_CHSH_IGNORE:-0} == 0 ]] || exit 0
printf '%s' "$2" > "$TEST_ACCOUNT"
MOCK
chmod +x "$fixture/mocks/"*
: >"$fixture/versioned-fish"
chmod +x "$fixture/versioned-fish"
ln -s "$fixture/versioned-fish" "$fixture/fish"
sed -e "s|/opt/homebrew/bin/fish|$fixture/fish|g" -e "s|/etc/shells|$TEST_SHELLS|g" "$root/setup-shell.sh" >"$fixture/setup-shell.sh"
printf '/bin/zsh\n' >"$TEST_SHELLS"
printf '%s' "$fixture/versioned-fish" >"$TEST_ACCOUNT"
bash "$fixture/setup-shell.sh" >/dev/null
bash "$fixture/setup-shell.sh" >/dev/null
[[ $(cat "$TEST_ACCOUNT") == "$fixture/fish" && $(wc -l <"$TEST_SHELLS") -eq 2 && $(wc -l <"$TEST_CALLS") -eq 2 ]]
ok 'shell setup preserves the symlink and is idempotent'
printf '/bin/zsh' >"$TEST_ACCOUNT"
reject env TEST_CHSH_FAIL=1 bash "$fixture/setup-shell.sh"
reject env TEST_CHSH_IGNORE=1 bash "$fixture/setup-shell.sh"
ok 'shell setup propagates chsh failures and detects unsuccessful changes'
printf '/bin/zsh\n' >"$TEST_SHELLS"
reject env TEST_SUDO_FAIL=1 bash "$fixture/setup-shell.sh"
[[ $(wc -l <"$TEST_SHELLS") -eq 1 ]]
ok 'failed shell registration cannot proceed'
rm "$TEST_SHELLS"
reject bash "$fixture/setup-shell.sh"
rm "$fixture/fish"
reject bash "$fixture/setup-shell.sh"
ok 'missing shell list and fish executable fail safely'

reject bash "$root/setup.sh" links invalid-stage
[[ ! -e $HOME/.ackrc ]]
bash "$root/setup.sh" --dry-run all >"$fixture/dry-run"
[[ ! -e $HOME/.ackrc ]]
ok 'stage validation precedes effects and all-stage dry-run is read-only'
# Driver stage failures must prevent subsequent stages.
cp "$root/setup.sh" "$repo/setup.sh"
cat >"$repo/scripts/setup-packages.sh" <<'MOCK'
#!/usr/bin/env bash
exit 17
MOCK
cat >"$repo/scripts/setup-runtimes.sh" <<'MOCK'
#!/usr/bin/env bash
printf 'runtime\n' >> "$TEST_CALLS"
MOCK
: >"$TEST_CALLS"
reject bash "$repo/setup.sh" packages runtimes
[[ ! -s $TEST_CALLS ]]
ok 'failed stage stops the driver'

# Exercise external stages with recording commands, never the real package managers.
cat >"$fixture/mocks/uname" <<'MOCK'
#!/usr/bin/env bash
printf 'Darwin\n'
MOCK
cat >"$fixture/mocks/brew" <<'MOCK'
#!/usr/bin/env bash
printf 'brew:%s\n' "$*" >> "$TEST_CALLS"
MOCK
cat >"$fixture/mocks/mise" <<'MOCK'
#!/usr/bin/env bash
printf 'mise:%s:%s\n' "$PWD" "$*" >> "$TEST_CALLS"
MOCK
chmod +x "$fixture/mocks/"*
: >"$TEST_CALLS"
bash "$root/scripts/setup-homebrew.sh" >/dev/null
[[ ! -s $TEST_CALLS ]]
bash "$root/scripts/setup-packages.sh"
[[ $(cat "$TEST_CALLS") == "brew:bundle install --no-upgrade --file=$root/Brewfile" ]]
ok 'existing Homebrew is skipped and packages explicitly disable upgrades'
reject bash "$root/scripts/setup-runtimes.sh"
mkdir -p "$HOME/.config"
ln -s "$root/mise" "$HOME/.config/mise"
bash "$root/scripts/setup-runtimes.sh"
[[ $(tail -n 1 "$TEST_CALLS") == "mise:$HOME:install" ]]
ok 'runtime stage requires linked configuration and runs outside the repo'

# Run the real fish reconciliation program against a tiny stand-in for Fisher.
plugin_repo=$fixture/plugin-repo
mkdir -p "$plugin_repo/scripts" "$plugin_repo/fish/functions" "$plugin_repo/nvim"
cp "$root/scripts/common.sh" "$root/scripts/setup-plugins.sh" "$plugin_repo/scripts/"
printf 'example/plugin\n' >"$plugin_repo/fish/fish_plugins"
ln -s "$plugin_repo/fish" "$HOME/.config/fish"
ln -s "$plugin_repo/nvim" "$HOME/.config/nvim"
cat >"$plugin_repo/fish/functions/fisher.fish" <<'MOCK'
function fisher --argument-names action
    switch $action
        case list
            printf '%s\n' $_fisher_plugins | string match -r '.+'
        case update
            echo fisher-update >> "$TEST_CALLS"
            if set -q TEST_PLUGIN_FAIL
                echo rewritten > "$__fish_config_dir/fish_plugins"
                return 0
            end
            set -U _fisher_plugins example/plugin
            set -U _fisher_example_2F_plugin_files "$__fish_config_dir/functions/example.fish"
            echo '# fixture plugin' > "$__fish_config_dir/functions/example.fish"
    end
end
MOCK
cat >"$fixture/mocks/nvim" <<'MOCK'
#!/usr/bin/env bash
printf 'nvim:%s\n' "$*" >> "$TEST_CALLS"
MOCK
chmod +x "$fixture/mocks/nvim"
: >"$TEST_CALLS"
bash "$plugin_repo/scripts/setup-plugins.sh"
bash "$plugin_repo/scripts/setup-plugins.sh"
[[ $(rg -c '^fisher-update$' "$TEST_CALLS") == 1 ]]
[[ $(rg -c '^nvim:\+Lazy! restore \+qa$' "$TEST_CALLS") == 2 ]]
ok 'plugins reconcile once and editor restores rather than updates'
rm "$plugin_repo/fish/functions/example.fish"
bash "$plugin_repo/scripts/setup-plugins.sh"
[[ -f $plugin_repo/fish/functions/example.fish && $(rg -c '^fisher-update$' "$TEST_CALLS") == 2 ]]
ok 'missing installed plugin files trigger repair'
rm "$plugin_repo/fish/functions/example.fish"
: >"$TEST_CALLS"
reject env TEST_PLUGIN_FAIL=1 bash "$plugin_repo/scripts/setup-plugins.sh"
[[ $(cat "$plugin_repo/fish/fish_plugins") == example/plugin ]]
[[ $(cat "$TEST_CALLS") == fisher-update ]]
ok 'failed plugin reconciliation restores the manifest and stops before Neovim'

# A fallback shell must start with only the system PATH and a clean environment.
# Variables in this program are expanded by zsh.
# shellcheck disable=SC2016
env -i HOME="$HOME" ZDOTDIR="$HOME" PATH=/usr/bin:/bin TERM=dumb /bin/zsh -f -i -c '
    source "$1" || exit 1
    [[ ( $EDITOR == vi || $EDITOR == nvim ) && $PAGER == less && -n $PROMPT ]] || exit 1
    [[ $HISTFILE == "$HOME/.zsh_history" ]] || exit 1
    (( $+functions[compdef] )) || exit 1
    [[ ! -e "$HOME/.zinit" ]] || exit 1
' -- "$root/zshrc"
ok 'fallback zsh starts in a clean environment with built-in completion'

printf '\n%s test groups passed.\n' "$pass"
