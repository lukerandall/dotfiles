#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
# Use an isolated absolute Include: SSH expands ~ using the account home.
sed "s|~/.ssh/config.local|$fixture/config.local|" "$root/ssh/config" >"$fixture/config"
ssh -G -F "$fixture/config" example.invalid >"$fixture/effective" 2>/dev/null
rg -qx 'serveraliveinterval 60' "$fixture/effective"
rg -qx 'serveralivecountmax 3' "$fixture/effective"
cat >"$fixture/config.local" <<'LOCAL'
Host example.invalid
    ServerAliveInterval 120
    User fixture-user
LOCAL
ssh -G -F "$fixture/config" example.invalid >"$fixture/effective" 2>/dev/null
rg -qx 'serveraliveinterval 120' "$fixture/effective"
rg -qx 'user fixture-user' "$fixture/effective"
rg -qx 'serveralivecountmax 3' "$fixture/effective"
printf 'PASS: SSH works without local config and preserves local overrides\n'
