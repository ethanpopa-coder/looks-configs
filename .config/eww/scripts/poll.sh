#!/usr/bin/env bash
# Data sources for the eww widgets.
# Usage: poll.sh <command>
#   cpu | ram | temp | disk | battery | battery-icon
#   battery-devices
#   volume | vol-icon | brightness
#   ssid | net-icon | netspeed | uptime
#   kernel | diskfree
#   media-title | media-artist | media-status
#   weather | weather-icon

set -u
# Must be a UTF-8 locale: bash printf only expands \uXXXX escapes when the
# locale can represent the character.
export LC_ALL=C.UTF-8

THERMAL=/sys/class/thermal/thermal_zone8/temp   # x86_pkg_temp on this machine
BAT=/sys/class/power_supply/BAT0

# ── system ──────────────────────────────────────────────────────────
cpu() {
  local _ u1 n1 s1 i1 w1 q1 r1 g1 u2 n2 s2 i2 w2 q2 r2 g2 t1 t2 dt di
  read -r _ u1 n1 s1 i1 w1 q1 r1 g1 _ < /proc/stat
  sleep 0.25
  read -r _ u2 n2 s2 i2 w2 q2 r2 g2 _ < /proc/stat
  t1=$((u1 + n1 + s1 + i1 + w1 + q1 + r1 + g1))
  t2=$((u2 + n2 + s2 + i2 + w2 + q2 + r2 + g2))
  di=$(( (i2 + w2) - (i1 + w1) ))   # idle = idle + iowait
  dt=$((t2 - t1))
  if [ "$dt" -le 0 ]; then echo 0; return; fi
  echo $(( (100 * (dt - di)) / dt ))
}

ram() {
  free -m | awk '/^Mem:/ { printf "%d", ($3 / $2) * 100 }'
}

temp() {
  if [ -r "$THERMAL" ]; then echo $(( $(cat "$THERMAL") / 1000 )); else echo 0; fi
}

disk() {
  df -P / | awk 'NR==2 { gsub("%", "", $5); print $5 }'
}

battery() {
  if [ -r "$BAT/capacity" ]; then cat "$BAT/capacity"; else echo 0; fi
}

battery_icon() {
  local cap st
  cap=$(cat "$BAT/capacity" 2>/dev/null || echo 0)
  st=$(cat "$BAT/status" 2>/dev/null || echo Unknown)
  case "$st" in
    Charging|Full) printf '\uf1e6\n'; return ;;
  esac
  if   [ "$cap" -gt 80 ]; then printf '\uf240\n'
  elif [ "$cap" -gt 60 ]; then printf '\uf241\n'
  elif [ "$cap" -gt 40 ]; then printf '\uf242\n'
  elif [ "$cap" -gt 20 ]; then printf '\uf243\n'
  else printf '\uf244\n'; fi
}

# ── peripheral batteries (Bluetooth / BLE) ──────────────────────────
# The battery widget lists wireless Bluetooth peripherals the way a phone
# does: one line per device.  Levels come from UPower (which mirrors the
# kernel's power_supply devices) and, for devices that only expose
# org.bluez.Battery1, straight from BlueZ.  USB devices are ignored.
bat_icon() {
  case "$1" in
    mouse|touchpad)                       printf '\uefba' ;;  # computer-mouse
    keyboard)                             printf '\uf11c' ;;  # keyboard
    headset|headphones|speakers|other-audio)
                                          printf '\uf025' ;;  # headphones
    gaming-input|gamepad|joystick)        printf '\uf11b' ;;  # gamepad
    *)                                    printf '\uf293' ;;  # bluetooth
  esac
}

bat_kind() {
  local t
  t=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
  case "$t" in
    *mouse*|*touchpad*)                echo mouse ;;
    *keyboard*|*kbd*)                  echo keyboard ;;
    *headset*|*headphone*|*audio*)     echo headset ;;
    *gamepad*|*joystick*|*controller*) echo gamepad ;;
    *)                                 echo bluetooth ;;
  esac
}

bat_escape() {
  printf '%s' "$1" | sed -e 's/&/\&amp;/g' -e 's/</\&lt;/g' -e 's/>/\&gt;/g'
}

bat_color() {
  local p=$1
  if   [ "$p" -ge 60 ]; then printf '#b4be82'
  elif [ "$p" -ge 30 ]; then printf '#e2a478'
  else printf '#e27878'; fi
}

bat_class_kind() {
  # Bluetooth Class-of-Device: major service bits in the top byte.  Only the
  # common peripheral/audio cases matter here; anything else gets the generic
  # Bluetooth glyph.
  local c="${1:-0}" major sub
  case "$c" in ''|*[!0-9]*) return ;; esac
  major=$(( c & 0x1f00 ))
  sub=$(( c & 0x00f0 ))
  case "$major" in
    1280)  # 0x0500 peripheral
      case "$sub" in
        64|192) echo keyboard ;;     # 0x40 keyboard / 0xC0 combo
        128)    echo mouse ;;        # 0x80 pointing device
        *)      echo gamepad ;;
      esac ;;
    1024) echo headset ;;            # 0x0400 audio/video
  esac
}

bat_norm_addr() {
  # BlueZ addresses use '_' as separator (dev_AC_12_..); BlueZ properties use
  # ':'.  Strip both so the same device can be recognised in either place.
  printf '%s' "$1" | sed 's/^dev_//' | tr -d ':_-' | tr 'A-F' 'a-f'
}

battery_devices() {
  local kind name pct nat addr pname bpct cls ndev=0 lines=""
  local -A seen_addr=()

  emit() {  # kind, name, pct
    local k="$1" n="$2" p="$3" ic col
    case "$p" in ''|*[!0-9]*) return ;; esac
    [ "$p" -le 100 ] || return
    [ "$ndev" -ge 6 ] && return
    n=$(printf '%s' "$n" | sed 's/[[:space:]]\+/ /g; s/^ //; s/ $//' | cut -c1-14)
    [ -n "$n" ] || n="Bluetooth device"
    n=$(printf '%-14s' "$n")
    ic=$(bat_icon "$k")
    col=$(bat_color "$p")
    # Monospace font: a padded name keeps the percentages in one column, like
    # a device list.
    lines+="<span foreground='#89b8c2'>$ic</span> $(bat_escape "$n") <span foreground='$col'>$(printf '%3s%%' "$p")</span>\\n"
    ndev=$((ndev + 1))
  }

  # 1) UPower.  Bluetooth devices are the ones whose native path is the
  #    BlueZ address (dev_XX_XX_...); USB receivers (hidpp_battery_*) are
  #    skipped on purpose.
  if command -v upower >/dev/null 2>&1; then
    local up
    up=$(upower -d 2>/dev/null | awk -F': *' '
      function flush() {
        if (path != "" && pct != "" && native ~ /^dev_/) {
          printf "%s\t%s\t%s\t%s\n", kind, name, pct, native
        }
        path=""; kind=""; name=""; pct=""; native=""
      }
      /^Device: / { flush(); path=$2; next }
      /^  native-path:/ { native=$2; next }
      /^  model:/ {
        if (name == "") { name=$2 }
        next
      }
      /^    percentage:/ { pct=$2; sub(/%/, "", pct); next }
      /^  [a-z][a-z-]*$/ {
        if (kind == "" || kind == "battery") { kind=$1 }
        next
      }
      END { flush() }')
    while IFS=$'\t' read -r kind name pct nat; do
      [ -n "${pct:-}" ] || continue
      seen_addr[$(bat_norm_addr "$nat")]=1
      emit "$kind" "$name" "$pct"
    done <<< "$up"
  fi

  # 2) BlueZ fallback: org.bluez.Battery1.Percentage for connected devices
  #    that UPower does not report.
  if command -v busctl >/dev/null 2>&1; then
    while read -r path; do
      [ -n "$path" ] || continue
      addr=$(bat_norm_addr "$(basename "$path")")
      [ -n "${addr:-}" ] || continue
      [ -n "${seen_addr[$addr]:-}" ] && continue
      bpct=$(busctl --system get-property org.bluez "$path" \
             org.bluez.Battery1 Percentage 2>/dev/null | awk '{print $2}')
      case "${bpct:-}" in ''|*[!0-9]*) continue ;; esac
      pname=$(busctl --system get-property org.bluez "$path" \
              org.bluez.Device1 Name 2>/dev/null | sed 's/^s //; s/^"//; s/"$//')
      [ -n "${pname:-}" ] || pname=$(basename "$path" | sed 's/^dev_//; s/_/:/g')
      cls=$(busctl --system get-property org.bluez "$path" \
            org.bluez.Device1 Class 2>/dev/null | awk '{print $2}')
      kind=$(bat_class_kind "${cls:-}")
      [ -n "${kind:-}" ] || kind=bluetooth
      seen_addr[$addr]=1
      emit "$kind" "$pname" "$bpct"
    done < <(busctl --system tree org.bluez 2>/dev/null \
             | grep -oE '/org/bluez/hci[0-9]+/dev_[0-9A-Fa-f_]+')
  fi

  if [ -n "$lines" ]; then
    printf '%b' "$lines"
  else
    printf "<span foreground='#6b7089'>No devices</span>\n"
  fi
  return 0
}

# ── audio ───────────────────────────────────────────────────────────
volume() {
  local v
  v=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null \
      | grep -oE '[0-9]+%' | head -1 | tr -d '%')
  printf '%s\n' "${v:-0}"
}

vol_icon() {
  local mute v
  mute=$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | awk '{print $2}')
  if [ "${mute:-no}" = "yes" ]; then printf '\uf026\n'; return; fi
  v=$(volume)
  if   [ "${v:-0}" -eq 0 ]; then printf '\uf026\n'   # muted / silent
  elif [ "${v:-0}" -lt 50 ]; then printf '\uf027\n'  # low
  else printf '\uf028\n'; fi                          # high
}

# ── brightness (software dimming via xrandr; backlight needs root) ──
brightness() {
  local f="${XDG_CONFIG_HOME:-$HOME/.config}/eww/brightness"
  local b
  b=$(cat "$f" 2>/dev/null || echo 1.0)
  awk -v b="${b:-1.0}" 'BEGIN { printf "%d\n", b * 100 }'
}

# ── network (iwd) ───────────────────────────────────────────────────
_net_show() {
  iwctl station wlan0 show 2>/dev/null | sed 's/\x1b\[[0-9;]*m//g'
}

ssid() {
  local s
  s=$(_net_show | awk '/Connected network/ { print $NF }')
  if [ -n "${s:-}" ]; then printf '%s\n' "$s"; else echo "Offline"; fi
}

net_icon() {
  if _net_show | grep -q 'Connected network'; then
    printf '\uf1eb\n'   # wi-fi
  else
    printf '\uf0ac\n'   # globe (offline)
  fi
}

# ── uptime ──────────────────────────────────────────────────────────
uptime() {
  local s
  s=$(awk '{ print int($1) }' /proc/uptime)
  printf '%dh %dm\n' "$((s / 3600))" "$(((s % 3600) / 60))"
}

# ── network throughput (all interfaces except loopback) ─────────────
netspeed() {
  local state="${XDG_CACHE_HOME:-$HOME/.cache}/eww-netspeed"
  local now rx tx prx ptx pnow drx dtx dt
  now=$(date +%s)
  read -r rx tx < <(sed 's/^[[:space:]]*//' /proc/net/dev | awk -F'[: ]+' '
      NR > 2 && $1 != "lo" { rx += $2; tx += $10 }
      END { printf "%d %d\n", rx, tx }')
  if [ -r "$state" ]; then
    read -r prx ptx pnow < "$state" || true
  fi
  prx=${prx:-$rx}; ptx=${ptx:-$tx}; pnow=${pnow:-$now}
  dt=$(( now - pnow )); [ "$dt" -lt 1 ] && dt=1
  drx=$(( (rx - prx) / dt )); dtx=$(( (tx - ptx) / dt ))
  [ "$drx" -lt 0 ] && drx=0
  [ "$dtx" -lt 0 ] && dtx=0
  printf '%s %s %s\n' "$rx" "$tx" "$now" > "$state"
  awk -v d="$drx" -v u="$dtx" '
    function h(b) {
      if (b >= 1073741824) return sprintf("%.1fG", b / 1073741824);
      if (b >= 1048576)    return sprintf("%.1fM", b / 1048576);
      if (b >= 1024)       return sprintf("%.0fK", b / 1024);
      return b "B";
    }
    BEGIN { printf "↓ %s/s   ↑ %s/s\n", h(d), h(u) }'
}

kernel() { uname -r; }

diskfree() { df -h / | awk 'NR==2 { print $4 }'; }

# ── media ───────────────────────────────────────────────────────────
media_title() {
  local t
  t=$(playerctl metadata title 2>/dev/null) || true
  if [ -n "${t:-}" ]; then printf '%s\n' "$t"; else echo "Nothing playing"; fi
}

media_artist() {
  local a
  a=$(playerctl metadata artist 2>/dev/null) || true
  if [ -n "${a:-}" ]; then printf '%s\n' "$a"; else echo "—"; fi
}

media_status() {
  playerctl status 2>/dev/null || echo "Stopped"
}

# ── weather ─────────────────────────────────────────────────────────
weather() {
  local out
  out=$(curl -fsS --max-time 8 "https://wttr.in/?format=%t" 2>/dev/null) || true
  if [ -n "${out:-}" ]; then printf '%s\n' "$out"; else echo "weather n/a"; fi
}

weather_icon() {
  # wttr.in's %c emoji (U+1F326 etc.) is not in any installed font, so map
  # the condition text to a Nerd Font weather glyph instead.
  local c
  c=$(curl -fsS --max-time 8 "https://wttr.in/?format=%C" 2>/dev/null) || true
  c=$(printf '%s' "${c:-}" | tr '[:upper:]' '[:lower:]')
  case "$c" in
    *thunder*|*lightning*)            printf '\ue31d\n' ;;  # thunderstorm
    *snow*|*blizzard*)                printf '\ue31a\n' ;;  # snow
    *sleet*|*freezing*|*ice*)         printf '\ue3ad\n' ;;  # sleet
    *rain*|*drizzle*|*shower*|*pour*) printf '\ue318\n' ;;  # rain
    *fog*|*mist*|*haze*)              printf '\ue313\n' ;;  # fog
    *overcast*)                       printf '\ue312\n' ;;  # overcast
    *partly*)                         printf '\ue302\n' ;;  # partly cloudy
    *cloud*)                          printf '\ue312\n' ;;  # cloudy
    *sunny*|*clear*)                  printf '\ue30d\n' ;;  # sunny
    *wind*)                           printf '\ue31e\n' ;;  # windy
    *)                                printf '\ue33d\n' ;;  # cloud
  esac
}

# ── dispatch ────────────────────────────────────────────────────────
cmd="${1:-}"
case "$cmd" in
  cpu)          cpu ;;
  ram)          ram ;;
  temp)         temp ;;
  disk)         disk ;;
  battery)      battery ;;
  battery-icon) battery_icon ;;
  battery-devices) battery_devices ;;
  volume)       volume ;;
  vol-icon)     vol_icon ;;
  brightness)   brightness ;;
  ssid)         ssid ;;
  net-icon)     net_icon ;;
  netspeed)     netspeed ;;
  uptime)       uptime ;;
  kernel)       kernel ;;
  diskfree)     diskfree ;;
  media-title)  media_title ;;
  media-artist) media_artist ;;
  media-status) media_status ;;
  weather)      weather ;;
  weather-icon) weather_icon ;;
  *) echo "poll.sh: unknown command '${cmd}'" >&2; exit 1 ;;
esac
