#!/usr/bin/env bash
# Print "on" or "off" for a widget, based on ~/.config/eww/enabled.conf.
# Usage: state.sh <widget>
dir="${XDG_CONFIG_HOME:-$HOME/.config}/eww"
conf="$dir/enabled.conf"
name="${1:-}"

# "lock" is not a widget: it reports whether the desktop widgets are frozen.
if [ "$name" = "lock" ]; then
  [ -e "$dir/locked" ] && echo on || echo off
  exit 0
fi

if grep -qx "${name}=1" "$conf" 2>/dev/null; then
  echo on
else
  echo off
fi
