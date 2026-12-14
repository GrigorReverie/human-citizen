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
## sink    how far a standing walker sinks in (m): deep snow to the shin, mud over the ankle
## slow    walking speed kept while wading through it (1 = no drag)
## suck    how hard the ground holds the foot as it lifts (mud)

const TABLE := {
	&"hard": {"label": "Paving", "print": 0.0, "relief": 0.0, "life": 0.0, "wind": 0.0, "rain": 0.0, "hold": 0.0,
		"puff": &"none", "amt": 0.0, "carry": 0, "frost": 1.0, "sink": 0, "slow": 1, "suck": 0, "col": Color("9a968e"), "dust": Color("b9a78e")},
	&"dust": {"label": "Dust", "print": 0.36, "relief": 0.55, "life": 150.0, "wind": 0.006, "rain": 0.02, "hold": 0.3,
		"puff": &"dust", "amt": 1.0, "carry": 5, "frost": 0.5, "sink": 0.02, "slow": 1, "suck": 0, "col": Color("b98f66"), "dust": Color("e6cfae")},
	&"sand": {"label": "Sand", "print": 0.32, "relief": 0.75, "life": 240.0, "wind": 0.008, "rain": 0.012, "hold": 0.0,
		"puff": &"sand", "amt": 0.7, "carry": 3, "frost": 0.4, "sink": 0.05, "slow": 0.88, "suck": 0, "col": Color("cdb07c"), "dust": Color("efdcb6")},
	&"salt": {"label": "Salt crust", "print": 0.24, "relief": 0.35, "life": 900.0, "wind": 0.0, "rain": 0.004, "hold": 0.5,
		"puff": &"flake", "amt": 0.4, "carry": 2, "frost": 0.6, "sink": 0.0, "slow": 1, "suck": 0, "col": Color("d9d4c8"), "dust": Color("f0ece2")},
	&"mud": {"label": "Mud", "print": 0.5, "relief": 0.95, "life": 600.0, "wind": 0.0, "rain": 0.006, "hold": 1.0,
		"puff": &"splat", "amt": 0.6, "carry": 8, "frost": 0.12, "sink": 0.2, "slow": 0.5, "suck": 1.0, "col": Color("6e5a48"), "dust": Color("4a3a2e")},
	&"snow": {"label": "Snow", "print": 0.3, "relief": 1.0, "life": 900.0, "wind": 0.004, "rain": 0.03, "hold": 0.0,
		"puff": &"powder", "amt": 0.6, "carry": 3, "frost": 0.15, "sink": 0.4, "slow": 0.45, "suck": 0.15, "col": Color("e6eaf0"), "dust": Color("f6f8fc")},
	&"regolith": {"label": "Moon dust", "print": 0.46, "relief": 1.0, "life": 0.0, "wind": 0.0, "rain": 0.0, "hold": 0.0,
		"puff": &"vac", "amt": 1.0, "carry": 6, "frost": 1.0, "sink": 0.04, "slow": 1, "suck": 0, "col": Color("8f8d89"), "dust": Color("d6d4cf")},
	# forest ground (mechanics library 2026-12-14, for the mountain forest valley): needle litter takes a faint
	# soft print and throws nothing up; river gravel takes no print and kicks a little grit
	&"litter": {"label": "Needle litter", "print": 0.18, "relief": 0.4, "life": 300.0, "wind": 0.001, "rain": 0.01, "hold": 0.2,
		"puff": &"none", "amt": 0.0, "carry": 1, "frost": 0.4, "sink": 0.03, "slow": 0.97, "suck": 0, "col": Color("6b5a3e"), "dust": Color("8a7454")},
	&"gravel": {"label": "Gravel", "print": 0.0, "relief": 0.0, "life": 0.0, "wind": 0.0, "rain": 0.0, "hold": 0.0,
		"puff": &"sand", "amt": 0.2, "carry": 0, "frost": 1.0, "sink": 0.0, "slow": 0.95, "suck": 0, "col": Color("8e8a80"), "dust": Color("b4ada0")},
	# traces the boots leave on hard ground (not ground types a place can have)
	&"trace_wet": {"label": "Wet print", "print": 0.3, "relief": 0.0, "life": 45.0, "wind": 0.002, "rain": 0.3, "hold": 0.0,
		"puff": &"none", "amt": 0.0, "carry": 0, "frost": 0.05, "sink": 0, "slow": 1, "suck": 0, "col": Color("5a5a5c"), "dust": Color.WHITE},
	&"trace_dirt": {"label": "Dirt print", "print": 0.3, "relief": 0.0, "life": 240.0, "wind": 0.004, "rain": 0.08, "hold": 0.0,
		"puff": &"none", "amt": 0.0, "carry": 0, "frost": 1.0, "sink": 0, "slow": 1, "suck": 0, "col": Color("6e5a48"), "dust": Color.WHITE},
}
const ORDER: Array[StringName] = [&"hard", &"dust", &"sand", &"salt", &"mud", &"snow", &"regolith", &"trace_wet", &"trace_dirt", &"litter", &"gravel"]

## The worlds live in the mechanics library now (mechanics/world_rules.gd: g, air, temperature, liquids).
const WORLDS := WorldRules.PROFILES


static func get_s(s: StringName) -> Dictionary:
	return TABLE.get(s, TABLE[&"dust"])


static func index(s: StringName) -> int:
	return maxi(ORDER.find(s), 0)
