#!/bin/bash
# SPDX-License-Identifier: MIT
# The macOS side of clip-bridge: a launchd agent listening on
# ~/.local/state/clip-bridge/clip.sock that runs
# ~/.local/share/clip-bridge/serve for each connection (nothing runs between
# requests). SSH then forwards the socket to a remote host; see README.md.
#   scripts/clip-bridge-setup.sh            install or reinstall the agent
#   scripts/clip-bridge-setup.sh --remove   unload and delete it
set -euo pipefail

[ "$(uname)" = Darwin ] || { echo "macOS only: the remote side needs no setup" >&2; exit 1; }

LABEL=io.github.isaacault.clip-bridge
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
SOCK_DIR="$HOME/.local/state/clip-bridge"
SOCK="$SOCK_DIR/clip.sock"
SERVE="$HOME/.local/share/clip-bridge/serve"
DOMAIN="gui/$(id -u)"

case "${1:-}" in
  --remove)
    launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
    rm -f "$PLIST" "$SOCK"
    echo "clip-bridge removed"
    exit 0
    ;;
  "") ;;
  *) echo "usage: $0 [--remove]" >&2; exit 2 ;;
esac

[ -x "$SERVE" ] || { echo "$SERVE is missing: run ./install.sh first" >&2; exit 1; }

mkdir -p "$SOCK_DIR" "$(dirname "$PLIST")"
chmod 700 "$SOCK_DIR"

cat >"$PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
	<key>Label</key>
	<string>$LABEL</string>
	<key>ProgramArguments</key>
	<array>
		<string>$SERVE</string>
	</array>
	<key>inetdCompatibility</key>
	<dict>
		<key>Wait</key>
		<false/>
	</dict>
	<key>Sockets</key>
	<dict>
		<key>Listener</key>
		<dict>
			<key>SockPathName</key>
			<string>$SOCK</string>
			<key>SockPathMode</key>
			<integer>384</integer>
		</dict>
	</dict>
</dict>
</plist>
PLIST
plutil -lint -s "$PLIST"

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
rm -f "$SOCK"
launchctl bootstrap "$DOMAIN" "$PLIST"
echo "clip-bridge listening on $SOCK"
