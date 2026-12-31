# looks-configs

All appearance configs from this machine: looks, bar, picom, colors.

Live stack (current ~/.config): i3 (bar block + colours) + custom i3bar
(~/.local/bin/bar-status) + eww widgets/bar + picom + kitty, plus rofi,
cava, bumblebee-status, gtk-3.0/4.0, Xresources, icons, nvim, starship.

Also included from ~/git-files/dotfiles (stowed, not currently live):
alacritty, ghostty, waybar, polybar, wofi, hyprland/hyprlock/hyprpaper/
hyprmocha (catppuccin-mocha colours), tmux, and .config/backgrounds/ wallpapers.

Layout mirrors home: copy/symlink .config/*, .local/bin/*, .Xresources, .fehbg.

Fonts (.local/share/fonts/, copy + run `fc-cache -f`):
- Grandover.ttf (Grandover - Personal use: i3, rofi) — included, only existed locally
- JetBrainsMonoNerdFont/{Regular,Bold,Italic,BoldItalic} (kitty, eww) — included
  (system package here: ttf-jetbrains-mono-nerd; the .ttf files are included
  so the other PC works without that package too)
- NOT installed on the source PC (fall back to DejaVu there): MesloLGS Nerd Font
  Mono (waybar/polybar), CaskaydiaCove Nerd Font (alacritty/wofi).
  On Arch install with: sudo pacman -S ttf-meslo-nerd ttf-cascadia-code-nerd

Excluded: compiled binaries (~/.local/bin/eww-bin, eww-ideas, eww-win),
backup files (*.bak, *.save*), ~/Pictures/wallpapers (179M, not curated),
ideas.json.lock. Contents pushed as-is (private repo).
