"""Cava spectrum for the i3/bumblebee-status bar.

Runs cava with raw ASCII output in a subprocess (no terminal, no window),
then renders a compact Pango-colored spectrum in the middle of the bar.
The number of bars shrinks as more workspaces/apps appear in the bar.

Parameters:
    * cava.max-bars : bars when the bar is empty (default 32)
    * cava.min-bars : smallest number of bars (default 8)
    * cava.config   : path to the cava config (default ~/.config/cava/bar.conf)
"""

import atexit
import json
import os
import subprocess
import threading
import time

import core.event
import core.module
import core.widget

BARS = 150           # short run, centered in the free space
LEVELS = "▁▂▃▄▅▆▇█"  # original height ramp, at normal bar font height
COLORS = ["#84a0c6", "#89b8c2", "#a093c7", "#b4be82", "#e2a478", "#e27878"]
DIM = "#84a0c6"      # blue baseline line


class Module(core.module.Module):
    def __init__(self, config, theme):
        super().__init__(config, theme, core.widget.Widget(self.render))
        self.widgets()[0].set("pango", True)

        self.__max_bars = self._num("max-bars", BARS)
        self.__min_bars = self._num("min-bars", 8)
        self.__cava_conf = os.path.expanduser(
            self.parameter("config", "~/.config/cava/bar.conf")
        )
        self.__values = [0] * BARS
        self.__lock = threading.Lock()
        self.__ws_count = 1
        self.__proc = None
        self.__stop = threading.Event()

        threading.Thread(target=self.__monitor, daemon=True).start()
        threading.Thread(target=self.__ticker, daemon=True).start()
        atexit.register(self.__shutdown)

    def _num(self, name, default):
        try:
            return int(self.parameter(name, default))
        except (TypeError, ValueError):
            return default

    # ---------------------------------------------------------------- cava
    def __monitor(self):
        while not self.__stop.is_set():
            try:
                proc = subprocess.Popen(
                    ["cava", "-p", self.__cava_conf],
                    stdout=subprocess.PIPE,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                    universal_newlines=True,
                    bufsize=1,
                )
            except OSError:
                time.sleep(2)
                continue
            self.__proc = proc
            try:
                for line in proc.stdout:
                    if self.__stop.is_set():
                        break
                    parts = line.strip().split(";")
                    try:
                        values = [int(x) for x in parts if x.strip()]
                    except ValueError:
                        continue
                    if len(values) >= 8:
                        with self.__lock:
                            self.__values = values
            except (OSError, ValueError):
                pass
            finally:
                proc.stdout.close()
                proc.wait()
                self.__proc = None
            if not self.__stop.is_set():
                time.sleep(1)

    # -------------------------------------------------------------- redraw
    def __ticker(self):
        next_ws_check = 0.0
        while not self.__stop.wait(0.12):
            now = time.time()
            if now >= next_ws_check:
                self.__ws_count = self.__workspace_count()
                next_ws_check = now + 2
            try:
                core.event.trigger("update", [self.id], redraw_only=True)
            except Exception:
                pass

    @staticmethod
    def __workspace_count():
        try:
            out = subprocess.check_output(
                ["i3-msg", "-t", "get_workspaces"],
                stderr=subprocess.DEVNULL,
                timeout=1,
            )
            return max(1, len(json.loads(out)))
        except Exception:
            return 1

    # -------------------------------------------------------------- render
    def __visible_bars(self):
        # Every extra workspace/app in the bar steals a little room.
        shrink = max(0, self.__ws_count - 2) * 2
        return max(self.__min_bars, self.__max_bars - shrink)

    @staticmethod
    def __downsample(values, count):
        if not values:
            return [0] * count
        if len(values) <= count:
            # Stretch (linear interpolation) instead of repeating the pattern.
            out = []
            for i in range(count):
                pos = i * (len(values) - 1) / max(1, count - 1)
                lo = int(pos)
                hi = min(lo + 1, len(values) - 1)
                frac = pos - lo
                out.append(int(values[lo] * (1 - frac) + values[hi] * frac + 0.5))
            return out
        size = len(values) / float(count)
        return [max(values[int(i * size):int((i + 1) * size)] or [0]) for i in range(count)]

    def render(self, _):
        with self.__lock:
            values = list(self.__values)
        bars = self.__downsample(values, self.__visible_bars())
        peak = max(bars + [0])
        ceiling = max(peak, 220)
        out = []
        run = ""
        run_color = None
        for value in bars:
            level = min(len(LEVELS), int(value * len(LEVELS) / ceiling))
            if level <= 0:
                color, glyph = DIM, LEVELS[0]
            else:
                color = COLORS[min(len(COLORS) - 1, (level - 1) * len(COLORS) // len(LEVELS))]
                glyph = LEVELS[level - 1]
            if color != run_color:
                if run:
                    out.append('<span foreground="{}">{}</span>'.format(run_color, run))
                run, run_color = glyph, color
            else:
                run += glyph
        if run:
            out.append('<span foreground="{}">{}</span>'.format(run_color, run))
        return "".join(out)

    def __shutdown(self):
        self.__stop.set()
        proc = self.__proc
        if proc and proc.poll() is None:
            try:
                proc.terminate()
            except OSError:
                pass


# vim: tabstop=4 expandtab shiftwidth=4 softtabstop=4
