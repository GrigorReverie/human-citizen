#!/usr/bin/env python3
"""The library list: every item, kit, module, build and recipe the game has.
  python3 build.py            checks names.txt against the piece files and writes library.json
  python3 build.py page OUT [CELLS...]   also writes the picture catalog (a phone page) into the folder OUT; CELLS = folders of drawn
                              pieces that no place uses yet (.npz), shown in their style's kit too
Items come from the piece files the game itself loads, so a new piece shows up here by itself (add its name to names.txt).
Modules are written by hand in modules.txt; builds and recipes in the two tables below."""
import json, os, sys
from collections import Counter

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "game")
PIECES = ["pixel/atlas/pieces.json", "pixel/atlas/blender_pieces.json", "pixel/atlas/trees_pieces.json",
          "pixel/camp/camp_pieces.json", "pixel/town/town_pieces.json", "pixel/ships/mule_pieces.json", "pixel/caves/caves.json",
          "pixel/lands/lands.json", "pixel/snow/snow_pieces.json", "pixel/extras/extras.json"]

# kit id -> [name, id prefixes, what it is for]
KITS = {
    "town": ["Town buildings", ["town"], "Homes, shops and the things between them"],
    "market": ["Market", ["mkt"], "Stalls, goods and awnings"],
    "street": ["Street and yard", ["st", "yd"], "What people leave outside"],
    "farm": ["Farm and animals", ["farm", "pen"], "Food, fences and pens"],
    "pad": ["Landing area", ["pad", "pd2"], "Everything round a ship on the ground"],
    "power": ["Power and water", ["inf"], "Masts, tanks, pumps and pipes"],
    "guard": ["Guards and barriers", ["sec"], "Checkpoints and cover"],
    "vehicles": ["Parked vehicles", ["veh"], "Set dressing you can hide behind"],
    "rovercamp": ["Rover camp", ["rc"], "Folds out of the rover"],
    "camp": ["Simple camp", ["cmp", "for", "camp", "lamp"], "Tents, fires and packs"],
    "wreck": ["Wrecks", ["wreck", "scrap", "rusty"], "Crashed ships and their scattered parts"],
    "ruin": ["Ruins and relics", ["ruin", "ruined", "rel"], "What older people left behind"],
    "trail": ["Signs and trails", ["sign", "trl"], "Marks that show a way"],
    "cave": ["Cave", ["cav", "w"], "The generated caves, old mine gear and cave finds"],
    "desert": ["Desert land", ["dsr", "nat", "gnd", "bones", "cairn"], "Dry plants, bones and sandstone"],
    "canyon": ["Canyon land", ["cny", "geo"], "Cliffs, arches and steam"],
    "salt": ["Salt flats", ["sf"], "Crust, crystals and pools"],
    "creek": ["Creek", ["ck", "crk", "reeds"], "Banks, reeds and wet stones"],
    "forest": ["Forest", ["fn", "wd", "spruce", "pine", "birch", "fern", "moss", "mossy", "meadow", "clover", "root"], "Trees, logs and undergrowth"],
    "trucks": ["Cars, pickups and trucks", ["truck"], "Each is a frame, a body, wheels, whatever is bolted on, twelve paints, rust, dust and dents. All of them can be driven"],
    "vparts": ["Vehicle parts", ["part"], "What they are put together from. Cars, pickups and trucks each have their own set"],
    "great": ["Great rocks", [], "Mesa, arch, balanced rock, cliff. One drawing each, worn in any stone with moss, snow or sand on top"],
    "extras": ["Roof and wall extras", [], "Laid over a building or tank, as many as one likes"],
    "l_desert": ["Red desert plants", ["de"], "Ironwood, creosote, stacked stones"],
    "l_dunes": ["Dune plants", ["dn"], "Marram, saxaul, wind-cut stone"],
    "l_salt": ["Salt land", ["sl"], "Crystals, towers and salt plants"],
    "l_canyon": ["Red canyon", ["cn"], "Pinnacles, ledges, juniper"],
    "l_high": ["High moor", ["hi"], "Tors, heather, rowan"],
    "l_forest": ["Old forest", ["fo"], "Oaks, firs, bracken, fallen giants"],
    "l_grass": ["Grass plains", ["gr"], "Umbrella trees, baobabs, termite mounds"],
    "l_wetland": ["Wetland", ["we"], "Cypress, willow, cattails, lilies"],
    "l_coast": ["Coast", ["co"], "Palms, sea stacks, driftwood"],
    "l_jungle": ["Jungle", ["ju"], "Kapok, tree ferns, bamboo"],
    "l_lava": ["Lava land", ["la"], "Basalt columns, scoria, fireweed"],
    "l_snow": ["Snow land", ["sno"], "Trees, rocks and ice under snow"],
    "mule": ["The Mule", ["mule"], "Your small ship, in parts"],
}
# a style: the layer that turns a plain building or item into one that belongs to a land -> [kit name, what it is for]
TRUCKS = {"logger": ["forest", "timber hauling"], "tanker": ["desert", "water hauling"], "crane": ["desert", "salvage and mining"], "trader": ["salt", "trade"],
          "rally": ["desert", "driving fast"], "saloon": ["desert", "getting about"], "estate": ["desert", "getting about with a load"],
          "p_crates": ["desert", "carrying goods"], "p_drums": ["salt", "selling water"], "p_wool": ["fell", "herding"], "p_tools": ["desert", "repairs"]}
STYLES = {
    "forest": ["In weathered timber", "Fieldstone feet, split boards, mossy shingles. Tarrow Mill is made of these"],
    "dune": ["In white plaster", "Thick walls, domes and vaults for deep sand. Duneside camp is made of these"],
    "desert": ["In smoothed clay", "Wind catchers, reed shade and glazed tile. Drawn, not in the game yet"],
    "log": ["In logs and sod", "For cold woods. Drawn, not in the game yet"],
    "stone": ["In dry stone", "For snowy uplands. Drawn, not in the game yet"],
    "scrap": ["In patched scrap", "Hull plates, roofing sheets and tyres, for salvage towns. Drawn, not in the game yet"],
    "salt": ["In salt blocks and canvas", "Sawn salt under stretched cloth, for the white flats. The Pale Flats saltworks is made of these"],
    "canyon": ["In red banded sandstone", "Flat roofs, parapets, reed shade and turquoise doors, for the red canyon land. The stonecutters' town at Steps lookout is made of these"],
    "fell": ["In fell stone and thatch", "Thick grey walls and low straw roofs, tied down with ropes and stones against the wind. The herders' town at Shoulder relay is made of these"],
}
GREAT = ["mesa_butte", "rock_arch", "balanced_rock", "cliff_chunk"]
# layers the game lays over a base picture as it draws: no picture of their own, no memory (pixel/library/piece_looks.gd)
LAYERS = [
    ["paint", "Paint", "Seven colours over bare metal and walls", ["green", "yellow", "blue", "red", "cream", "teal", "white"]],
    ["wear", "Wear", "Rust that runs, paint gone pale, sand blown against the foot", ["rust", "dust"]],
    ["stone", "Stone", "What a rock is made of. Its light, beds and cracks stay", ["salt", "chalk", "granite", "basalt", "slate", "rust", "jade"]],
    ["cover", "Cover", "What lies on top of a rock, a little or a lot", ["moss", "snow", "sand"]],
    ["ground", "Ground", "Thirty-two fine surfaces mixed by land: sand, soil, leaves, salt, ash, snow", []],
    ["detail", "Close detail", "Any picture can have a page three times finer for the close view", []],
]
LOOKS = "pixel/looks/looks.json"
LAND = "desert"      # an unlisted natural piece belongs here
# id, name, what it is made of (module ids), the picture (file, atlas or json, rect), what is missing for it to be a real build
BUILDS = [
    ["outrider", "Outrider", ["drive", "steadydrive", "ground_kinds", "floating", "vehiclecare", "turret", "lower", "mast", "seats", "paint", "camp"], "Everything she can do is a part another vehicle can carry"],
    ["burro", "Burro", ["drive", "steadydrive", "mast", "seats", "paint"], "Could borrow the Outrider's lowering"],
    ["rally", "Rally car", ["truckkit", "drivebody", "ground_kinds", "drivehand", "drivethumb", "floating", "vehiclecare", "bodyshadow"], "Four doors, all four wheels driven, a handbrake for slides. The first car to drive by hand"],
    ["truck", "Work truck", ["truckkit", "drivebody", "drivehand", "followroad", "traffic", "floating", "vehiclecare", "bodyshadow"], "Four big ones, nine rounds between Halden and the five generated places"],
    ["pickup", "Pickup", ["truckkit", "drivebody", "drivehand", "followroad", "traffic", "floating", "vehiclecare", "bodyshadow", "encounters"], "Four small ones, each with a driver of their own who can break down and be helped"],
    ["mule", "Mule", ["flight", "shipkind", "shipsys", "shipinside", "autoland", "paint", "repair"], "Already the model for the next ship"],
    ["brask", "Brask", ["flight", "shipkind", "autoland", "paint", "repair"], "Needs its own list of ship systems"],
    ["captain", "The captain", ["walk", "body", "gear", "pack", "fight", "talk", "scan"], "About ninety moves and four outfits"],
    ["crew", "Your crew", ["walk", "body", "squad", "roles", "fight", "talk"], "Seven people, each with their own look"],
    ["resident", "A townsperson", ["placefolk", "clothes", "townsfolk", "talkkits", "talk"], "Twelve outfits and thirty characters so far"],
    ["mill", "Tarrow Mill", ["towngen", "placelook", "placewear", "placefolk", "talkkits", "placebook", "jobs", "factions"], "A timber town in the woods, six people, made by the generator"],
    ["dunecamp", "Duneside camp", ["towngen", "placelook", "placewear", "placefolk", "talkkits", "placebook", "jobs", "factions"], "A trading camp in white plaster, six people, made by the same generator"],
    ["saltworks", "Pale Flats saltworks", ["towngen", "placelook", "placewear", "placefolk", "talkkits", "placebook", "jobs", "factions"], "Salt pans, a barn and a courtyard house in sawn salt, six people, made by the same generator"],
    ["steps", "Steps lookout", ["towngen", "placelook", "placewear", "placefolk", "talkkits", "placebook", "jobs", "factions"], "A stonecutters' town under its own quarry, in banded red sandstone, six people, made by the same generator"],
    ["shoulder", "Shoulder relay", ["towngen", "placelook", "placewear", "placefolk", "talkkits", "placebook", "jobs", "factions"], "A herders' town on the high moor, thatched stone houses and sheepfolds, six people, made by the same generator"],
]
# id, name, state (now = generated already, next = being built, later), what it makes
RECIPES = [
    ["wild", "Stretch of land", "now", "Regions, plants, rocks and trees from a number"],
    ["town", "Town or camp", "now", "A place from its size, purpose and who runs it"],
    ["job", "Job", "now", "Who asks, what is lost, where it is and what it pays"],
    ["person", "Person", "now", "Name, work, home, clothes and daily life"],
    ["vehicle", "Car, pickup or truck", "now", "One more of a kind from a number: its parts, wheels, paint, rust and old knocks"],
    ["ship", "Ship", "next", "A body plus the abilities you pick"],
    ["cave", "Cave", "now", "Halls, drops, flooded ways, a hidden room and what lies there, from a number and a land"],
    ["rock", "Great rock or cliff", "now", "A mesa, arch or cliff from a shape and a number, then any stone and cover"],
    ["biome", "Biome", "later", "Land, plants, weather, buildings and clothes in one pack"],
    ["world", "World", "later", "A story turned into all of the above"],
]


def styled(i, names, items, uses, wide, tall, f):
    base, style = i.split("+")
    return {"name": names.get(base, ""), "kit": "in_" + style, "kind": "styled", "biomes": [style], "tech": "frontier", "uses": uses, "wear": "worn",
            "wide_m": round(wide, 1), "tall_m": round(tall, 1), "walk_in": False, "file": f, "style": style, "base": base}


def put_vehicle(Image, items, atl, names, i, f, kit, lands, uses, wide, tall):
    f = "../library/vehicles/%s.png" % f
    w, h = Image.open(os.path.join(GAME, f)).size
    items[i] = {"name": names.get(i, ""), "kit": kit, "kind": "vehicle" if wide else "part", "biomes": lands, "tech": "frontier", "uses": uses, "wear": "worn", "wide_m": round(wide or w * .03, 1),
                "tall_m": round(tall or h * .03, 1), "walk_in": False, "file": f, "_a": i, "_r": [0, 0, w, h], "_n": [w // 2, h]}
    atl[i] = f


def load():
    names = dict(l.rstrip("\n").split("=", 1) for l in open(os.path.join(HERE, "names.txt")) if "=" in l and l[0] != "#")
    items, atl = {}, {}
    pre = {p: k for k, v in KITS.items() for p in v[1]}
    for f in PIECES:
        d = json.load(open(os.path.join(GAME, f)))
        for a, v in d["atlases"].items():
            atl[a] = v["col"].replace("res://", "")
        for i, p in d["pieces"].items():
            mpp = p.get("m_per_px", d.get("m_per_px", 0.06))
            items[i] = {"name": names.get(i, ""), "kit": pre.get(i.split("_")[0], LAND if p["tech"] == "natural" else "town"), "kind": p["kind"],
                        "biomes": p["biomes"], "tech": p["tech"], "uses": p["mechanics"], "wear": p["wear"],
                        "wide_m": round(p["rect"][2] * mpp, 1), "tall_m": round(p.get("real_height_m", p.get("height_m", 0)), 1),
                        "walk_in": bool(p.get("inside", {}).get("doors")) if isinstance(p.get("inside"), dict) else False,
                        "file": f, "_a": p["atlas"], "_r": p["rect"], "_n": p["anchor"]}
            if i in GREAT:
                items[i]["kit"] = "great"
            if p["kind"] in ("rock", "landmark") and p["tech"] == "natural":
                items[i]["layers"] = ["stone", "cover", "wear"]
            if f.startswith("pixel/extras"):
                items[i]["kit"] = "extras"
                items[i]["base"] = p["of"]
            for b in p["biomes"]:
                if i.split("_")[0] not in pre and i not in GREAT and b in ("forest", "meadow") and "desert" not in p["biomes"]:
                    items[i]["kit"] = "forest"
    d = json.load(open(os.path.join(GAME, LOOKS)))
    for a, v in d["atlases"].items():
        atl[a] = v["col"].replace("res://", "")
    for i, p in d["pieces"].items():
        items[i] = styled(i, names, items, p["mechanics"], p["rect"][2] * p["m_per_px"], p["real_height_m"], LOOKS)
        items[i].update(_a=p["atlas"], _r=p["rect"], _n=p["anchor"])
    from PIL import Image
    import vehicles
    for t, k in vehicles.KINDS.items():
        land, use = TRUCKS[t]
        fr = vehicles.FRAMES[k["frame"]]
        put_vehicle(Image, items, atl, names, "truck_" + t, t, "trucks", [land], [use], fr["half"][0] * 2, fr["top"])
        items["truck_" + t]["parts"] = ["part_" + p for p in k["parts"] + [k["wheel"]]]
        items["truck_" + t]["layers"] = ["paint", "wear"]
    for p in sorted(vehicles.PARTS):
        size = {"car": "cars", "pic": "pickups", "bed": "pickups", "tru": "trucks"}.get(p[:3], "trucks" if p[:7] == "wheel_t" else "pickups" if p[:7] == "wheel_p" else "cars")
        put_vehicle(Image, items, atl, names, "part_" + p, "part_" + p, "vparts", ["any"], ["for " + size], 0, 0)
    mods = []
    for l in open(os.path.join(HERE, "modules.txt")):
        if l[0] == "#" or "|" not in l:
            continue
        c = [x.strip() for x in l.split("|")]
        assert len(c) == 8 and c[2] in ("ready", "work", "skip") and c[3] in ("v1", "v2", "v3"), l
        mods.append(dict(zip(["id", "shelf", "state", "from", "name", "does", "todo", "files"], c)))
    return names, items, atl, mods


def main():
    names, items, atl, mods = load()
    miss = [i for i in items if not items[i]["name"]]
    bases = {x["base"] for x in items.values() if "base" in x}
    gone = [i for i in names if i not in items and i not in bases and not i.startswith(("bld_", "it_"))]
    ids = [m["id"] for m in mods]
    bad = [(b[0], x) for b in BUILDS for x in b[2] if x not in ids]
    lost = [f for m in mods if m["from"] != "v1" for f in m["files"].split() if not os.path.exists(os.path.join(GAME, f))]
    for t, l in (("no name in names.txt", miss), ("named but gone", gone), ("build uses unknown module", bad), ("module file missing", lost), ("same module twice", [i for i, n in Counter(ids).items() if n > 1])):
        if l:
            print("!!", t, l)
    kits = dict(KITS, **{"in_" + k: [v[0], [], v[1]] for k, v in STYLES.items()})
    out = {"items": {i: {k: v for k, v in x.items() if k[0] != "_"} for i, x in sorted(items.items())},
           "kits": {k: {"name": v[0], "about": v[2], "items": sorted(i for i in items if items[i]["kit"] == k)} for k, v in kits.items()},
           "modules": mods, "builds": [dict(zip(["id", "name", "modules", "note"], b)) for b in BUILDS],
           "layers": [dict(zip(["id", "name", "about", "kinds"], l)) for l in LAYERS],
           "recipes": [dict(zip(["id", "name", "state", "makes"], r)) for r in RECIPES]}
    json.dump(out, open(os.path.join(HERE, "library.json"), "w"), indent=0, ensure_ascii=False)
    print(len(items), "items", len(kits), "kits", len(mods), "modules", dict(Counter(m["state"] for m in mods)))
    if len(sys.argv) > 2 and sys.argv[1] == "page":
        import page
        page.make(sys.argv[2], GAME, out, items, atl, sys.argv[3:], lambda *a: styled(a[0], names, items, *a[1:]))
    sys.exit(1 if miss or gone or bad or lost else 0)


main()
