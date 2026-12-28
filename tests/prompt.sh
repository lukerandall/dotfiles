#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/home" "$fixture/plain" "$fixture/git-only"
export HOME=$fixture/home
export XDG_CONFIG_HOME=$HOME/.config
export STARSHIP_CONFIG=$root/starship.toml
# Fail if custom modules try to start another configured interactive shell.
cat >"$fixture/forbidden-shell" <<'MOCK'
#!/bin/sh
echo 'Prompt launched a configured shell' >&2
exit 99
MOCK
chmod +x "$fixture/forbidden-shell"
export STARSHIP_SHELL=$fixture/forbidden-shell
jj git init --colocate "$fixture/jj" >/dev/null 2>&1
# Copy only the Git backing store to exercise the ordinary Git fallback.
cp -R "$fixture/jj/.git" "$fixture/git-only/.git"
prompt_module() {
    (cd -- "$1" && starship module "$2" 2>"$fixture/errors")
    [[ ! -s $fixture/errors ]]
}
output=$(prompt_module "$fixture/jj" custom.jj)
[[ $output == *ȷȷ* ]]
[[ -z $(prompt_module "$fixture/jj" custom.git_branch) ]]
printf 'PASS: jj prompt renders without loading a configured shell or Git fallback\n'
[[ -z $(prompt_module "$fixture/plain" custom.jj) ]]
[[ -z $(prompt_module "$fixture/plain" custom.git_branch) ]]
printf 'PASS: non-repository prompt has no VCS output or errors\n'
[[ -z $(prompt_module "$fixture/git-only" custom.jj) ]]
output=$(prompt_module "$fixture/git-only" custom.git_branch)
[[ -n $output ]]
printf 'PASS: ordinary Git repositories retain the branch fallback\n'
