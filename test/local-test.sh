#!/bin/bash
# SPDX-License-Identifier: MIT
# Docker-free smoke test: stow the repo into scratch $HOME dirs and assert
# module gating, symlinks, plugin fetch, and executable bits. Needs stow and
# network (plugins) but no root/docker.
set -euo pipefail

SRC="$(cd "$(dirname "$0")/.." && pwd)"

fail() { echo "FAIL: $*" >&2; exit 1; }

# --- case 1: core + gui ---
H1="$(mktemp -d)"
HOME="$H1" "$SRC/install.sh" --gui

[ -L "$H1/.bashrc" ]                          || fail "bashrc not linked"
[ -f "$H1/.config/tmux/tmux.conf" ]           || fail "tmux.conf missing"
[ -f "$H1/.config/nvim/init.lua" ]            || fail "nvim missing"
[ -f "$H1/.config/starship.toml" ]            || fail "starship missing"
[ -f "$H1/.config/alacritty/alacritty.toml" ] || fail "alacritty missing (--gui)"
grep -q 22088317+isaacault@users.noreply.github.com "$H1/.gitconfig" || fail "personal email not set"
[ -f "$H1/.claude/keybindings.json" ]         || fail "claude keybindings missing"
if [ "$(uname)" = "Linux" ]; then
  [ -f "$H1/.config/sway/config" ]            || fail "sway missing (--gui)"
  [ -x "$H1/.config/waybar/mediaplayer.sh" ]  || fail "waybar script not executable"
  [ ! -e "$H1/.config/aerospace" ]            || fail "aerospace linked on Linux"
  [ ! -e "$H1/.config/sketchybar" ]           || fail "sketchybar linked on Linux"
else
  [ ! -e "$H1/.config/sway" ]                 || fail "sway linked on non-Linux"
  [ -f "$H1/.config/aerospace/aerospace.toml" ]  || fail "aerospace missing (--gui)"
  [ -f "$H1/.config/sketchybar/sketchybarrc" ]   || fail "sketchybar missing (--gui)"
  [ ! -e "$SRC/aerospace/.config/aerospace/cheatsheet" ] || fail "built binary leaked into the repo"
  [ -x "$H1/.config/aerospace/cheatsheet" ]      || fail "cheatsheet not built"
  [ -x "$H1/.config/sketchybar/menubar/menubar-watch" ] || fail "menubar-watch not built"
  codesign --verify "$H1/.config/sketchybar/wifi-ssid/wifi-ssid.app" || fail "wifi-ssid.app not built or signed"
fi
[ ! -e "$H1/README.md" ]                      || fail "README leaked"
[ ! -e "$H1/docs" ]                           || fail "docs leaked"

# plugins must land in $HOME, never inside the repo (needs --no-folding)
HOME="$H1" XDG_CONFIG_HOME="$H1/.config" "$SRC/scripts/fetch-plugins.sh"
[ -f "$H1/.config/tmux/plugins/tpm/tpm" ]     || fail "plugin tpm not fetched"
[ ! -e "$SRC/tmux/.config/tmux/plugins" ]     || fail "plugins leaked into the repo"

# re-running must be a no-op, not an error (and must not rebuild the Swift helpers)
out="$(HOME="$H1" "$SRC/install.sh" --gui)"
case "$out" in *built*) fail "re-run rebuilt Swift helpers: $out" ;; esac

! grep -qrE '(nvapi-|glpat-|ghp_)' "$H1/.bashrc" "$H1/.gitconfig" \
                                              || fail "secret pattern in linked home"
rm -rf "$H1"
echo "case 1 (core+gui) OK"

# --- case 2: core only ---
H2="$(mktemp -d)"
HOME="$H2" "$SRC/install.sh"
[ -f "$H2/.config/nvim/init.lua" ]            || fail "nvim missing"
[ ! -e "$H2/.config/sway" ]                   || fail "sway linked without --gui"
[ ! -e "$H2/.config/alacritty" ]              || fail "alacritty linked without --gui"
[ ! -e "$H2/.config/aerospace" ]              || fail "aerospace linked without --gui"
[ ! -e "$H2/.config/sketchybar" ]             || fail "sketchybar linked without --gui"
[ -x "$H2/.local/share/clip-bridge/bin/xclip" ] || fail "clip-bridge xclip stand-in missing"
[ -x "$H2/.local/share/clip-bridge/serve" ]   || fail "clip-bridge server missing"
rm -rf "$H2"
echo "case 2 (core only) OK"

# --- case 3: work overlay clone-and-install mechanism ---
OVR="$(mktemp -d)"
git -C "$OVR" init -q
# shellcheck disable=SC2016  # $HOME must stay literal: it expands when the generated install.sh runs
printf '#!/bin/sh\ntouch "$HOME/.overlay-ran"\n' > "$OVR/install.sh"
chmod +x "$OVR/install.sh"
git -C "$OVR" add -A
git -C "$OVR" -c user.name=fixture -c user.email=fixture@example.com commit -qm "overlay fixture"
H3="$(mktemp -d)"
HOME="$H3" "$SRC/scripts/work-overlay.sh" "file://$OVR"
[ -d "$H3/.work-dotfiles/.git" ]              || fail "overlay not cloned"
[ -f "$H3/.overlay-ran" ]                     || fail "overlay install.sh did not run"
rm -rf "$H3" "$OVR"
echo "case 3 (work overlay) OK"

# --- case 4: package manifests ---
for f in apt apt-devtools apt-gui dnf dnf-devtools dnf-gui; do
  [ -s "$SRC/packages/$f.txt" ]               || fail "packages/$f.txt missing or empty"
  bad="$(grep -v -E '^[[:space:]]*(#|$)' "$SRC/packages/$f.txt" | grep -v -E '^[A-Za-z0-9][A-Za-z0-9+._-]*$' || true)"
  [ -z "$bad" ]                               || fail "packages/$f.txt has non-package lines: $bad"
done
for f in Brewfile Brewfile.gui Brewfile.devtools Brewfile.extras; do
  [ -s "$SRC/packages/$f" ]                   || fail "packages/$f missing or empty"
  if command -v brew >/dev/null 2>&1; then
    brew bundle list --all --file="$SRC/packages/$f" >/dev/null || fail "packages/$f does not parse"
  fi
done
echo "case 4 (package manifests) OK"

# --- case 5: clip-bridge, with a stub clipboard ---
"$SRC/test/clip-bridge-test.sh" >/dev/null || fail "clip-bridge test failed"
echo "case 5 (clip-bridge) OK"

echo "LOCAL SMOKE TEST OK"
