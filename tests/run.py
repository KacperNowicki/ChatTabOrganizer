r"""Runs the addon's offline tests: Lua 5.1 (the `lupa` package) with a fake WoW API.

Usage: python -B tests/run.py [test file ...]
With no test files, every tests/test_*.lua is run, once as Retail and once as WoW Forever, each
time in a fresh Lua state. The last line printed is "RESULT: ..." and the exit code is 0 only if
every check passed. Modelled on the shared kit's tests (design\tests).
"""
import glob
import os
import re
import sys

from lupa import lua51

here = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(os.path.dirname(here), "ChatTabsOrganizer")
DESIGN = os.path.join(os.path.dirname(os.path.dirname(here)), "design")
if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")


def read(path):
    """Git may change line endings, so they don't count as a difference."""
    data = open(path, "rb").read()
    return data.replace(b"\r\n", b"\n") if path.endswith((".lua", ".txt", ".toc")) else data


def tree(root):
    return {os.path.relpath(os.path.join(folder, f), root): read(os.path.join(folder, f))
            for folder, _, files in os.walk(root) for f in files}


def check_files():
    """The .toc, the kit's copy and unused media. Returns passed, failed."""
    results = []

    def check(ok, name, detail=""):
        results.append(bool(ok))
        print(("ok   " if ok else "FAIL ") + name + (f" -> {detail}" if detail and not ok else ""))

    lines = read(os.path.join(ADDON, "ChatTabsOrganizer.toc")).decode("utf-8").split("\n")
    listed = [line.strip().replace("\\", "/") for line in lines if line.strip() and not line.startswith("#")]
    on_disk = [p.replace("\\", "/") for p in tree(ADDON) if p.endswith(".lua")]
    check(sorted(listed) == sorted(on_disk), "the .toc lists every Lua file", set(listed) ^ set(on_disk))

    if os.path.isdir(DESIGN):
        for ours, theirs in (("UI/Kit", "kit"), ("Media/Kit", "media/Kit")):
            a, b = tree(os.path.join(ADDON, ours)), tree(os.path.join(DESIGN, theirs))
            differ = sorted(set(a) ^ set(b)) + sorted(p for p in set(a) & set(b) if a[p] != b[p])
            check(not differ, f"{ours} is the shared kit (run sync-kit.ps1 if not)", differ)
    else:
        print("skip the shared design folder is not here, so the kit's copy was not compared")

    source = "\n".join(read(os.path.join(ADDON, p)).decode("utf-8") for p in listed + ["ChatTabsOrganizer.toc"])
    for folder in ("Media/Fonts", "Media/Textures"):
        for name in tree(os.path.join(ADDON, folder)):
            if not name.endswith(".txt"):
                check(os.path.splitext(name)[0] in source, f"{folder}/{name} is used")
    for path in listed:
        if path.startswith("UI/Kit/") or path == "Core.lua":
            continue
        text = read(os.path.join(ADDON, path)).decode("utf-8")
        numbers = re.findall(r"(?:SetTextColor|SetVertexColor|SetColorTexture)\([\d.]+, [\d.]+, [\d.]+", text)
        check(len([n for n in numbers if "(1, 1, 1" not in n]) == 0, f"{path} has no colour of its own", numbers)
    return results.count(True), results.count(False)


def run(test_file, flavor):
    L = lua51.LuaRuntime()
    g = L.globals()
    g.ADDON_DIR, g.FLAVOR = ADDON, flavor
    L.execute(open(os.path.join(here, "wow_mock.lua"), encoding="utf-8").read())
    crashed = None
    sys.stdout.flush()
    try:
        L.execute(open(os.path.join(here, test_file), encoding="utf-8").read())
    except Exception as err:  # a Lua error in the test file itself
        crashed = err
    L.execute("io.stdout:flush()")  # Lua prints through its own buffer; keep the lines in order
    if crashed:
        print(f"ERROR {test_file} stopped: {crashed}")
    return int(g.CHECKS_PASSED or 0), int(g.CHECKS_FAILED or 0), crashed


def main():
    files = sys.argv[1:] or sorted(os.path.basename(f) for f in glob.glob(os.path.join(here, "test_*.lua")))
    print("--- files")
    passed, failed = check_files()
    crashes = 0
    for test_file in files:
        for flavor in ("retail", "forever"):
            print(f"--- {test_file} ({flavor})")
            p, f, crashed = run(test_file, flavor)
            passed, failed, crashes = passed + p, failed + f, crashes + (1 if crashed else 0)
    good = failed == 0 and crashes == 0 and passed > 0
    print(f"RESULT: {'PASS' if good else 'FAIL'} - {passed} passed, {failed} failed"
          + (f", {crashes} run(s) stopped with an error" if crashes else "")
          + f" ({', '.join(files)})")
    sys.exit(0 if good else 1)


main()
