#!/usr/bin/env bash
# Persist the native modifier preference for keyboards connected during setup.
set -euo pipefail
# shellcheck source=common.sh
source "$(dirname -- "${BASH_SOURCE[0]}")/common.sh"
macos_only
need jq
need hidutil
need plutil
keyboards=$(hidutil list --ndjson --matching keyboard | jq -rs '
    map(select((.VendorID | type) == "number" and (.ProductID | type) == "number"))
    | unique_by([.VendorID, .ProductID])[]
    | "\(.VendorID)-\(.ProductID)-0"')
[[ -n $keyboards ]] || fail 'No connected keyboards detected; no modifier preferences changed.'
# Read the domain once: an unreadable domain must not look like an absent mapping.
snapshot=$(mktemp)
trap 'rm -f -- "$snapshot"' EXIT
defaults -currentHost export NSGlobalDomain - | plutil -convert xml1 -o "$snapshot" -- -
while IFS= read -r keyboard; do
    key="com.apple.keyboard.modifiermapping.$keyboard"
    if existing=$(/usr/libexec/PlistBuddy -x -c "Print :$key" "$snapshot" 2>/dev/null); then
        preferences=$(plutil -convert json -o - -- - <<<"$existing")
    else
        preferences='[]'
    fi
    mappings=$(jq -ce '
        .
        | if type != "array" then error("Modifier mapping is not an array") else . end
        | map(select((.HIDKeyboardModifierMappingSrc | tonumber) != 30064771129
                     and (.HIDKeyboardModifierMappingSrc | tonumber) != 0))
        + [{HIDKeyboardModifierMappingSrc: 30064771129,
            HIDKeyboardModifierMappingDst: 30064771296}]
    ' <<<"$preferences")
    plist=$(plutil -convert xml1 -o - -- - <<<"$mappings")
    defaults -currentHost write NSGlobalDomain "$key" "$plist"
done <<<"$keyboards"
printf 'Caps Lock → Control saved for connected keyboards. Log out and back in to apply.\n'
