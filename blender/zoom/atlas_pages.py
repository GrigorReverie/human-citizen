"""Fine pages for whole atlases: a building style, a camp, a ship. One page an atlas, and it goes where the atlas goes ("with" in
pixel/zoom/zoom.json), on any planet and in any place; nothing in the game's code names it.

  python3 blender/zoom/atlas_pages.py <out> <cells> <library json, under godot-game/game> <atlas,atlas|all>
  python3 blender/zoom/atlas_pages.py <out> <cells> <list.json> <atlas,atlas|all> [gemini sheets]      (only the pieces of a list, as
                                       tools/zoom_list.gd writes it: the town kit holds far more than any town outside uses)
  then  godot --headless --path godot-game/game -s res://tools/pack_zoom.gd -- in=<out>
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "../../godot-game/game"))


def main():
    out, cells, lib, which = sys.argv[1:5]
    os.makedirs(out, exist_ok=True)
    sheets = sys.argv[5] if len(sys.argv) > 5 else "-"
    want = {}
    if not os.path.exists(os.path.join(GAME, lib)) or os.path.isabs(lib):
        want = {a: n for a, n in json.load(open(lib)).items() if which == "all" or a in which.split(",")}
    for n, e in {}.items() if want else json.load(open(os.path.join(GAME, lib)))["pieces"].items():
        if which == "all" or e["atlas"] in which.split(","):
            want.setdefault(e["atlas"], []).append(n)
    path = os.path.join(GAME, "pixel/zoom/zoom.json")
    for at, names in want.items():
        here = [n for n in names if sheets != "-" or os.path.exists(os.path.join(cells, n + ".npz"))]
        print(at, len(here), "of", len(names), "drawn finer;", *[n for n in names if n not in here])
        if not here:
            continue
        book = json.load(open(path))
        book["places"][at] = {**book["places"].get(at, {}), "with": at, "pack": "zoom_" + at}
        json.dump(book, open(path, "w"), indent=1)
        f = os.path.join(out, at + ".json")
        json.dump({at: here}, open(f, "w"))
        subprocess.run([sys.executable, os.path.join(HERE, "pack_fine.py"), f, cells, sheets, out, at], check=True)


if __name__ == "__main__":
    main()
