"""gen_landmarks.py - Write Data/Landmarks.lua (the map landmarks pearl's data,
#10) and Tools/landmarks/report.txt (the evidence, for review and day one).

Positions are the game's facts. Where the client has them they come from its
own tables (References/Forever/db, the wago-tools skill):
- transport docks: the transport taxi paths' stops (TaxiPathNode rows with a
  Delay: the boat or zeppelin waits there), named by Tools/landmarks/transports.csv;
- the Deeprun Tram: its two portal triggers (AreaTrigger), Tools/landmarks/tram.csv.
Dungeon and raid entrances aren't in the client (no Encounter Journal tables):
Tools/landmarks/entrances.csv holds each door's zone position, converted to
world coordinates with UiMapAssignment, and the report gives the distance to
the nearest client trigger as evidence (never a gate: a cave mouth can be far
from its portal).
Dungeon and raid levels: the client's group finder (#160), GroupFinderActivity's
MinLevel and MaxLevelSuggestion (what C_LFGList.GetActivityInfoTable answers),
for the activities entrances.csv names (`activity`, ';' between several: the
lowest minimum and the highest maximum, so Scarlet Monastery's one door shows
its four wings' 30-46); each must be on the entrance's map, the ordinary
difficulty, and named by the rows of one instance only (an instance may have
several doors, each its own row with its own `door` key: The Barrow Deeps).
`lfg` (LFGDungeons, the client's localized name in game) may be empty for an
instance LFGDungeons doesn't list (Forever's raids, 71427); such a row needs a
`door` key, and the pearl shows its English name.
CLOSED: raids the group finder lists but Forever hasn't opened (#210, the owner,
2026-12-17: Wowhead's Forever raid guides name only Hyjal Summit, The Barrow
Deeps and Onyxia's Lair): never pinned, listed in the report; a row naming one
stops the script. Take an ID out of CLOSED and add its row back when it opens.
ContentTuning has one level per dungeon, not a range, so it isn't used.
Zone levels: Wowhead's Forever zone tooltips ("Level a-b"), read from the
shared cache only (References/Tools/Wowhead/wowhead.py ... --offline): the
fetch is a separate, deliberate step (see CLAUDE.md, the wowhead-forever skill).
The report shows Wowhead's range beside each entrance's, as evidence.

Usage (from the repo root):  python Tools/gen_landmarks.py
"""
import csv
import json
import math
import os
import re
import subprocess
import sys
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "landmarks"))
import clientdb as db  # noqa: E402

SRC = os.path.join(HERE, "landmarks")
OUT = os.path.join(HERE, "..", "Data", "Landmarks.lua")
REPORT = os.path.join(SRC, "report.txt")
WOWHEAD = os.path.normpath(os.path.join(HERE, "..", "..", "References", "Tools", "Wowhead", "wowhead.py"))
MERGE_YARDS = 30          # two stops this close are one pier
CLIENT_YARDS = 40         # an entrance this close to a client trigger: "client"
NEAR_YARDS = 200          # within this: "near"; farther: "hand" (review by sight on day one)
# The client tables read, all at one build.
TABLES = ("UiMap", "UiMapAssignment", "AreaTrigger", "TaxiPathNode", "GroupFinderActivity", "TaxiNodes")
# Flight nodes the pearl hides (#181). Measured on 71309: every zone's
# C_TaxiMap.GetTaxiNodesForMap gives its continent's nodes, these included,
# to every class. Hidden: a node with a faction (Flags 1 Alliance, 2 Horde) and
# no discovery bit (CharacterBitNumber 0: nobody learns it at a flight master,
# the Eastern Plaguelands towers), and the retired ones (named "zzOLD"; the
# English name is read here only, the data holds IDs). DRUID_NODES are such
# nodes a druid flies from (Nighthaven): shown to druids only. Checked against
# the table on every run.
DRUID_NODES = {62: "Nighthaven, Moonglade", 63: "Nighthaven, Moonglade"}
# The ordinary versions of a dungeon or raid (Difficulty: 1 a 5-player dungeon,
# 9 a 40-player raid, 148 a 20-player raid); the Season of Discovery copies on
# the same maps (186, 197, 215, 226, ...) have their own ranges (Gnomeregan's
# 1605: 40-49). Forever's raids have their own (71427): 242 Hyjal Summit's 20
# players, 243 The Barrow Deeps' 10.
DIFFICULTIES = {1, 9, 148, 242, 243}
# GroupFinderActivity ID -> name: raids not open on Forever (see the docstring).
CLOSED = {836: "Zul'Gurub", 839: "Molten Core", 840: "Blackwing Lair"}
# Cities: Wowhead gives them 1-60, which says nothing.
CITIES = {1453, 1454, 1455, 1456, 1457, 1458}


def rows(name):
    with open(os.path.join(SRC, name), newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def zone_levels(ids):
    """{ areaID: (min, max) } from Wowhead's cached zone tooltips."""
    if not ids:
        return {}
    listfile = os.path.join(SRC, ".zoneids.tmp")
    with open(listfile, "w") as f:
        f.write("\n".join(str(i) for i in sorted(ids)) + "\n")
    try:
        out = subprocess.run([sys.executable, "-I", WOWHEAD, "get", "zone", "--ids-file", listfile, "--offline"],
                             capture_output=True, text=True, check=False).stdout
    finally:
        os.remove(listfile)
    levels = {}
    for r in json.loads(out).get("results", []):
        text = " ".join((r.get("fields") or {}).get("text") or [])
        m = re.search(r"Level (\d+)(?:\s*-\s*(\d+))?", text)
        if m:
            lo = int(m.group(1))
            levels[int(r["id"])] = (lo, int(m.group(2) or lo))
    return levels


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    maps = db.Maps()
    build = db.build_of("UiMap")
    # Every table read at one build, the one the data names.
    for t in TABLES:
        if db.build_of(t) != build:
            raise SystemExit("%s is saved at %s, UiMap at %s: get every table at one build (wago-tools)"
                             % (t, db.build_of(t), build))
    report = ["Map landmarks evidence, client build %s" % build, ""]
    triggers = defaultdict(list)
    trig_by_id = {}
    for r in db.table("AreaTrigger"):
        t = (int(r["ContinentID"]), float(r["Pos_0"]), float(r["Pos_1"]), int(r["ID"]))
        triggers[t[0]].append(t)
        trig_by_id[t[3]] = t

    # Entrances, grouped by door.
    ent_rows = rows("entrances.csv")
    levels = zone_levels({int(r["area"]) for r in ent_rows if r["area"]}
                         | {maps.area_of(u) for u in maps.maps if maps.kind(u) == 3 and maps.area_of(u)})
    activities = {int(r["ID"]): r for r in db.table("GroupFinderActivity")}
    used = {}
    doors = {}
    order = []
    for r in ent_rows:
        zone, x, y = int(r["zone"]), float(r["x"]) / 100, float(r["y"]) / 100
        if maps.kind(zone) != 3:
            raise SystemExit("%s: zone %d isn't a zone map" % (r["name"], zone))
        if not (0 < x < 1 and 0 < y < 1):
            raise SystemExit("%s: position off the map" % r["name"])
        w = maps.to_world(zone, x, y)
        if not (r["door"] or r["lfg"]):
            raise SystemExit("%s: no lfg ID, so it needs a door key" % r["name"])
        key = r["door"] or ("lfg" + r["lfg"])
        if key not in doors:
            near = min(triggers[w[0]], key=lambda t: math.hypot(t[1] - w[1], t[2] - w[2]), default=None)
            dist = math.hypot(near[1] - w[1], near[2] - w[2]) if near else float("inf")
            conf = "client" if dist <= CLIENT_YARDS else ("near" if dist <= NEAR_YARDS else "hand")
            doors[key] = {"key": key, "c": w[0], "x": w[1], "y": w[2], "zone": zone, "list": [],
                          "trigger": near[3] if near else None, "dist": dist, "conf": conf}
            order.append(key)
        # The group finder's range, over every activity named (several: the widest).
        # Parsed once: the lookup and the duplicate check use the same integer (812 and 0812 are one).
        acts = []
        for a in (r.get("activity") or "").split(";"):
            if a.strip():
                try:
                    acts.append(int(a))
                except ValueError:
                    raise SystemExit("%s: activity %r isn't a number" % (r["name"], a.strip()))
        if not acts:
            raise SystemExit("%s: no group finder activity" % r["name"])
        lo = hi = None
        for a in acts:
            act = activities.get(a)
            if not act:
                raise SystemExit("%s: activity %s isn't in GroupFinderActivity" % (r["name"], a))
            if int(act["MapID"]) != int(r["map"]):
                raise SystemExit("%s: activity %s is on map %s, not %s" % (r["name"], a, act["MapID"], r["map"]))
            if int(act["DifficultyID"]) not in DIFFICULTIES:
                raise SystemExit("%s: activity %s is difficulty %s, not the ordinary one" % (
                    r["name"], a, act["DifficultyID"]))
            if a in CLOSED:
                raise SystemExit("%s: activity %s is a raid Forever hasn't opened (CLOSED)" % (r["name"], a))
            # Another door of the same instance may name it again (The Barrow Deeps).
            if a in used and used[a] != (r["name"], r["map"]):
                raise SystemExit("%s: activity %s is %s's too" % (r["name"], a, used[a][0]))
            used[a] = (r["name"], r["map"])
            amin, amax = int(act["MinLevel"]), int(act["MaxLevelSuggestion"])
            if not (1 <= amin <= amax <= 60):
                raise SystemExit("%s: activity %s has levels %d-%d" % (r["name"], a, amin, amax))
            lo, hi = min(lo or amin, amin), max(hi or amax, amax)
        wowhead = levels.get(int(r["area"])) if r["area"] else None
        doors[key]["list"].append({"lfg": int(r["lfg"]) if r["lfg"] else None, "name": r["name"], "kind": r["kind"], "levels": (lo, hi),
                                   "activities": acts, "wowhead": wowhead})
    report.append("Entrances (door: nearest client trigger, confidence)")
    for key in order:
        d = doors[key]
        def lvtext(e):
            lo, hi = e["levels"]
            wh = e["wowhead"]
            return "%d-%d [activity %s; Wowhead %s]" % (lo, hi, ",".join(str(a) for a in e["activities"]),
                                                       ("%d-%d" % wh) if wh else "none")
        names = ", ".join("%s %s" % (e["name"], lvtext(e)) for e in d["list"])
        report.append("  %-8s %-20s %5.0f yd (trigger %s) %-6s  %s" % (
            key, maps.name(d["zone"]), d["dist"], d["trigger"], d["conf"], names))
    report.append("Raids the group finder lists that Forever hasn't opened: not pinned (CLOSED)")
    for a in sorted(CLOSED):
        act = activities.get(a)
        if not act:
            raise SystemExit("CLOSED activity %d (%s) is no longer in GroupFinderActivity" % (a, CLOSED[a]))
        report.append("  activity %d %s (map %s)" % (a, act["FullName_lang"], act["MapID"]))

    # Transports: the transport taxi paths' stops.
    names = {(int(r["path"]), int(r["stop"])): r for r in rows("transports.csv")}
    wanted = {p for p, _ in names}
    stops = defaultdict(list)
    for r in db.table("TaxiPathNode"):
        pid = int(r["PathID"])
        if pid in wanted and r["Delay"] not in ("", "0"):
            stops[pid].append((int(r["NodeIndex"]), int(r["ContinentID"]), float(r["Loc_0"]), float(r["Loc_1"])))
    docks = []   # { c, x, y, name, kind, sides, routes }

    def dock_for(c, x, y, info):
        for d in docks:
            if d["c"] == c and math.hypot(d["x"] - x, d["y"] - y) <= MERGE_YARDS:
                if d["name"] != info["dock"]:
                    raise SystemExit("one pier, two names: %s / %s" % (d["name"], info["dock"]))
                return d
        d = {"c": c, "x": x, "y": y, "name": info["dock"], "kind": info["kind"], "sides": info["sides"], "routes": []}
        docks.append(d)
        return d

    for pid in sorted(stops):
        seq = []
        for _, c, x, y in sorted(stops[pid]):
            if seq and seq[0][0] == c and math.hypot(seq[0][1] - x, seq[0][2] - y) <= MERGE_YARDS:
                continue   # back at the first stop: a round trip
            seq.append((c, x, y))
        if len(seq) != sum(1 for p, _ in names if p == pid):
            raise SystemExit("path %d has %d stops; transports.csv names %d" % (
                pid, len(seq), sum(1 for p, _ in names if p == pid)))
        on_path = [dock_for(c, x, y, names[(pid, i + 1)]) for i, (c, x, y) in enumerate(seq)]
        for d in on_path:
            for other in on_path:
                if other is not d and other["name"] not in d["routes"]:
                    d["routes"].append(other["name"])
    for r in rows("tram.csv"):
        c, x, y, _ = trig_by_id[int(r["trigger"])]
        docks.append({"c": c, "x": x, "y": y, "name": r["dock"], "kind": "tram", "sides": "AH", "routes": [r["to"]]})
    report.append("")
    report.append("Transports (client positions: taxi path stops, tram triggers)")
    for d in docks:
        z = maps.zone_at(d["c"], d["x"], d["y"])
        report.append("  %-9s %-22s %-3s near %s  -> %s" % (
            d["kind"], d["name"], d["sides"], ("%s %.1f,%.1f" % (maps.name(z[0]), z[1] * 100, z[2] * 100)) if z else "?",
            ", ".join(d["routes"])))

    # Zone levels.
    zones = {}
    for u in sorted(maps.maps):
        if maps.kind(u) == 3 and u not in CITIES and maps.area_of(u) in levels:
            zones[u] = levels[maps.area_of(u)]
    report.append("")
    report.append("Zone levels: %d zones" % len(zones))
    report.append("  " + ", ".join("%s %d-%d" % (maps.name(u), lo, hi) for u, (lo, hi) in zones.items()))

    # Lua.
    L = [
        "-- Data/Landmarks.lua: GENERATED by Tools/gen_landmarks.py (client build %s). Do not edit:" % build,
        "-- change Tools/landmarks/*.csv and run it again. World positions (c = the client's",
        "-- continent map ID, x north, y west); the evidence is Tools/landmarks/report.txt.",
        "",
        "GlassPearls = GlassPearls or {}",
        "GlassPearls.LandmarkData = {",
        "    build = %s," % lua_str(build),
        "    entrances = {",
    ]
    for key in order:
        d = doors[key]
        kinds = {e["kind"] for e in d["list"]}
        L.append("        { key = %s, kind = %s, c = %d, x = %.1f, y = %.1f, zone = %d, confidence = %s, list = {" % (
            lua_str(key), lua_str("raid" if kinds == {"raid"} else "dungeon"), d["c"], d["x"], d["y"], d["zone"],
            lua_str(d["conf"])))
        for e in d["list"]:
            lv = "min = %d, max = %d, " % e["levels"]   # always both: checked above
            L.append("            { %sname = %s, %sraid = %s }," % (
                ("lfg = %d, " % e["lfg"]) if e["lfg"] else "", lua_str(e["name"]), lv,
                "true" if e["kind"] == "raid" else "false"))
        L.append("        } },")
    L.append("    },")
    L.append("    transports = {")
    for d in docks:
        L.append("        { kind = %s, c = %d, x = %.1f, y = %.1f, name = %s, sides = %s, routes = { %s } }," % (
            lua_str(d["kind"]), d["c"], d["x"], d["y"], lua_str(d["name"]), lua_str(d["sides"]),
            ", ".join(lua_str(n) for n in d["routes"])))
    L.append("    },")
    # Every zone map: flight points are asked per zone (C_TaxiMap.GetTaxiNodesForMap).
    zonemaps = sorted(u for u in maps.maps if maps.kind(u) == 3)
    L.append("    zonemaps = { %s }," % ", ".join(str(u) for u in zonemaps))
    # Flight nodes to hide (DRUID_NODES above): true, or "druid" (shown to druids).
    hidden, names = {}, {}
    for r in db.table("TaxiNodes"):
        i, name = int(r["ID"]), r["Name_lang"]
        names[i] = name
        if name.startswith("zzOLD"):
            hidden[i] = "retired"
        elif int(r["Flags"]) & 3 and int(r["CharacterBitNumber"]) == 0:
            hidden[i] = "druid" if i in DRUID_NODES else "no discovery bit"
    for i, name in DRUID_NODES.items():
        if names.get(i) != name or hidden.get(i) != "druid":
            raise SystemExit("TaxiNodes %d is %r now, not a node without a discovery bit named %r: check DRUID_NODES"
                             % (i, names.get(i), name))
    report += ["", "Flight nodes hidden (TaxiNodes):"]
    L.append("    taxiHidden = {")
    for i in sorted(hidden):
        report.append("  %5d %-45s %s" % (i, names[i], hidden[i]))
        L.append("        [%d] = %s,   -- %s (%s)" % (i, lua_str("druid") if hidden[i] == "druid" else "true",
                                                    names[i], hidden[i]))
    L.append("    },")
    L.append("    zones = {")
    for u, (lo, hi) in zones.items():
        L.append("        [%d] = { %d, %d },   -- %s" % (u, lo, hi, maps.name(u)))
    L.append("    },")
    L.append("}")
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", newline="\n", encoding="utf-8") as f:
        f.write("\n".join(L) + "\n")
    with open(REPORT, "w", newline="\n", encoding="utf-8") as f:
        f.write("\n".join(report) + "\n")
    print("%d entrances (%d doors), %d transport stops, %d zones -> %s" % (
        len(ent_rows), len(order), len(docks), len(zones), os.path.normpath(OUT)))


if __name__ == "__main__":
    main()
