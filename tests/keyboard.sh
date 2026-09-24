#!/usr/bin/env bash
set -euo pipefail
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
fixture=$(mktemp -d)
trap 'rm -rf -- "$fixture"' EXIT
mkdir -p "$fixture/bin"
export KEYBOARD_PREFS="$fixture/preferences" KEYBOARD_OUTPUT="$fixture/output"
printf '%s\n' '{"com.apple.keyboard.modifiermapping.1-2-0":[{"HIDKeyboardModifierMappingSrc":30064771129,"HIDKeyboardModifierMappingDst":30064771300},{"HIDKeyboardModifierMappingSrc":30064771298,"HIDKeyboardModifierMappingDst":30064771299}]}' >"$KEYBOARD_PREFS"
cat >"$fixture/bin/defaults" <<'MOCK'
#!/bin/bash
set -eu
case $2 in
    export) cat "$KEYBOARD_PREFS" ;;
    write) printf '%s' "$5" | /usr/bin/plutil -convert json -o "$KEYBOARD_OUTPUT" -- - ;;
    *) exit 1 ;;
esac
MOCK
printf '#!/bin/sh\necho Darwin\n' >"$fixture/bin/uname"
printf '#!/bin/sh\nprintf '\''{"VendorID":1,"ProductID":2}\\n{"VendorID":1,"ProductID":2}\\n'\''\n' >"$fixture/bin/hidutil"
chmod +x "$fixture/bin/"*
run_setup() { PATH="$fixture/bin:$PATH" bash "$root/scripts/setup-keyboard.sh"; }
run_setup
jq -e 'length == 2 and .[0].HIDKeyboardModifierMappingSrc == 30064771298 and .[1].HIDKeyboardModifierMappingSrc == 30064771129 and .[1].HIDKeyboardModifierMappingDst == 30064771296' "$KEYBOARD_OUTPUT" >/dev/null
jq '{"com.apple.keyboard.modifiermapping.1-2-0": .}' "$KEYBOARD_OUTPUT" >"$KEYBOARD_PREFS"
cp "$KEYBOARD_OUTPUT" "$fixture/first"
run_setup
cmp "$fixture/first" "$KEYBOARD_OUTPUT"
echo 'PASS: Caps Lock remapping preserves other modifiers and is repeatable'
printf '<plist><dict>' >"$KEYBOARD_PREFS"
if run_setup 2>/dev/null; then exit 1; fi
cmp "$fixture/first" "$KEYBOARD_OUTPUT"
echo 'PASS: unreadable preferences fail without replacing mappings'
