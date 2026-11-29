#!/usr/bin/env python3
"""Runs on the host for scripts/vm-verify-app-menus.sh, over files that the run
downloaded from the VM. It reads JSON alone and touches no app.

usage: vm-verify-app-menus-check.py compare <Koine answer> <probe tree>
       vm-verify-app-menus-check.py compare-apple <Koine answer> <probe tree>
       vm-verify-app-menus-check.py apple-apart <Koine answer>
       vm-verify-app-menus-check.py item <Koine answer> <path>
       vm-verify-app-menus-check.py twins <Koine answer> <menu title>

compare: the read of the app menu bar by Koine and the tree of the same app by
Fixtures/AppMenuProbe, which shares no code with Koine, agree. The tree is
projected onto the fields of a Koine item by the rules of docs/specs/app-menus.md
("Items", "Shortcuts", "Unknown submenus"), written again here from the contract.
The probe lists the Apple menu first, so its first menu bar item is left out.
compare-apple: the read of the Apple menu by Koine agrees with that first item, in
every field that the AppleMenu operation asks for, which leaves out the shortcut.
apple-apart: the read of the app menu bar holds no menu titled "Apple" and no
item titled "About This Mac".
item: prints the item at a path of titles, such as "File>Open Recent>beta.txt",
as one JSON line. For a read of the Apple menu, the path has no menu title. A
level where two items match is an error, as it is for the probe.
twins: prints the first two items at depth 0 of the menu that share a title.

Exit 0 when the check holds, 1 when it does not. The reason goes to standard output.
"""
import json, sys


def answer(path):
    with open(path) as file:
        response = json.load(file)["response"]
    if response.get("errors"):
        raise SystemExit("the answer has errors: %s" % json.dumps(response["errors"])[:400])
    return response["data"]


def value(raw):
    """A missing attribute is an error object in the probe tree."""
    return raw if isinstance(raw, (str, int, float, bool)) and not isinstance(raw, dict) else None


def modifiers(mask):
    if not isinstance(mask, int) or isinstance(mask, bool) or mask & ~31:
        return None
    names = [] if mask & 8 else ["COMMAND"]
    names += [name for bit, name in ((1, "SHIFT"), (2, "OPTION"), (4, "CONTROL"), (16, "FUNCTION")) if mask & bit]
    return sorted(names)


def probe_items(item, depth):
    character = value(item.get("AXMenuItemCmdChar"))
    key_code = value(item.get("AXMenuItemCmdVirtualKey"))
    glyph = value(item.get("AXMenuItemCmdGlyph"))
    if character is None and key_code is None and glyph is None:
        shortcut = None
    else:
        shortcut = {"character": character, "keyCode": key_code, "glyph": glyph,
                    "modifiers": modifiers(value(item.get("AXMenuItemCmdModifiers")))}
    if "submenu" not in item:
        submenu = "NONE"
    else:
        submenu = "LISTED" if item["submenu"] else "UNKNOWN"
    title = value(item.get("AXTitle")) or ""
    enabled = item.get("AXEnabled") is True
    yield {
        "depth": depth, "title": title, "enabled": enabled,
        "ticked": isinstance(value(item.get("AXMenuItemMarkChar")), str),
        "shortcut": shortcut, "submenu": submenu,
        "separator": title == "" and not enabled and shortcut is None and submenu == "NONE",
    }
    for child in item.get("submenu", []):
        yield from probe_items(child, depth + 1)


def probe_menu(bar_item):
    items = [projected for child in bar_item.get("submenu", []) for projected in probe_items(child, 0)]
    return {"title": value(bar_item.get("AXTitle")) or "", "enabled": bar_item.get("AXEnabled") is True, "items": items}


def koine_item(item):
    shortcut = item["shortcut"]
    if shortcut is not None:
        shortcut = dict(shortcut, modifiers=None if shortcut["modifiers"] is None else sorted(shortcut["modifiers"]))
    return {"depth": item["depth"], "title": item["title"], "enabled": item["enabled"], "ticked": item["ticked"],
            "shortcut": shortcut, "submenu": item["submenu"], "separator": item["separator"]}


def first_difference(koine, probe, where):
    """None when the two lists of items agree, otherwise a description of the first difference."""
    for index, (left, right) in enumerate(zip(koine, probe)):
        if left != right:
            return "%s, item %d: Koine %s, probe %s" % (where, index, json.dumps(left), json.dumps(right))
    if len(koine) != len(probe):
        return "%s: Koine lists %d items, the probe %d" % (where, len(koine), len(probe))
    return None


def items_of(data):
    if "menusAppleMenu" in data:
        return [("", data["menusAppleMenu"]["items"] or [])]
    return [(menu["title"], menu["items"]) for menu in data["menusAppMenuBar"]["menus"] or []]


def main():
    command = sys.argv[1]
    if command in ("compare", "compare-apple"):
        data = answer(sys.argv[2])
        with open(sys.argv[3]) as file:
            tree = json.load(file)
        bar = tree.get("menuBar") or []
        if command == "compare":
            read = data["menusAppMenuBar"]
            if read["status"] != "READ":
                print("Koine's status is %s" % read["status"])
                return 1
            menus = [probe_menu(bar_item) for bar_item in bar[1:]]
            mine = [{"title": m["title"], "enabled": m["enabled"], "items": [koine_item(i) for i in m["items"]]}
                    for m in read["menus"]]
            titles = ([m["title"] for m in mine], [m["title"] for m in menus])
            if titles[0] != titles[1]:
                print("the menus differ: Koine %s, probe %s" % titles)
                return 1
            for left, right in zip(mine, menus):
                if left["enabled"] != right["enabled"]:
                    print("menu %s: Koine enabled %s, probe %s" % (left["title"], left["enabled"], right["enabled"]))
                    return 1
                difference = first_difference(left["items"], right["items"], "menu %s" % left["title"])
                if difference:
                    print(difference)
                    return 1
            print("agree: %d menus, %d items, %d unknown submenus" % (
                len(mine), sum(len(m["items"]) for m in mine),
                sum(1 for m in mine for i in m["items"] if i["submenu"] == "UNKNOWN")))
            return 0
        read = data["menusAppleMenu"]
        if read["status"] != "READ" or not bar:
            print("Koine's status is %s, and the probe lists %d menus" % (read["status"], len(bar)))
            return 1
        # The AppleMenu operation of the design asks for no shortcut, so the probe's shortcut is left out too.
        mine = [koine_item(dict(i, shortcut=None)) for i in read["items"]]
        theirs = [dict(i, shortcut=None) for i in probe_menu(bar[0])["items"]]
        difference = first_difference(mine, theirs, "the Apple menu")
        if difference:
            print(difference)
            return 1
        print("agree: the Apple menu, %d items" % len(read["items"]))
        return 0
    if command == "apple-apart":
        data = answer(sys.argv[2])
        menus = data["menusAppMenuBar"]["menus"] or []
        found = [m["title"] for m in menus if m["title"] == "Apple"]
        found += ["%s>%s" % (m["title"], i["title"]) for m in menus for i in m["items"] if i["title"] == "About This Mac"]
        if found:
            print("the read of the app menu bar holds the Apple menu: %s" % found)
            return 1
        print("apart: %d menus, first %s, with no Apple menu and no About This Mac" % (
            len(menus), json.dumps(menus[0]["title"] if menus else None)))
        return 0
    if command == "item":
        data = answer(sys.argv[2])
        path = sys.argv[3].split(">")
        menus = items_of(data)
        if "menusAppleMenu" not in data:
            matches = [items for title, items in menus if title == path[0]]
            if len(matches) != 1:
                print("%d menus titled %s" % (len(matches), path[0]))
                return 1
            items, path = matches[0], path[1:]
        else:
            items = menus[0][1]
        start, depth, found = 0, 0, None
        for title in path:
            level = []
            for index in range(start, len(items)):
                if items[index]["depth"] < depth:
                    break
                if items[index]["depth"] == depth and items[index]["title"] == title:
                    level.append(index)
            if len(level) != 1:
                print("%d items titled %s at depth %d" % (len(level), title, depth))
                return 1
            found = level[0]
            start, depth = found + 1, depth + 1
        print(json.dumps(items[found]))
        return 0
    if command == "twins":
        data = answer(sys.argv[2])
        for title, items in items_of(data):
            if title != sys.argv[3]:
                continue
            seen = {}
            for item in items:
                if item["depth"] == 0 and item["title"] and item["ref"]:
                    seen.setdefault(item["title"], []).append(item)
            for group in seen.values():
                if len(group) == 2:
                    print(json.dumps(group))
                    return 0
        print("the menu %s holds no two items of one title" % sys.argv[3])
        return 1
    raise SystemExit("unknown command %s" % command)


sys.exit(main())
