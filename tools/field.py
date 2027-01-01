#!/usr/bin/env python3
"""Races bots on the routes of all gatherings and says in one table whether it stayed a race (game/tests/field_test.gd).

    tools/field.py [--dice 1,2,3] [--how weak,average,good,ace] [--only cats,estate/ring] [--jobs 6] [name=value ...] [--save file]

name=value goes to the test, such as busy=1.3 or cars=8. Takes some minutes for each seed with six at a time.

finish: or were within a tenth of the way of it when the last person came in, which ends a race.
won, place: of the person. fight: share of the race in which somebody is within 5 s of them. spread: metres from the
first to the last, in the middle of all looks. stuck: stops of more than 1.5 s for each bot; free, 90%: how long until
it drives on, on average and for the slowest tenth. plgh: knocks with ploughs. put: set down elsewhere / in sight."""
import argparse, json, os, shutil, subprocess, sys
from concurrent.futures import ThreadPoolExecutor, as_completed

HERE = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
GAME = os.environ.get("GAME") or os.path.join(HERE, "game")  # a copy, so that one can go on working while it runs
GODOT = os.environ.get("GODOT") or ("/Applications/Godot.app/Contents/MacOS/Godot" if os.path.exists("/Applications/Godot.app") else "godot")


def run(job):
    map_, meet, how, dice, more = job
    out = subprocess.run([GODOT, "--headless", "--path", GAME, "-s", "res://tests/field_test.gd", "--", map_, meet, how, f"dice={dice}", "json", *more], capture_output=True, text=True)
    for line in out.stdout.splitlines():
        if line.startswith("JSON "):
            return json.loads(line[5:])
    print("no result:", job, (out.stdout + out.stderr)[-800:], file=sys.stderr)


HEAD = "%-20s %7s %5s %5s %6s %5s %6s %5s %6s %6s %6s %5s %5s %5s %5s %6s  %s" % ("", "finish", "you", "bots", "won", "place", "fight", "near", "spread", "stands", "stuck", "free", "90%", "kn/h", "plgh", "put", "seconds a bot stands for")


def mean(all_):
    all_ = list(all_)
    return sum(all_) / len(all_) if all_ else 0


def line(name, all_):
    bots = [dict(r, km=one["km"]) for one in all_ for r in one["rows"] if r["bot"]]
    hours = sum(len([r for r in one["rows"] if r["bot"]]) * max(one["took"], 1) for one in all_) / 3600 or 1
    why = {}
    for r in bots:
        for k, v in r["why"].items():
            why[k] = why.get(k, 0) + v / len(bots)
    spread = sorted(s for one in all_ for s in one["spread"]) or [0]
    frees = sorted(f for r in bots for f in r["frees"]) or [0]
    print("%-20s %3d/%-3d %5.0f %5.0f %3d/%-2d %5.1f %5.0f%% %4.0fm %5.0fm %5.0fs %6.1f %4.0fs %4.0fs %5d %5d %3d/%-2d  %s" % (
        name, sum(r["took"] >= 0 or r["left"] < 1000 * r["km"] * 0.1 for r in bots), len(bots),
        mean(one["took"] for one in all_ if one["took"] >= 0), mean(r["took"] for r in bots if r["took"] >= 0),
        sum(one["place"] == 1 for one in all_), len(all_), mean(one["place"] for one in all_),
        100 * mean(one["fight"] for one in all_), mean(one["nearest"] for one in all_), spread[len(spread) // 2],
        mean(r["stood"] for r in bots), mean(len(r["frees"]) for r in bots), mean(frees), frees[int(len(frees) * 0.9)],
        sum(r["knocks"] for r in bots) / hours, sum(r["ploughs"] for r in bots), sum(r["put"] for r in bots), sum(r["put_seen"] for r in bots),
        ", ".join("%s %.0f" % (k, v) for k, v in sorted(why.items(), key=lambda kv: -kv[1]) if v >= 0.5)))


def parts(found):
    """Where the time goes from each stop to driving on: seconds of the average one."""
    bots = [r for one in found for r in one["rows"] if r["bot"] and "parts" in r]
    stops = sum(len(r["frees"]) for r in bots) or 1
    sums = {}
    for r in bots:
        for k, v in r["parts"].items():
            sums[k] = sums.get(k, 0) + v / stops
    print("of each stop: " + ", ".join("%s %.1f" % (k, v) for k, v in sorted(sums.items(), key=lambda kv: -kv[1]) if v >= 0.05))


def table(found):
    print(HEAD)
    for name in sorted({(one["map"], one["meet"]) for one in found}):
        line("/".join(name), [one for one in found if (one["map"], one["meet"]) == name])
    for how in ["weak", "average", "good", "ace"]:
        if any(one["how"] == how for one in found):
            line("all, " + how, [one for one in found if one["how"] == how])
    line("all", found)
    parts(found)


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--dice", default="1,2")
    p.add_argument("--how", default="weak,average,good,ace")
    p.add_argument("--only", default="")
    p.add_argument("--jobs", type=int, default=6)
    p.add_argument("--save")
    p.add_argument("--show", help="files saved earlier, with commas: only the table, no races")
    p.add_argument("more", nargs="*")
    a = p.parse_args()
    if a.show:
        return table([one for name in a.show.split(",") for one in json.load(open(name))])
    jobs = []
    for map_ in sorted(os.listdir(os.path.join(GAME, "maps"))):
        path = os.path.join(GAME, "maps", map_, "meets.json")
        for one in json.load(open(path))["meets"] if os.path.exists(path) else []:
            if one.get("kind"): # a rally, a contest or an errand: nobody races there
                continue
            if not a.only or any(w in (map_, f"{map_}/{one['id']}") for w in a.only.split(",")):
                jobs += [(map_, one["id"], how, d, a.more) for how in a.how.split(",") for d in a.dice.split(",")]
    jobs.sort(key=lambda j: j[:2] != ("rublevka", "ring")) # the longest first
    with ThreadPoolExecutor(a.jobs) as pool:
        found = []
        for done in as_completed([pool.submit(run, job) for job in jobs]):
            if done.result():
                found.append(done.result())
                if a.save: # so that one can look at what is there already
                    json.dump(found, open(a.save, "w"))
    if a.save:
        json.dump(found, open(a.save, "w"))
    table(found)


if __name__ == "__main__":
    main()
