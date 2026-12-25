"""Table of what the fight bot measured (fight_bot.sh writes .godot/fight_bot/*.log).

Run from the project folder:  py assets/_reference/balance/fight_report.py [part of a file name]
Per dungeon and floor: seconds and lost life per room, and how much of the life of the gear a whole
floor costs; then every boss. "nie" = the bot did not finish in time (90 s, bosses 150 s).
"""
import collections
import glob
import io
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
part = sys.argv[1] if len(sys.argv) > 1 else ""
rooms, bosses = collections.OrderedDict(), collections.OrderedDict()
enemies = collections.defaultdict(lambda: [0, 0.0])
for path in sorted(glob.glob(os.path.join(ROOT, os.environ.get("BOT_OUT", ".godot/fight_bot"), "*%s*.log" % part))):
    with io.open(path, encoding="utf-8", errors="replace") as f:
        for line in f:
            if not line.startswith("BOT;"):
                continue
            _, dungeon, floor, kind, name, count, seconds, lost, hits, life, damage = line.strip().split(";")[:11]
            row = (float(seconds), int(lost), int(hits), int(life), float(damage), name, int(count))
            (rooms if kind == "room" else bosses).setdefault((dungeon, int(floor)) + (() if kind == "room" else (name,)), []).append(row)
            if kind == "room":
                for enemy in name.split("+"):
                    enemies[(dungeon, enemy)][0] += 1
                    enemies[(dungeon, enemy)][1] += int(lost) / int(count)


def mean(values):
    values = list(values)
    return sum(values) / max(1, len(values))


out = io.TextIOWrapper(sys.stdout.buffer, encoding="utf-8")
out.write("Räume          n  Sek.  Gegner  halbe Herzen je Raum  Treffer  Leben  Schaden  nie\n")
for (dungeon, floor), rows in sorted(rooms.items()):
    done = [r for r in rows if r[0] >= 0]
    out.write("%-7s E%d  %4d %5.1f  %5.1f   %6.1f               %5.1f   %4d   %5.2f   %3d\n" % (
        dungeon, floor, len(rows), mean(r[0] for r in done), mean(r[6] for r in rows), mean(r[1] for r in rows),
        mean(r[2] for r in rows), rows[0][3], rows[0][4], len(rows) - len(done)))
out.write("\nBosse                               Sek.  halbe Herzen  Treffer  Leben  Schaden\n")
for (dungeon, floor, name), rows in sorted(bosses.items()):
    done = [r for r in rows if r[0] >= 0]
    out.write("%-7s E%d %-22s %5s  %6.1f        %5.1f   %4d   %5.2f%s\n" % (
        dungeon, floor, name, "%.0f" % mean(r[0] for r in done) if done else "nie", mean(r[1] for r in rows), mean(r[2] for r in rows),
        rows[0][3], rows[0][4], "  (%d× nie)" % (len(rows) - len(done)) if len(done) < len(rows) else ""))
out.write("\nGegner in den teuersten Räumen (halbe Herzen je Gegner im Raum, ab 4 Stück)\n")
for (dungeon, name), (count, lost) in sorted(enemies.items(), key=lambda e: -e[1][1] / e[1][0]):
    if count >= 4 and lost / count >= 1.2:
        out.write("%-7s %-20s %3d  %.2f\n" % (dungeon, name, count, lost / count))
out.flush()
