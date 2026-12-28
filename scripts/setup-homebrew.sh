#!/usr/bin/env bash
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
macos_only
if command -v brew >/dev/null 2>&1 || [[ -x /opt/homebrew/bin/brew || -x /usr/local/bin/brew ]]; then
    printf 'Homebrew already installed.\n'
    exit 0
fi
need curl
installer=$(mktemp)
trap 'rm -f -- "$installer"' EXIT
curl --fail --silent --show-error --location https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh -o "$installer"
/bin/bash "$installer"
