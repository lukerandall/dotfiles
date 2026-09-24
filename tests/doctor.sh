#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/repo/scripts" "$fixture/home/.config/fish/functions" "$fixture/bin"
cp "$root/doctor.sh" "$fixture/repo/"
cp "$root/scripts/common.sh" "$fixture/repo/scripts/"
printf 'sample|.sample\n' >"$fixture/repo/links.tsv"
touch "$fixture/repo/sample"
ln -s "$fixture/repo/sample" "$fixture/home/.sample"
touch "$fixture/home/.config/fish/functions/"{fisher,fzf_configure_bindings}.fish
for tool in brew fish jj gh mise nvim starship shade shellcheck shfmt; do
    printf '#!/bin/sh\nexit 0\n' >"$fixture/bin/$tool"
    chmod +x "$fixture/bin/$tool"
done
printf '#!/bin/sh\nprintf "Linux\\n"\n' >"$fixture/bin/uname"
chmod +x "$fixture/bin/uname"
run_doctor() { HOME="$fixture/home" PATH="$fixture/bin:/usr/bin:/bin" /bin/bash "$fixture/repo/doctor.sh"; }
run_doctor >"$fixture/output"
rg -q '^0 issue' "$fixture/output"
echo 'PASS: doctor accepts installed tools and valid links'
rm "$fixture/home/.sample"
if run_doctor >"$fixture/output"; then exit 1; fi
rg -q 'CHECK: link .sample' "$fixture/output"
[[ ! -e $fixture/home/.sample ]]
echo 'PASS: doctor reports missing links without repairing them'
printf '#!/bin/sh\necho missing-tool\n' >"$fixture/bin/mise"
if run_doctor >"$fixture/output"; then exit 1; fi
rg -q 'global mise tools are missing' "$fixture/output"
printf '#!/bin/sh\nexit 1\n' >"$fixture/bin/mise"
if run_doctor >"$fixture/output"; then exit 1; fi
rg -q 'could not inspect global mise tools' "$fixture/output"
echo 'PASS: doctor distinguishes missing tools from failed inspection'
