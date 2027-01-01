class_name ScanKinds
extends RefCounted
## What a scan can look for (Grigor 2027-01-01: "I should be able to select what scanning I want to do ... and it should be
## applicable for all scanning"), and what each way of scanning can do. Data only: V3Scan (pixel/play/v3_scan.gd) runs it,
## V3ScanUI (pixel/ui/v3_scan_ui.gd) draws it. A new kind is one more line here and one gather function there.

## id, name, icon, colour, what it finds (the small line in the choice)
const KINDS := [
	{"id": "ore", "name": "Resources", "icon": "pick", "col": Color("ffd166"), "what": "ore, water, scrap"},
	{"id": "place", "name": "Places", "icon": "waypoint", "col": Color("f4f1ea"), "what": "sites and landmarks"},
	{"id": "life", "name": "Life", "icon": "person", "col": Color("ff8f9e"), "what": "people and animals"},
	{"id": "weather", "name": "Weather", "icon": "weather", "col": Color("8fd3ff"), "what": "what is coming"},
	{"id": "tech", "name": "Machines", "icon": "chip", "col": Color("a8ec6a"), "what": "ships, trucks, power"},
	{"id": "under", "name": "Underground", "icon": "cave", "col": Color("c9a8ff"), "what": "caves, buried things"},
]

## ways of scanning. cost: charges; ahead: s of weather it sees; sharp: how much finer its first look is (x);
## fill: charges a second while this is what he scans with
const WAYS := {
	"foot": {"cost": 1, "ahead": 90.0, "fine": 1.0, "fill": 0.13},
	"hand": {"cost": 0, "ahead": 90.0, "fine": 0.5, "fill": 0.13},
	"beacon": {"cost": 0, "ahead": 180.0, "fine": 0.7, "fill": 0.13},
	"rover": {"cost": 1, "ahead": 300.0, "fine": 1.0, "fill": 0.2},
	"mast": {"cost": 2, "ahead": 600.0, "fine": 0.8, "fill": 0.2},
	"ship": {"cost": 1, "ahead": 600.0, "fine": 1.0, "fill": 0.2},
}
const CHARGES := 4

## the forecast strip: weather id -> [words, colour]
const SKY := {"calm": ["Calm", Color("6f8796")], "sand": ["Sandstorm", Color("d9a25f")], "rain": ["Rain", Color("7fb6e6")], "pour": ["Downpour", Color("5d8fe0")],
	"fog": ["Fog", Color("c3ccd2")], "snow": ["Snowfall", Color("eef4f8")], "blizzard": ["Blizzard", Color("b9d2ee")]}

## what lies buried out in the land (V3Scan: one square of CACHE_M in two has something): name, what is in it
const CACHE_M := 300.0
const CACHES := [
	{"name": "Buried supply box", "items": {"meal": 2, "water": 1}},
	{"name": "Buried tool box", "items": {"cell": 2, "chalk": 2, "patch": 1}},
	{"name": "Old field kit", "items": {"medkit": 1, "flask": 1}},
	{"name": "Lost power coil", "items": {"coil": 1, "fuse": 2}},
	{"name": "Buried scrap", "items": {"scrap": 1, "clamp": 2}},
	{"name": "First-wave plate", "items": {"tablet": 1}},
	{"name": "Smuggler's tin", "items": {"ammo": 2, "medkit": 1}},
]


static func of(id: String) -> Dictionary:
	for k in KINDS:
		if k["id"] == id:
			return k
	return KINDS[1]
