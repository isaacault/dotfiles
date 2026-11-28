#!/bin/bash
# SPDX-License-Identifier: MIT
# macOS system settings the configs depend on but that live outside any file
# stow can link. Idempotent; run once per Mac:
#   scripts/macos-defaults.sh
#
# Screenshot shortcuts: aerospace binds cmd-shift-1..0 to "send window to
# workspace N" (the same chord as sway's $mod+Shift+N). macOS system shortcuts
# win over AeroSpace's, so cmd-shift-3/4/5 would take a screenshot instead.
# This turns off those three (System Settings > Keyboard > Keyboard Shortcuts >
# Screenshots). The ctrl-cmd-shift-3/4 "copy to clipboard" variants don't
# clash and are left as they are.
set -euo pipefail

[ "$(uname)" = "Darwin" ] || { echo "macOS only" >&2; exit 1; }

# disable_hotkey <id> <ascii> <keycode>: write the entry with enabled=false,
# keeping the default cmd-shift chord (modifier mask 1179648) as its value so
# re-ticking the box in System Settings restores the usual key.
disable_hotkey() {
  defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add "$1" "
    <dict>
      <key>enabled</key><false/>
      <key>value</key><dict>
        <key>parameters</key><array>
          <integer>$2</integer><integer>$3</integer><integer>1179648</integer>
        </array>
        <key>type</key><string>standard</string>
      </dict>
    </dict>"
}

disable_hotkey 28  51 20   # cmd-shift-3  save picture of screen as a file
disable_hotkey 30  52 21   # cmd-shift-4  save picture of selected area as a file
disable_hotkey 184 53 23   # cmd-shift-5  screenshot and recording options

# apply without logging out
/System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u

echo "screenshot shortcuts cmd-shift-3/4/5 disabled (aerospace uses them)"
