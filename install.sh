#!/bin/bash
# SPDX-License-Identifier: MIT
# Link this repo's packages into $HOME with GNU Stow.
#
#   ./install.sh            core packages (shell, git, nvim, tmux, starship, claude, clip-bridge)
#   ./install.sh --gui      also the GUI packages for this OS
#                           (Linux: sway, swaync, waybar; macOS: aerospace, sketchybar);
#                           on macOS, then compile their Swift helpers if out of date
#   ./install.sh -n         dry run: show what stow would do, change nothing
#
# --no-folding makes stow link individual files and never a whole directory.
# Without it, a plugin fetched into ~/.config/tmux/plugins would land inside
# this repo. Stow refuses to overwrite an existing real file: move it aside or
# diff it against the repo first.
set -euo pipefail

cd "$(dirname "$0")"

gui=0
dry=()
for arg in "$@"; do
  case "$arg" in
    --gui) gui=1 ;;
    -n|--dry-run) dry=(-n -v) ;;
    *) echo "usage: $0 [--gui] [-n]" >&2; exit 2 ;;
  esac
done

command -v stow >/dev/null 2>&1 || { echo "stow not found (brew/apt/dnf install stow)" >&2; exit 1; }

pkgs=(bash git nvim tmux starship claude clip-bridge)
if [ "$gui" -eq 1 ]; then
  pkgs+=(alacritty)
  [ "$(uname)" = "Linux" ] && pkgs+=(sway swaync waybar)
  [ "$(uname)" = "Darwin" ] && pkgs+=(aerospace sketchybar)
fi

stow --no-folding ${dry[@]+"${dry[@]}"} -d "$PWD" -t "$HOME" -R "${pkgs[@]}"

# The macOS GUI packages include small Swift helpers, committed as source only.
# Stow always links into ~/.config, so build there whatever XDG_CONFIG_HOME says.
if [ "$gui" -eq 1 ] && [ "${#dry[@]}" -eq 0 ] && [ "$(uname)" = "Darwin" ]; then
  if xcode-select -p >/dev/null 2>&1; then
    XDG_CONFIG_HOME="$HOME/.config" scripts/build-swift-tools.sh
  else
    echo "warning: Swift helpers not built: run xcode-select --install, then $0 --gui" >&2
  fi
fi
