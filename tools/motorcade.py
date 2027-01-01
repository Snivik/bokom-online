#!/usr/bin/env python3
"""Lets scripted drivers try to get past the motorcades and says how that goes (game/tests/motorcade_test.gd).

    tools/motorcade.py [--how weak,average,good,ace] [--dice 12] [--jobs 8] [--which 0,1]

past: got past the guarded car within 90 s. took: seconds from the first warning to that, the middle of all.
strikes, hits: times that a guard tried to ram them, and did, for each minute. hardest: metres per second of the hardest knock."""
import argparse, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GODOT = os.environ.get("GODOT", "godot")

EMPTY = False


def run(job):
    how, dice, which = job
    out = subprocess.run([GODOT, "--headless", "--path", os.path.join(HERE, "game"), "-s", "res://tests/motorcade_test.gd", "--", "try", how, dice, which, *(["empty"] if EMPTY else [])], capture_output=True, text=True)
    if "ERROR" in out.stdout + out.stderr:
        sys.stdout.flush()
        print("\n".join(l for l in (out.stdout + out.stderr).splitlines() if "ERROR" in l or "at:" in l)[:600], file=sys.stderr)
        os._exit(1)
    return [dict(re.findall(r"(\w+)=(-?[\d.]+)", line), how=how, which=which) for line in out.stdout.splitlines() if line.startswith("TRY")]


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--how", default="weak,average,good,ace")
    p.add_argument("--dice", type=int, default=6)
    p.add_argument("--jobs", type=int, default=10)
    p.add_argument("--which", default="0,1")
    p.add_argument("--empty", action="store_true", help="no traffic")
    a = p.parse_args()
    global EMPTY
    EMPTY = a.empty
    dice = [str(i + 1) for i in range(a.dice)]
    jobs = [(how, ",".join(dice[i:i + 3]), which) for how in a.how.split(",") for which in a.which.split(",") for i in range(0, len(dice), 3)]
    with ThreadPoolExecutor(a.jobs) as pool:
        rows = sum(pool.map(run, jobs), [])
    print("%-9s %-6s %7s %6s %9s %7s %8s %8s %6s" % ("driver", "which", "past", "took", "strikes/m", "hits/m", "knocks", "hardest", "out"))
    for how in a.how.split(","):
        for which in a.which.split(","):
            these = [r for r in rows if r["how"] == how and r["which"] == which]
            if not these:
                continue
            won = sorted(float(r["took"]) for r in these if r["passed"] == "1")
            mins = sum(float(r["took"]) if r["passed"] == "1" else 90.0 for r in these) / 60
            total = lambda k: sum(float(r[k]) for r in these)
            print("%-9s %-6s %3d/%-3d %5ss %9.1f %7.1f %8.1f %8.1f %6.1f" % (how, which, len(won), len(these), "%.0f" % won[len(won) // 2] if won else "-", total("strikes") / mins, total("hits") / mins, total("knocks") / len(these), max(float(r["hardest"]) for r in these), total("out") / len(these)))


main()
