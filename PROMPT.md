# Restore prompt — paste this whole file to the AI agent on the other PC

```text
Read this prompt fully, then restore my looks/bar/picom/colors configs on THIS pc.

Repo (PUBLIC — no login needed; it was made public after private gave 404s
on other machines):
  https://github.com/ethanpopa-coder/looks-configs  (branch: main)

Steps:
1. Verify access first: `git ls-remote https://github.com/ethanpopa-coder/looks-configs.git HEAD`
   should print a commit hash. If that fails, report the exact error.
2. Clone it (e.g. ~/looks-configs) if not already present.
3. BACK UP before overwriting anything: tar/copy any existing
   ~/.config/{i3,eww,picom,kitty,rofi,cava,bumblebee-status,gtk-3.0,gtk-4.0,
   alacritty,ghostty,waybar,polybar,wofi,hypr,nvim,tmux},
   ~/.config/starship.toml, ~/.Xresources, ~/.fehbg, ~/.local/bin/{bar-status,eww-*,settings-live}
   into ~/looks-backup-<date>/ . Never delete my old configs without a backup.
4. Restore by copying the repo layout over $HOME (repo mirrors home):
     .config/i3, .config/eww, .config/picom/picom.conf, .config/kitty,
     .config/rofi, .config/cava, .config/bumblebee-status, .config/gtk-3.0,
     .config/gtk-4.0, .config/nvim, .config/starship.toml,
     .config/settings-live, .icons/default, .Xresources, .fehbg,
     .local/bin/bar-status, eww-start, eww-actions, eww-power, eww-undo,
     eww-widgets, settings-live
   Optional / older stack also in repo, restore only if I ask:
     .config/{alacritty,ghostty,waybar,polybar,wofi,hypr,tmux}, .config/backgrounds/
   `chmod +x ~/.local/bin/bar-status ~/.local/bin/eww-* ~/.local/bin/settings-live ~/.config/eww/scripts/*.sh`
5. Fix hard-coded paths: configs were taken from user `ethanpopa-coder` / home
   `/home/ethan`, and some files reference it literally (check at least
   .config/i3/config, .config/eww/eww.yuck, .local/bin/bar-status).
   Replace `/home/ethan` with this pc's actual $HOME everywhere it appears.
6. Missing pieces that are NOT in the repo (binaries were excluded on purpose):
   the `eww` binary itself (~/.local/bin/eww-bin upstream), plus app binaries
   i3, picom, kitty, rofi, cava, feh, cursor theme
   (phrolova-wuwa-cursors, see gtk settings.ini / .Xresources).
   Fonts ARE in the repo now: copy .local/share/fonts/ to ~/.local/share/fonts/
   (Grandover.ttf for i3/rofi, JetBrainsMonoNerdFont/ for kitty/eww), then run
   `fc-cache -f` and verify with `fc-match "Grandover - Personal use"` and
   `fc-match "JetBrainsMono Nerd Font"`. MesloLGS (waybar/polybar) and
   CaskaydiaCove (alacritty/wofi) were not installed on the source pc either —
   on Arch: `sudo pacman -S ttf-meslo-nerd ttf-cascadia-code-nerd` (ask me first).
   Check which of these are installed on this pc, list what is missing,
   and ask me before installing anything with sudo/package manager.
7. Validate, don't assume: run `i3 -C -c ~/.config/i3/config` (config check),
   re-read picom.conf / eww.yuck / eww.scss for obvious errors, and report
   exactly what you copied, what you skipped, and what is still missing.
8. Do NOT restart my session / kill X/Wayland / log me out without asking first.

Current live stack this came from: i3 + custom i3bar (~/.local/bin/bar-status)
+ eww widgets + picom + kitty; colors are catppuccin-mocha/dark-purple in
i3, rofi, alacritty, waybar, hypr mocha.conf, etc. Start by telling me:
(a) is the repo reachable, (b) what is already installed on this pc.
Then proceed step by step.
```
