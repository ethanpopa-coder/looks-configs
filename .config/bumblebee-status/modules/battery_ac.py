"""Battery status that hides itself after a long time on AC power.

Behaves like the stock ``battery`` module, with one extra rule: if the
machine has been plugged in (a Mains power supply reports ``online``)
continuously for more than ``battery_ac.max-plugged-hours`` hours
(default: 24), the widget is hidden. Unplugging resets the timer.

Parameters:
    * battery_ac.max-plugged-hours : hours on AC before hiding (default 24)
    * battery_ac.device            : passed through to the stock battery module
"""

import os
import time

from modules.contrib.battery import Module as _Battery

# Timestamp of when AC power was last seen going online.
_CACHE = os.path.expanduser("~/.cache/bumblebee-status/ac-online-since")


def _ac_online():
    """True if any Mains-type power supply currently reports online."""
    base = "/sys/class/power_supply"
    try:
        names = os.listdir(base)
    except OSError:
        return False
    for name in names:
        dev = os.path.join(base, name)
        try:
            with open(os.path.join(dev, "type")) as f:
                if f.read().strip() != "Mains":
                    continue
            with open(os.path.join(dev, "online")) as f:
                if f.read().strip() == "1":
                    return True
        except OSError:
            continue
    return False


class Module(_Battery):
    def __init__(self, config, theme):
        super().__init__(config, theme)
        self._plugged_seconds = 0.0
        try:
            hours = float(self.parameter("max-plugged-hours", 24))
        except (TypeError, ValueError):
            hours = 24.0
        self._max_seconds = hours * 3600.0

    def _update_plugged_time(self):
        now = time.time()
        if _ac_online():
            try:
                with open(_CACHE) as f:
                    since = float(f.read().strip())
            except (OSError, ValueError):
                since = now
                self._write_since(now)
            self._plugged_seconds = max(0.0, now - since)
        else:
            self._plugged_seconds = 0.0
            try:
                os.remove(_CACHE)
            except OSError:
                pass

    @staticmethod
    def _write_since(ts):
        try:
            os.makedirs(os.path.dirname(_CACHE), exist_ok=True)
            with open(_CACHE, "w") as f:
                f.write("{:.0f}".format(ts))
        except OSError:
            pass

    def update(self):
        self._update_plugged_time()
        super().update()

    def hidden(self):
        if self._max_seconds > 0 and self._plugged_seconds > self._max_seconds:
            return True
        return super().hidden()


# vim: tabstop=8 expandtab shiftwidth=4 softtabstop=4
