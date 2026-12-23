"""wago_tables.py - The client table files gen_restock.py and gen_tools.py read:
the build's own (References/Forever/db) with the server's hotfixes on top
(#205), as References/Tools/Wago/wago.py keeps them. Never fetches anything.

The live client plays with the hotfixed rows, so the build's alone would rank
some drinks by values the game no longer uses and miss tools. A table whose
hotfixes were never checked at the build stops the generator: run
    python References/Tools/Wago/wago.py hotfixes <tables> --build <build>
first (the owner's client must be at that build), or pass --no-hotfix for the
build's own rows (an old build).
"""
import json
import os
import subprocess
import sys

WAGO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..",
                                     "References", "Tools", "Wago", "wago.py"))


def arguments():
    """(build or None, hotfixes wanted) from the command line."""
    args = sys.argv[1:]
    hotfix = "--no-hotfix" not in args
    args = [a for a in args if a != "--no-hotfix"]
    if len(args) > 1 or any(a.startswith("-") for a in args):
        sys.exit("usage: %s [build] [--no-hotfix]" % os.path.basename(sys.argv[0]))
    return (args[0] if args else None), hotfix


def hotfixed(table, build):
    """(path, push) of a table at a build, hotfixes included; push is None when they change nothing."""
    run = subprocess.run([sys.executable, WAGO, "where", table, "--hotfix", "--build", build],
                         capture_output=True, text=True, encoding="utf-8")
    try:
        results = json.loads(run.stdout)["results"]
    except (ValueError, KeyError):
        sys.exit("wago.py where %s --hotfix --build %s: %s" % (table, build, run.stdout + run.stderr))
    if len(results) != 1 or results[0].get("build") != build:
        sys.exit("%s isn't saved at %s: python %s get %s --build %s" % (table, build, WAGO, table, build))
    r = results[0]
    if r["outcome"] == "changed":
        return r["path"], r["push"]
    if r["outcome"] == "unchanged":
        return r["path"], None
    sys.exit("%s's hotfixes at %s: %s. Run python %s hotfixes %s --build %s, or pass --no-hotfix"
             % (table, build, r["outcome"], WAGO, table, build))


def stamp(pushes, hotfix):
    """What the generated header says of the hotfixes: pushes = {table: push or None}."""
    if not hotfix:
        return "no hotfixes read"
    changed = ["%s to push %d" % (t, p) for t, p in sorted(pushes.items()) if p is not None]
    return "hotfixes: " + (", ".join(changed) or "none")
