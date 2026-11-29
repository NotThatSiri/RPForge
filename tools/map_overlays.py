"""Make Modules/MapOverlayData.lua: every map piece (overlay) of every zone map, for the road maps.

The game only tells addons about the parts of a map you've explored. To draw whole maps, RP Forge keeps
the full list, made from the game client's own tables WorldMapOverlay and WorldMapOverlayTile.

Get the two tables as CSV from https://wago.tools/db2/WorldMapOverlay and
https://wago.tools/db2/WorldMapOverlayTile (pick the build the game runs, e.g. 1.60.1.71139 for WoW
Forever), put them in tools/mapdata/, and run from the addon folder:

    python tools/map_overlays.py tools/mapdata/WorldMapOverlay.<build>.csv tools/mapdata/WorldMapOverlayTile.<build>.csv
"""
import csv
import re
import sys
from collections import defaultdict

OUT = "Modules/MapOverlayData.lua"


def main(overlay_csv, tile_csv):
    build = re.search(r"(\d+\.\d+\.\d+\.\d+)", overlay_csv)
    build = build.group(1) if build else "unknown"

    tiles = defaultdict(list)  # overlay id -> [(row, col, file)]
    with open(tile_csv, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            if row["LayerIndex"] != "0":
                continue
            tiles[int(row["WorldMapOverlayID"])].append(
                (int(row["RowIndex"]), int(row["ColIndex"]), int(row["FileDataID"])))

    by_art = defaultdict(list)  # art id -> [(w, h, x, y, files in row order)]
    with open(overlay_csv, newline="", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            pieces = tiles.get(int(row["ID"]))
            if not pieces:
                continue
            cols = max(c for _, c, _ in pieces) + 1
            rows = max(r for r, _, _ in pieces) + 1
            files = [0] * (rows * cols)
            for r, c, file in pieces:
                files[r * cols + c] = file
            by_art[int(row["UiMapArtID"])].append((
                int(row["TextureWidth"]), int(row["TextureHeight"]),
                int(row["OffsetX"]), int(row["OffsetY"]), files))

    lines = [
        "-- RP Forge: every map piece of every zone map, so road maps can be drawn whole.",
        "-- Made by tools/map_overlays.py from the game client's tables WorldMapOverlay and",
        "-- WorldMapOverlayTile (build " + build + "). Don't edit by hand: run the script again.",
        "-- [uiMapArtID] = { { width, height, offsetX, offsetY, { fileDataID, ... } }, ... }",
        "local _, RPF = ...",
        "RPF.MapOverlayData = {",
    ]
    count = 0
    for art in sorted(by_art):
        entries = []
        for w, h, x, y, files in sorted(by_art[art], key=lambda e: (e[3], e[2])):
            entries.append("{%d,%d,%d,%d,{%s}}" % (w, h, x, y, ",".join(str(f) for f in files)))
            count += 1
        lines.append("    [%d] = { %s }," % (art, ", ".join(entries)))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%s: %d maps, %d pieces (build %s)" % (OUT, len(by_art), count, build))


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
