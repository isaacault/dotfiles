#!/bin/bash
# SPDX-License-Identifier: MIT
# Install Alacritty.app from the pinned upstream release into /Applications.
# macOS only. Homebrew disabled the alacritty cask on 2026-09-01 because the
# app is not notarized, so this replaces `cask "alacritty"` in Brewfile.gui.
#   scripts/install-alacritty.sh [--force]    --force reinstalls over an existing app
#
# A file fetched with curl carries no quarantine flag, so Gatekeeper does not
# block the unsigned app; this trusts the alacritty/alacritty GitHub release.
# To bump: gh api repos/alacritty/alacritty/releases/latest --jq .tag_name
set -euo pipefail

VERSION="v0.17.0"
APP="/Applications/Alacritty.app"

force=0
for arg in "$@"; do
  case "$arg" in
    --force) force=1 ;;
    *) echo "usage: $0 [--force]" >&2; exit 2 ;;
  esac
done

[ "$(uname)" = "Darwin" ] || { echo "alacritty: macOS only here (Linux uses the distro package)" >&2; exit 0; }

if [ "$force" -eq 0 ] && [ -d "$APP" ]; then
  echo "Alacritty already installed ($APP); use --force to reinstall."
  exit 0
fi

tmp="$(mktemp -d)"
mnt="$tmp/mnt"
trap 'hdiutil detach -quiet "$mnt" 2>/dev/null || true; rm -rf "$tmp"' EXIT

curl -fsSL --retry 3 "https://github.com/alacritty/alacritty/releases/download/$VERSION/Alacritty-$VERSION.dmg" -o "$tmp/alacritty.dmg"
mkdir "$mnt"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$mnt" "$tmp/alacritty.dmg"
rm -rf "$APP"
ditto "$mnt/Alacritty.app" "$APP"

echo "Installed $APP ($VERSION)"
