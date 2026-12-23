"""gen_reals.py - Write Data/Reals.lua: the dungeon bosses whose corpse holds a
Tarnished Undermine Real (currency 3469) once a day per character, for the
Reals pearl (#26).

The list is Tools/reals/bosses.csv, one row per boss:
    key         a stable lower-case key (the saved "done today" key: permanent)
    encounters  every DungeonEncounter ID of the boss, space-separated (an old
                and a Forever ID, or two bosses that give one Real together)
    npcs        the NPC IDs whose corpse may hold its Real, space-separated
    count       how many Reals it gives (1-3; for this report only)
    map         the instance ID (Map.ID, GetInstanceInfo's 8th value)
    evidence    measured (in game) or reference (community Forever add-ons'
                boss lists, used as game facts)
    forms       other NPC IDs the *same* corpse may carry, space-separated, or
                empty (Balnazzar's keeps the ID of Dathrohan, the form he
                starts the fight in, #218). Unlike a second NPC in npcs, a
                form doesn't make the boss shared

Checked against the client's DungeonEncounter and Map tables (References/
Forever/db, fetched once per build with References/Tools/Wago/wago.py get
DungeonEncounter Map). The run stops when an encounter is unknown, on another
map or at difficulty 215 (Season of Discovery's 20-player Sunken Temple raid),
when an encounter or NPC belongs to two keys, or when a row is malformed.
Never fetches anything itself.

Tools/reals/report.txt lists every boss and each encounter of those maps the
data leaves out, with the reason.

Usage (from the repo root):
    python Tools/gen_reals.py                 # the newest saved build
    python Tools/gen_reals.py 1.60.1.71427
"""
import csv
import glob
import os
import re
import sys

HERE = os.path.dirname(__file__)
DB = os.path.join(HERE, "..", "..", "References", "Forever", "db")
CSV = os.path.join(HERE, "reals", "bosses.csv")
REPORT = os.path.join(HERE, "reals", "report.txt")
OUT = os.path.join(HERE, "..", "Data", "Reals.lua")

CURRENCY = 3469
SOD_RAID = 215          # DifficultyID: Normal, 20 players (Season of Discovery's Sunken Temple)
SUMMONED = 4            # DungeonEncounter.Flags of the summoned bosses (Mor Grayhoof, Theldren...)
EVIDENCE = ("measured", "reference")
NO_REAL_MEASURED = {272}  # Quartermaster Zigris: no Real (LootBossProbe, 71346; the owner)
NOT_SEEN = {3504}         # King Op: no Real seen from him yet (#218); the pearl's log would name him


def build_of(path):
    return re.search(r"-(\d+\.\d+\.\d+\.\d+)\.csv$", path).group(1)


def newest_build():
    files = glob.glob(os.path.join(DB, "forever-dungeonencounter-*.csv"))
    if not files:
        sys.exit("no DungeonEncounter export in %s: python References/Tools/Wago/wago.py get DungeonEncounter Map" % DB)
    return build_of(max(files, key=lambda p: tuple(int(x) for x in build_of(p).split("."))))


def rows(table, build):
    path = os.path.join(DB, "forever-%s-%s.csv" % (table, build))
    if not os.path.exists(path):
        sys.exit("missing %s: python References/Tools/Wago/wago.py get %s --build %s" % (path, table, build))
    with open(path, newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


def ids(cell, what, key):
    out = []
    for part in cell.split():
        if not re.fullmatch(r"[1-9][0-9]*", part):
            sys.exit("%s: bad %s %r" % (key, what, part))
        out.append(int(part))
    if not out:
        sys.exit("%s: no %s" % (key, what))
    if len(set(out)) != len(out):
        sys.exit("%s: a %s listed twice" % (key, what))
    return out


def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def main():
    build = sys.argv[1] if len(sys.argv) > 1 else newest_build()
    encounters = {int(r["ID"]): r for r in rows("dungeonencounter", build)}
    maps = {int(r["ID"]): r for r in rows("map", build)}

    bosses, by_enc, by_npc = [], {}, {}
    with open(CSV, newline="", encoding="utf-8") as f:
        for r in csv.DictReader(f):
            key = r["key"]
            if not re.fullmatch(r"[a-z][a-z0-9]*", key):
                sys.exit("bad key %r" % key)
            if any(b["key"] == key for b in bosses):
                sys.exit("%s: listed twice" % key)
            encs, npcs = ids(r["encounters"], "encounter", key), ids(r["npcs"], "npc", key)
            count, mid, evidence = int(r["count"]), int(r["map"]), r["evidence"]
            if count not in (1, 2, 3):
                sys.exit("%s: count %d" % (key, count))
            if evidence not in EVIDENCE:
                sys.exit("%s: evidence %r" % (key, evidence))
            m = maps.get(mid)
            if not m:
                sys.exit("%s: map %d isn't in Map" % (key, mid))
            if int(m["InstanceType"]) != 1:
                sys.exit("%s: map %d isn't a dungeon (InstanceType %s)" % (key, mid, m["InstanceType"]))
            for e in encs:
                row = encounters.get(e)
                if not row:
                    sys.exit("%s: encounter %d isn't in DungeonEncounter at %s" % (key, e, build))
                if int(row["MapID"]) != mid:
                    sys.exit("%s: encounter %d is on map %s, not %d" % (key, e, row["MapID"], mid))
                if int(row["DifficultyID"]) == SOD_RAID:
                    sys.exit("%s: encounter %d is the Season of Discovery raid's (difficulty %d)" % (key, e, SOD_RAID))
                if e in by_enc:
                    sys.exit("encounter %d is both %s's and %s's" % (e, by_enc[e], key))
                by_enc[e] = key
            forms = ids(r["forms"], "form", key) if r["forms"] else []
            for n in npcs + forms:
                if n in by_npc:
                    sys.exit("NPC %d is both %s's and %s's" % (n, by_npc[n], key))
                by_npc[n] = key
            bosses.append(dict(key=key, encs=encs, npcs=npcs, forms=forms, count=count, map=mid, evidence=evidence,
                               name=encounters[encs[0]]["Name_lang"]))

    dungeons = sorted({b["map"] for b in bosses})
    out = [
        "-- Data/Reals.lua: GENERATED by Tools/gen_reals.py from Tools/reals/bosses.csv,",
        "-- checked against the client's DungeonEncounter and Map tables (build %s," % build,
        "-- wago.tools). Do not edit: change the CSV and re-run the script. The dungeon",
        "-- bosses whose corpse holds a Tarnished Undermine Real once a day (#26):",
        "-- byEncounter[encounterID] and byNpc[npcID] give the boss's key; shared[key]",
        "-- when more than one corpse may hold it; mapByKey[key] its instance ID;",
        "-- dungeons[instanceID]; keys in the CSV's order; English names for the command",
        "-- and a reminder restored after a /reload only (never compared or saved).",
        "",
        "GlassPearls = GlassPearls or {}",
        "GlassPearls.RealsData = {",
        "    build = %s," % lua_str(build),
        "    currency = %d," % CURRENCY,
        "    keys = {",
    ]
    for b in bosses:
        out.append("        %s," % lua_str(b["key"]))
    out.append("    },")
    out.append("    byEncounter = {")
    for e in sorted(by_enc):
        out.append("        [%d] = %s," % (e, lua_str(by_enc[e])))
    out.append("    },")
    out.append("    byNpc = {")
    for n in sorted(by_npc):
        out.append("        [%d] = %s," % (n, lua_str(by_npc[n])))
    out.append("    },")
    out.append("    shared = {")
    for b in bosses:
        if len(b["npcs"]) > 1:
            out.append("        %s = true," % b["key"])
    out.append("    },")
    out.append("    mapByKey = {")
    for b in bosses:
        out.append("        %s = %d," % (b["key"], b["map"]))
    out.append("    },")
    out.append("    names = {")
    for b in bosses:
        out.append("        %s = %s," % (b["key"], lua_str(b["name"])))
    out.append("    },")
    out.append("    dungeons = {")
    for d in dungeons:
        out.append("        [%d] = true," % d)
    out.append("    },")
    out.append("    dungeonNames = {")
    for d in dungeons:
        out.append("        [%d] = %s," % (d, lua_str(maps[d]["MapName_lang"])))
    out.append("    },")
    out.append("}")
    with open(OUT, "w", newline="\n", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")

    rep = ["Tarnished Undermine Real bosses, client build %s" % build, ""]
    total = 0
    for d in dungeons:
        rep.append("%d %s" % (d, maps[d]["MapName_lang"]))
        for b in [b for b in bosses if b["map"] == d]:
            total += 1
            rep.append("  %-16s %s | encounters %s | npcs %s | %d Real%s | %s%s" % (
                b["key"], b["name"], " ".join(map(str, b["encs"])), " ".join(map(str, b["npcs"])), b["count"],
                "s" if b["count"] > 1 else "", b["evidence"], (" | shared" if len(b["npcs"]) > 1 else "")
                + (" | same corpse as npc " + " ".join(map(str, b["forms"])) if b["forms"] else "")))
        left = sorted((e for e, r in encounters.items() if int(r["MapID"]) == d and e not in by_enc),
                      key=lambda e: (int(encounters[e]["DifficultyID"]), int(encounters[e]["OrderIndex"])))
        for e in left:
            r = encounters[e]
            if int(r["DifficultyID"]) == SOD_RAID:
                why = "Season of Discovery raid (difficulty %d)" % SOD_RAID
            elif int(r["Flags"]) & SUMMONED:
                why = "summoned (flags %s): no ENCOUNTER_END measured" % r["Flags"]
            elif e in NO_REAL_MEASURED:
                why = "no Real (measured)"
            elif e in NOT_SEEN:
                why = "no Real seen yet"
            else:
                why = "no Real (the references' lists)"
            rep.append("  left out: %d %s (difficulty %s): %s" % (e, r["Name_lang"], r["DifficultyID"], why))
        rep.append("")
    rep.append("%d bosses in %d dungeons." % (total, len(dungeons)))
    with open(REPORT, "w", newline="\n", encoding="utf-8") as f:
        f.write("\n".join(rep) + "\n")
    print("wrote %s and %s: %d bosses, %d encounters, %d NPCs, build %s" % (
        os.path.normpath(OUT), os.path.normpath(REPORT), total, len(by_enc), len(by_npc), build))


if __name__ == "__main__":
    main()
