#!/bin/bash
# SPDX-License-Identifier: MIT
# Build the macOS helper binaries from their Swift sources. The binaries are
# build output (gitignored); they land next to the linked config, which is a
# real directory because install.sh stows with --no-folding.
# `install.sh --gui` runs this on macOS. A helper is only rebuilt when its source
# is newer than its output, so running it again is cheap and keeps wifi-ssid's
# Location Services permission.
#   aerospace/cheatsheet                alt-/ cheat sheet window
#   sketchybar/menubar/menubar-watch    moves the bar aside while the macOS menu bar is down
#   sketchybar/wifi-ssid/wifi-ssid.app  Wi-Fi network name for the wifi widget
set -euo pipefail

[ "$(uname)" = "Darwin" ] || { echo "macOS only" >&2; exit 1; }
# /usr/bin/swiftc exists even without the developer tools, so ask xcode-select
xcode-select -p >/dev/null 2>&1 || { echo "Swift compiler not found (xcode-select --install)" >&2; exit 1; }

CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"

# stale OUTPUT SOURCE...: true if OUTPUT is missing or older than any SOURCE
stale() {
  local out="$1" src
  shift
  [ -e "$out" ] || return 0
  for src in "$@"; do
    [ "$src" -nt "$out" ] && return 0
  done
  return 1
}

for tool in aerospace/cheatsheet sketchybar/menubar/menubar-watch; do
  if stale "$CONFIG/$tool" "$CONFIG/$tool.swift"; then
    swiftc -O "$CONFIG/$tool.swift" -o "$CONFIG/$tool"
    echo "built $tool"
  fi
done

# wifi-ssid is an .app bundle, not a bare binary: the Location Services
# permission it needs is tied to the bundle id in its Info.plist, and the
# ad-hoc signature gives TCC a stable identity (until the next rebuild).
# Signing is the last step, so the signature's age tells whether it is current.
wifi="$CONFIG/sketchybar/wifi-ssid"
app="$wifi/wifi-ssid.app"
if stale "$app/Contents/_CodeSignature/CodeResources" "$wifi/wifi-ssid.swift" "$wifi/Info.plist"; then
  mkdir -p "$app/Contents/MacOS"
  swiftc -O "$wifi/wifi-ssid.swift" -o "$app/Contents/MacOS/wifi-ssid"
  cp "$wifi/Info.plist" "$app/Contents/Info.plist"
  codesign --force --sign - "$app"
  echo "built wifi-ssid.app"
  echo "wifi-ssid needs Location Services once (and again after a rebuild):"
  echo "  open \"$app\"    then click Allow"
fi
