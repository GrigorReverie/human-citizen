class_name CaveWords
extends RefCounted
## What is found and said in a generated cave (12-31), one set per kind of land. A set tells one small story, so it is used
## in one cave only (V3Cave asks for it by the cave's own land); a second cave in the same land needs a set of its own.
## in / again = walking in; heart, hidden, ends, pit = what lies at the plan's places ([title, items, words])

const SETS := {
	"wood": {
		"in": "%s. The air smells of leaf mould, and roots as thick as your arm come down through the roof. No signal under the rock.",
		"ends": [
			["A dry bed", {"meal": 1, "cell": 1}, "A bedroll, a ring of stones, a tin plate scoured clean. Tallies on the wall: nineteen days. Whoever slept here kept the place neat, and left a cell and a tin for the next one."],
			["Sawyer's crate", {"rope": 1, "chalk": 1}, "A mill crate, stencil still readable: TARROW No. 2. Rope, chalk, and a note in pencil: 'If the water is up, wait. It goes down by morning. It always has.'"],
		],
		"heart": ["Where the roots drink", {"sample": 1}, "The biggest tree on the hill must stand right over this. Its roots fan out over the rock to a wet hollow, and pale fungus grows along every one of them. You take a cutting in a sample bag. Somebody will want to know what it lives on."],
		"hidden": ["Tin box", {"medkit": 1, "sample": 1}, "A tin box, rusted shut and then prised open, many times. Inside, a child's drawings of the way in, every bend in the right place, and on the last one: 'nobody finds us here'. The dates are forty years old. Under them somebody grown has put a med kit."],
		"pit": ["Bottom of the pit", {"cell": 1, "sample": 1}, "Leaves, a deer's antler, and a sawyer's lamp that fell a long time ago. Its cell still holds a charge."],
	},
	"salt": {
		"in": "%s. The walls are salt, clean and cold, and they give your light back from every side. No signal under the flats.",
		"ends": [
			["Cutter's tools", {"chalk": 2}, "Two picks worn down to stubs and a box of wedges. The last cut in the wall is half made. They laid the tools down straight, the way people do when they mean to come back after supper."],
			["Salt crate", {"meal": 1, "o2can": 1}, "A crate of the saltworks' first years. The meal is packed in salt and will outlive you. An air can, never opened, with a tag: 'low hall, two breaths then out'."],
		],
		"heart": ["The ember bed", {"sample": 1}, "Cubes of salt as big as stools, grown into each other, and deep inside them a light like a coal that will not go out. It's cool to the touch. You break off a corner the size of a die, and it goes on glowing in your hand."],
		"hidden": ["The cutters' lamp", {"lamp": 1, "sample": 1}, "A lamp on a block of salt, with stubs of candle round it. Eleven names are scratched in the wall above, and one is underlined. Every one of the candles was lit on a different day."],
		"pit": ["Bottom of the pit", {"medkit": 1, "rope": 1}, "The shaft the cutters gave up on. A med kit and a good rope hang from a wedge, out of the damp, left for whoever fell in after them."],
	},
}


static func set_for(land: String) -> Dictionary:
	return SETS.get(land, {})
