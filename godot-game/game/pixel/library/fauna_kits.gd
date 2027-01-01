class_name FaunaKits
extends RefCounted
## The animals of a planet, as data (01-01, Grigor: "work out animals and all sorts of things of that sort ... anything
## that is like a lizard size and above"). pixel/fauna.gd sets them out and lets them live; the pictures are drawn by
## blender/pixel_fauna (kinds.py) and travel in one pack a land, "outfit_fauna_<pack>". Another planet = other LANDS lists.
##
## KINDS  one, many   what a scan calls one of them, and a group
##        does, note  what Kaia says about them, and what he gets by reading the echo himself
##        herd        how many go together
##        body        walk (on legs, over land), crawl (lizards: still, then a dash), wade (birds that stand in the shallows and
##                    take wing), sky (always in the air), flock (bright birds that cross over together), hop, sea (comes up
##                    to breathe)
##        mood        shy (runs), calm (walks off, runs if pressed), bold (warns, then charges), hunt (hunts PREY, keeps clear of him)
##        pace        walking, running (m/s)      near   metres at which he is too close when he stands upright
##        where       land (dry ground), steep, shore, bank (the water's edge), wet (in the shallows), deep, any
##        when        day, night or any           hide   metres of it that stand under the water when it lies in wait
## LANDS  [kind, how likely in a square of 128 m where there is a lot of life]

const KINDS := {
	"reedhorn": {"one": "Reedhorn", "many": "Reedhorn herd", "does": "grazing", "note": "Quick as anything. They go first, and the others follow them.", "pack": "grass", "herd": [7, 14], "body": "walk", "mood": "shy", "pace": [1.1, 11.0], "near": 17.0, "where": "land"},
	"drumback": {"one": "Drumback", "many": "Drumback herd", "does": "grazing", "note": "You feel them through the ground before you see them. Don't get between them and a calf.", "pack": "grass", "herd": [8, 16], "body": "walk", "mood": "bold", "pace": [0.9, 8.5], "near": 11.0, "where": "land", "hurt": 0.16},
	"tallneck": {"one": "Tallneck", "many": "Tallnecks", "does": "pulling leaves off the high branches", "note": "They see trouble coming from a kilometre away.", "pack": "grass", "herd": [2, 5], "body": "walk", "mood": "calm", "pace": [1.3, 8.0], "near": 12.0, "where": "land"},
	"strider": {"one": "Strider", "many": "Striders", "does": "picking at seeds", "note": "Can't fly. Doesn't need to.", "pack": "grass", "herd": [2, 6], "body": "walk", "mood": "shy", "pace": [1.2, 12.0], "near": 18.0, "where": "land"},
	"goldhound": {"one": "Gold hound", "many": "Gold hound pack", "does": "looking for something to chase", "note": "They run a herd until one of it tires. People they leave alone.", "pack": "grass", "herd": [4, 7], "body": "walk", "mood": "hunt", "pace": [1.5, 11.8], "near": 15.0, "where": "land", "prey": ["reedhorn", "drumback", "strider"]},
	"woolhorn": {"one": "Woolhorn", "many": "Woolhorn family", "does": "ploughing the snow aside for what grows under it", "note": "Calm as a hill, until you crowd a young one.", "pack": "snow", "herd": [3, 7], "body": "walk", "mood": "bold", "pace": [0.9, 6.0], "near": 11.0, "where": "land", "hurt": 0.24},
	"palewolf": {"one": "Pale wolf", "many": "Pale wolf pack", "does": "on the move", "note": "They have seen you already.", "pack": "snow", "herd": [4, 7], "body": "walk", "mood": "hunt", "pace": [1.5, 11.0], "near": 16.0, "where": "land", "prey": ["snowhare", "woolhorn", "moorhare", "crownhind"]},
	"snowhare": {"one": "Snow hare", "many": "Snow hares", "does": "sitting tight", "note": "Only the ear tips give them away.", "pack": "snow", "herd": [1, 4], "body": "walk", "mood": "shy", "pace": [0.8, 9.5], "near": 8.0, "where": "land"},
	"greywader": {"one": "Grey wader", "many": "Grey waders", "does": "fishing", "note": "Stands still for an hour, strikes once.", "pack": "wetland", "herd": [1, 4], "body": "wade", "mood": "shy", "pace": [0.5, 9.0], "near": 15.0, "where": "wet"},
	"mudback": {"one": "Mudback", "many": "Mudback pod", "does": "soaking", "note": "Looks slow. Isn't. Keep well back.", "pack": "wetland", "herd": [3, 7], "body": "walk", "mood": "bold", "pace": [0.8, 7.5], "near": 12.0, "where": "bank", "hurt": 0.26},
	"logjaw": {"one": "Logjaw", "many": "Logjaws", "does": "lying very still", "note": "If a log has eyes, walk round it.", "pack": "wetland", "herd": [1, 2], "body": "crawl", "mood": "bold", "pace": [0.5, 7.0], "near": 5.5, "where": "bank", "hide": 0.20, "hurt": 0.30},
	"reedfrog": {"one": "Reed frog", "many": "Reed frogs", "does": "in the reeds", "note": "One jump and it is gone.", "pack": "wetland", "herd": [2, 5], "body": "hop", "mood": "shy", "pace": [0.6, 2.4], "near": 3.0, "where": "bank"},
	"shalebuck": {"one": "Shalebuck", "many": "Shalebuck herd", "does": "grazing", "note": "They bolt at about fifteen paces.", "pack": "desert", "herd": [4, 9], "body": "walk", "mood": "shy", "pace": [1.1, 9.5], "near": 15.0, "where": "land"},
	"sandmonitor": {"one": "Sand monitor", "many": "Sand monitors", "does": "warming up on the stones", "note": "All tongue and tail. Harmless, unless you're an egg.", "pack": "desert", "herd": [1, 2], "body": "crawl", "mood": "shy", "pace": [0.6, 5.0], "near": 6.0, "where": "land", "when": "day"},
	"dustfox": {"one": "Dust fox", "many": "Dust foxes", "does": "listening for mice", "note": "Ears like that hear a beetle walk.", "pack": "desert", "herd": [1, 2], "body": "walk", "mood": "shy", "pace": [1.2, 9.0], "near": 11.0, "where": "land"},
	"dunewalker": {"one": "Dune walker", "many": "Dune walker line", "does": "crossing the sand one behind the other", "note": "Follow them far enough and you find water.", "pack": "dunes", "herd": [3, 8], "body": "walk", "mood": "calm", "pace": [1.3, 6.5], "near": 9.0, "where": "land", "line": true},
	"sidewinder": {"one": "Sidewinder", "many": "Sidewinders", "does": "half under the sand", "note": "Mind your ankles.", "pack": "dunes", "herd": [1, 1], "body": "crawl", "mood": "bold", "pace": [0.5, 2.6], "near": 2.4, "where": "land", "hurt": 0.08, "bite": true},
	"rosewader": {"one": "Rose wader", "many": "Rose wader flock", "does": "sifting the brine", "note": "Walk up slowly and you'll see them all go at once.", "pack": "salt", "herd": [18, 40], "body": "wade", "mood": "shy", "pace": [0.5, 11.0], "near": 18.0, "where": "flat"},
	"cliffgoat": {"one": "Cliff goat", "many": "Cliff goats", "does": "up where nothing else stands", "note": "Where a goat stands, a boot can too. Mostly.", "pack": "canyon", "herd": [3, 8], "body": "walk", "mood": "calm", "pace": [1.0, 7.5], "near": 11.0, "where": "steep"},
	"plateback": {"one": "Plateback", "many": "Platebacks", "does": "sunning itself", "note": "Curls up if you catch it. You won't.", "pack": "canyon", "herd": [1, 3], "body": "crawl", "mood": "shy", "pace": [0.5, 3.6], "near": 4.5, "where": "land", "when": "day"},
	"skyhook": {"one": "Red condor", "many": "Red condors", "does": "turning on the warm air", "note": "If they circle low, something down there is finished.", "pack": "canyon", "herd": [2, 4], "body": "sky", "mood": "calm", "pace": [9.0, 9.0], "near": 0.0, "where": "any", "high": [12, 20], "ring": [13, 26], "when": "day"},
	"shagox": {"one": "Shag ox", "many": "Shag ox herd", "does": "chewing into the wind", "note": "The hair keeps the rain out. The horns keep you out.", "pack": "high", "herd": [4, 10], "body": "walk", "mood": "bold", "pace": [0.8, 7.0], "near": 8.5, "where": "land", "hurt": 0.2},
	"moorhare": {"one": "Moor hare", "many": "Moor hares", "does": "sitting tight", "note": "It lets you nearly step on it, then it's away.", "pack": "high", "herd": [1, 4], "body": "walk", "mood": "shy", "pace": [0.8, 9.5], "near": 7.0, "where": "land"},
	"moorhawk": {"one": "Moor hawk", "many": "Moor hawks", "does": "hanging on the wind", "note": "Watch it drop.", "pack": "high", "herd": [1, 2], "body": "sky", "mood": "calm", "pace": [6.0, 6.0], "near": 0.0, "where": "any", "high": [7, 13], "ring": [9, 18], "when": "day"},
	"crowndeer": {"one": "Crown deer", "many": "Crown deer", "does": "listening", "note": "The stag stands nearest you. That's on purpose.", "pack": "forest", "herd": [1, 1], "body": "walk", "mood": "shy", "pace": [1.1, 10.0], "near": 16.0, "where": "land", "with": ["crownhind", 2, 5]},
	"crownhind": {"one": "Crown hind", "many": "Crown deer", "does": "listening", "note": "No antlers, better ears.", "pack": "forest", "herd": [2, 5], "body": "walk", "mood": "shy", "pace": [1.1, 10.0], "near": 16.0, "where": "land"},
	"bristleback": {"one": "Bristleback", "many": "Bristlebacks", "does": "turning over the leaves", "note": "Short temper, hard head.", "pack": "forest", "herd": [2, 6], "body": "walk", "mood": "bold", "pace": [1.1, 8.0], "near": 7.5, "where": "land", "hurt": 0.14},
	"duskowl": {"one": "Dusk owl", "many": "Dusk owls", "does": "hunting without a sound", "note": "You only ever see it after it has seen you.", "pack": "forest", "herd": [1, 1], "body": "sky", "mood": "calm", "pace": [5.0, 5.0], "near": 0.0, "where": "any", "high": [5, 9], "ring": [14, 30], "when": "night"},
	"saddleturtle": {"one": "Saddle turtle", "many": "Saddle turtles", "does": "in no hurry", "note": "Older than any of us, I'd say.", "pack": "coast", "herd": [1, 4], "body": "crawl", "mood": "calm", "pace": [0.18, 0.3], "near": 1.6, "where": "shore"},
	"shoreseal": {"one": "Shore seal", "many": "Shore seals", "does": "sleeping it off", "note": "They smell exactly like you'd think.", "pack": "coast", "herd": [3, 9], "body": "walk", "mood": "calm", "pace": [0.5, 1.8], "near": 6.0, "where": "shore", "lazy": true},
	"seagull": {"one": "Gull", "many": "Gulls", "does": "waiting for somebody to drop something", "note": "They will have your lunch.", "pack": "coast", "herd": [4, 12], "body": "wade", "mood": "shy", "pace": [0.6, 8.5], "near": 8.0, "where": "shore"},
	"deepback": {"one": "Deepback", "many": "Deepbacks", "does": "coming up for air", "note": "Fourteen metres of it, and that's only the back.", "pack": "coast", "herd": [1, 4], "body": "sea", "mood": "calm", "pace": [2.2, 2.2], "near": 0.0, "where": "deep"},
	"shadecat": {"one": "Shade cat", "many": "Shade cats", "does": "watching", "note": "Don't run. Back away.", "pack": "jungle", "herd": [1, 1], "body": "walk", "mood": "bold", "pace": [1.2, 11.5], "near": 9.0, "where": "land", "hurt": 0.3, "prey": ["leaper", "crownhind"]},
	"leaper": {"one": "Leaper", "many": "Leaper troop", "does": "arguing over fruit", "note": "Gold heads, quick hands. Count your gear.", "pack": "jungle", "herd": [4, 9], "body": "walk", "mood": "shy", "pace": [1.0, 7.5], "near": 9.0, "where": "land", "sits": true, "climbs": true},
	"flarebird": {"one": "Flarebird", "many": "Flarebirds", "does": "crossing over", "note": "Same sky, same hour, every day. You could set a clock by them.", "pack": "jungle", "herd": [3, 8], "body": "flock", "mood": "calm", "pace": [8.5, 8.5], "near": 0.0, "where": "any", "high": [9, 14], "ring": [45, 80], "when": "day"},
	"crestback": {"one": "Crestback", "many": "Crestbacks", "does": "pretending to be a branch", "note": "Eats leaves. Looks like it doesn't.", "pack": "jungle", "herd": [1, 2], "body": "crawl", "mood": "shy", "pace": [0.5, 4.2], "near": 4.5, "where": "land"},
	"ashlizard": {"one": "Ember lizard", "many": "Ember lizards", "does": "soaking up the heat", "note": "The cracks glow because it's as hot inside as the rock it lies on.", "pack": "lava", "herd": [2, 6], "body": "crawl", "mood": "shy", "pace": [0.5, 4.0], "near": 4.5, "where": "land"},
}

const LANDS := {
	"desert": [["shalebuck", 0.16], ["sandmonitor", 0.34], ["dustfox", 0.16], ["skyhook", 0.05]],
	"dunes": [["dunewalker", 0.13], ["sidewinder", 0.30], ["dustfox", 0.08], ["sandmonitor", 0.10]],
	"salt": [["rosewader", 0.20], ["seagull", 0.05]],
	"canyon": [["cliffgoat", 0.30], ["plateback", 0.36], ["skyhook", 0.15], ["dustfox", 0.06]],
	"high": [["shagox", 0.22], ["moorhare", 0.34], ["moorhawk", 0.20], ["cliffgoat", 0.06]],
	"forest": [["crowndeer", 0.24], ["bristleback", 0.18], ["duskowl", 0.30], ["moorhare", 0.10], ["palewolf", 0.03]],
	"grass": [["reedhorn", 0.34], ["drumback", 0.26], ["tallneck", 0.14], ["strider", 0.14], ["goldhound", 0.08], ["moorhawk", 0.10]],
	"snow": [["woolhorn", 0.15], ["snowhare", 0.34], ["palewolf", 0.08]],
	"wetland": [["greywader", 0.42], ["mudback", 0.20], ["logjaw", 0.30], ["reedfrog", 0.50], ["moorhawk", 0.05]],
	"coast": [["saddleturtle", 0.28], ["shoreseal", 0.22], ["seagull", 0.44]],        # (the beaches of every land)
	"sea": [["deepback", 0.05]],
	"jungle": [["leaper", 0.36], ["flarebird", 0.30], ["crestback", 0.30], ["shadecat", 0.07], ["reedfrog", 0.16]],
	"lava": [["ashlizard", 0.42], ["skyhook", 0.05]],
}
const MIX := {"grass": ["drumback", "reedhorn"]}           # these graze among each other: one kind's herd often stands by the other's

## lands whose dusk is full of fireflies
const FIREFLIES := ["forest", "wetland", "jungle"]


static func pack(kind: String) -> String:
	return "fauna_" + String(KINDS[kind]["pack"])


static func packs() -> Dictionary:
	var out := {}
	for k in KINDS:
		out[pack(k)] = out.get(pack(k), []) + [k]
	return out


static func words(kind: String, n: int) -> String:
	return String(KINDS[kind]["many" if n > 1 else "one"])


## "Lives in the grassland and the highlands." for the field guide
static func home(kind: String) -> String:
	const AT := {"desert": "the stone desert", "dunes": "the dunes", "salt": "the salt flats", "canyon": "the red canyons", "high": "the highlands", "forest": "the forests", "grass": "the grassland",
		"snow": "the snow", "wetland": "the wetlands", "coast": "the shores", "sea": "the open sea", "jungle": "the jungle", "lava": "the lava fields"}
	var at := []
	for l in LANDS:
		for e in LANDS[l]:
			if e[0] == kind and (at.is_empty() or float(e[1]) >= 0.10):
				at.append(AT[l])
	if at.is_empty() and kind == "crownhind":
		at = [AT["forest"]]
	return ("Lives on %s." if at[0] in [AT["coast"], AT["salt"], AT["lava"], AT["grass"]] else "Lives in %s.") % " and ".join(at.slice(0, 2)) if not at.is_empty() else ""
