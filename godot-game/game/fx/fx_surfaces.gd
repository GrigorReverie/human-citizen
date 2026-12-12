class_name FxSurfaces
## Ground types and worlds for the special effects. One table drives prints, puffs, puddles and how
## long marks last. Rules carried over from the HTML game (pQ_feet / pFX_puffs / pT_wx), lifetimes
## lengthened because the Godot build can hold more prints.
##
## print   how dark a fresh boot print is (0 = hard ground, no print)
## relief  how deep it reads (rim shadow / highlight)
## life    seconds a print lasts in calm, dry, mild air (0 = for ever)
## wind    wear per second for each m/s of wind above 4 m/s
## rain    wear per second in full rain
## hold    how much rain water a print can hold (0 = drains away)
## puff    what a step throws up: dust, sand, flake, splat, powder, vac, none
## carry   steps of dirt the boots carry onto hard ground afterwards
## frost   wear multiplier below 0 C (frost holds the print)
## col     greybox ground colour (labs + print tint)

const TABLE := {
	&"hard": {"label": "Paving", "print": 0.0, "relief": 0.0, "life": 0.0, "wind": 0.0, "rain": 0.0, "hold": 0.0,
		"puff": &"none", "amt": 0.0, "carry": 0, "frost": 1.0, "col": Color("9a968e"), "dust": Color("b9a78e")},
	&"dust": {"label": "Dust", "print": 0.36, "relief": 0.55, "life": 150.0, "wind": 0.006, "rain": 0.02, "hold": 0.3,
		"puff": &"dust", "amt": 1.0, "carry": 5, "frost": 0.5, "col": Color("b98f66"), "dust": Color("e6cfae")},
	&"sand": {"label": "Sand", "print": 0.32, "relief": 0.75, "life": 240.0, "wind": 0.008, "rain": 0.012, "hold": 0.0,
		"puff": &"sand", "amt": 0.7, "carry": 3, "frost": 0.4, "col": Color("cdb07c"), "dust": Color("efdcb6")},
	&"salt": {"label": "Salt crust", "print": 0.24, "relief": 0.35, "life": 900.0, "wind": 0.0, "rain": 0.004, "hold": 0.5,
		"puff": &"flake", "amt": 0.4, "carry": 2, "frost": 0.6, "col": Color("d9d4c8"), "dust": Color("f0ece2")},
	&"mud": {"label": "Mud", "print": 0.5, "relief": 0.95, "life": 600.0, "wind": 0.0, "rain": 0.006, "hold": 1.0,
		"puff": &"splat", "amt": 0.6, "carry": 8, "frost": 0.12, "col": Color("6e5a48"), "dust": Color("4a3a2e")},
	&"snow": {"label": "Snow", "print": 0.3, "relief": 1.0, "life": 900.0, "wind": 0.004, "rain": 0.03, "hold": 0.0,
		"puff": &"powder", "amt": 0.6, "carry": 3, "frost": 0.15, "col": Color("e6eaf0"), "dust": Color("f6f8fc")},
	&"regolith": {"label": "Moon dust", "print": 0.46, "relief": 1.0, "life": 0.0, "wind": 0.0, "rain": 0.0, "hold": 0.0,
		"puff": &"vac", "amt": 1.0, "carry": 6, "frost": 1.0, "col": Color("8f8d89"), "dust": Color("d6d4cf")},
	# traces the boots leave on hard ground (not ground types a place can have)
	&"trace_wet": {"label": "Wet print", "print": 0.3, "relief": 0.0, "life": 45.0, "wind": 0.002, "rain": 0.3, "hold": 0.0,
		"puff": &"none", "amt": 0.0, "carry": 0, "frost": 0.05, "col": Color("5a5a5c"), "dust": Color.WHITE},
	&"trace_dirt": {"label": "Dirt print", "print": 0.3, "relief": 0.0, "life": 240.0, "wind": 0.004, "rain": 0.08, "hold": 0.0,
		"puff": &"none", "amt": 0.0, "carry": 0, "frost": 1.0, "col": Color("6e5a48"), "dust": Color.WHITE},
}
const ORDER: Array[StringName] = [&"hard", &"dust", &"sand", &"salt", &"mud", &"snow", &"regolith", &"trace_wet", &"trace_dirt"]

## g from size and density (project rule): Tessaly 7.4, Pell 1.6. air 0 = vacuum.
const WORLDS := {
	&"tessaly": {"label": "Tessaly", "g": 7.4, "air": 1.0, "ground": &"dust"},
	&"pell": {"label": "Pell", "g": 1.6, "air": 0.0, "ground": &"regolith"},
}


static func get_s(s: StringName) -> Dictionary:
	return TABLE.get(s, TABLE[&"dust"])


static func index(s: StringName) -> int:
	return maxi(ORDER.find(s), 0)
