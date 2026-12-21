#!/usr/bin/env python3
"""Give the map pieces mmaps_generator skipped a looser detail setting.

AzerothCore's mmaps_generator skips any map piece (tile) whose path-finding mesh
comes out with 65,535 vertices or more, and prints:

    [Map 530] [19,25]:  Too many vertices! 66868 out of 65535!

A skipped piece means bots and creatures standing there cannot find a path.
This script reads the generator's output, and adds a tile override to
mmaps-config.yaml for every skipped piece, with a looser simplification value
(1.8, the value the generator used before mid-2026). Run the generator again
afterwards: it only builds the pieces that are still missing.

Note the order: the log prints a piece as [X,Y], but the config file wants
"Y,X" (MapBuilder.cpp looks overrides up with MakeTileKey(tileY, tileX)).
This script swaps them for you.

Usage, in the folder with maps/, vmaps/, mmaps/ and mmaps-config.yaml:
    python3 mmaps-fix-too-big.py generator-output.log mmaps-config.yaml

It keeps a copy of the config as mmaps-config.yaml.before-fix, changes nothing
if no piece was skipped, and refuses if the config already has an override for
a skipped piece (so it never writes the same key twice).
"""
import collections
import re
import shutil
import sys

LOOSER = "1.8"
PATTERN = re.compile(r"\[Map (\d+)\] \[(\d+),(\d+)\]:\s+Too many vertices!")


def main():
    if len(sys.argv) != 3:
        sys.exit("usage: mmaps-fix-too-big.py <generator-output.log> <mmaps-config.yaml>")
    log, config = sys.argv[1], sys.argv[2]

    skipped = collections.OrderedDict()
    for line in open(log, errors="replace"):
        m = PATTERN.search(line)
        if m:
            map_id, x, y = str(int(m.group(1))), m.group(2), m.group(3)
            key = f"{y},{x}"  # the config wants Y,X
            skipped.setdefault(map_id, [])
            if key not in skipped[map_id]:
                skipped[map_id].append(key)
    total = sum(len(v) for v in skipped.values())
    if total == 0:
        print("No skipped pieces in the log. Nothing to change.")
        print("OK")
        return

    lines = open(config).read().split("\n")
    text = "\n".join(lines)
    for map_id, keys in skipped.items():
        for key in keys:
            if f'"{key}":' in text and f'"{map_id}":' in text:
                sys.exit(f"The config already mentions map {map_id} piece {key}; "
                         "check it by hand. Nothing was changed.")

    def entries(keys, indent):
        out = []
        for key in keys:
            out.append(f'{indent}"{key}": # skipped at the default detail (65,535+ vertices)')
            out.append(f"{indent}  maxSimplificationError: {LOOSER}")
        return out

    try:
        start = next(i for i, l in enumerate(lines) if l.strip() == "mapsOverrides:")
    except StopIteration:
        sys.exit("No 'mapsOverrides:' line in the config. Nothing was changed.")
    map_indent = " " * (len(lines[start]) - len(lines[start].lstrip()) + 2)
    # the end of the mapsOverrides block: first non-blank line indented less than a map entry
    end = next((i for i in range(start + 1, len(lines))
                if lines[i].strip() and len(lines[i]) - len(lines[i].lstrip()) < len(map_indent)),
               len(lines))

    for map_id in list(skipped):
        head = next((i for i in range(start + 1, end)
                     if lines[i].startswith(f'{map_indent}"{map_id}":')), None)
        if head is None:
            continue
        nxt = next((i for i in range(head + 1, end)
                    if lines[i].startswith(map_indent + '"')), end)
        tiles = next((i for i in range(head + 1, nxt) if lines[i].strip() == "tilesOverrides:"), None)
        if tiles is None:
            new = [f"{map_indent}  tilesOverrides:"] + entries(skipped.pop(map_id), map_indent + "    ")
        else:
            new = entries(skipped.pop(map_id), map_indent + "    ")
        while lines[nxt - 1].strip() == "":
            nxt -= 1
        lines[nxt:nxt] = new
        end += len(new)

    block = []
    for map_id, keys in skipped.items():
        block += ["", f'{map_indent}"{map_id}":', f"{map_indent}  tilesOverrides:"]
        block += entries(keys, map_indent + "    ")
    insert_at = end
    while lines[insert_at - 1].strip() == "":
        insert_at -= 1
    lines[insert_at:insert_at] = block

    shutil.copy2(config, config + ".before-fix")
    open(config, "w").write("\n".join(lines))
    print(f"Added a looser setting for {total} skipped piece(s); "
          f"the old config is in {config}.before-fix.")
    print("Now run mmaps_generator again; it only builds the missing pieces.")
    print("OK")


if __name__ == "__main__":
    main()
