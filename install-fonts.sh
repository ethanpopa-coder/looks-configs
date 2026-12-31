#!/bin/sh
# One file to get all fonts from ethanpopa-coder/looks-configs (public, no login)
# Usage: sh install-fonts.sh   (or: curl -fsSL https://raw.githubusercontent.com/ethanpopa-coder/looks-configs/main/install-fonts.sh | sh)
set -e
BASE="https://raw.githubusercontent.com/ethanpopa-coder/looks-configs/main/.local/share/fonts"
DEST="$HOME/.local/share/fonts"
mkdir -p "$DEST/JetBrainsMonoNerdFont"
dl() { # dl <url> <out>
  if command -v curl >/dev/null 2>&1; then curl -fsSL -o "$2" "$1";
  elif command -v wget >/dev/null 2>&1; then wget -q -O "$2" "$1";
  else echo "error: need curl or wget" >&2; exit 1; fi
}
dl "$BASE/Grandover.ttf" "$DEST/Grandover.ttf"
for f in Regular Bold Italic BoldItalic; do
  dl "$BASE/JetBrainsMonoNerdFont/JetBrainsMonoNerdFont-$f.ttf" "$DEST/JetBrainsMonoNerdFont/JetBrainsMonoNerdFont-$f.ttf"
done
fc-cache -f
echo "Installed:"
fc-match "Grandover - Personal use"
fc-match "JetBrainsMono Nerd Font"
