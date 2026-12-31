#!/usr/bin/env bash
# Print the current month as a Pango-markup calendar (today highlighted).
# Consumed by the eww `calendar` popup with :markup.

set -u
exec python3 - <<'PY'
import calendar, datetime

today = datetime.date.today()
weeks = calendar.Calendar(firstweekday=0).monthdayscalendar(today.year, today.month)

title = today.strftime("%B %Y")
head  = "Mo Tu We Th Fr Sa Su"

lines = [
    "<span weight='bold' size='large' foreground='#c6c8d1'>%s</span>" % title,
    "<span foreground='#84a0c6'>%s</span>" % head,
]

for week in weeks:
    cells = []
    for day in week:
        if day == 0:
            cells.append("  ")
        elif day == today.day:
            cells.append("<span foreground='#e2a478' weight='bold'>%2d</span>" % day)
        else:
            cells.append("%2d" % day)
    lines.append(" ".join(cells))

print("\n".join(lines))
PY
