class_name Clues
extends RefCounted
## Tips and rumours as clues (project rule: they are words only, never map markers). A clue names a place in a
## person's own words. Asking around gives the next clue he does not have yet from someone who likes him enough.
## The captain's clue list is read by the JOBS journal (people.leads has the same pairs) and by map discovery as
## "hints" (batch 7), which can only ever shade a rough area, never drop a pin.

const ALL := [
	{"id": "cave", "place": "cave", "text": "Behind the red rock on the west side there is a cave. Cold air comes out of it at dawn."},
	{"id": "pond", "place": "pond", "text": "The seep pond past the south edge never dries. The mud there will take a boot."},
	{"id": "forest", "place": "forest", "text": "Past the northern ridge the old survey marks a valley with a river. Tarrow Vale."},
	{"id": "camp", "place": "camp", "text": "Surveyors keep a camp out beyond the western flats. They pay well for runs."},
	{"id": "wreck", "place": "wreck", "text": "Something came down hard east of the fuel lines, years back. Nobody goes there."},
]

var known: Array = []            # clue ids he has heard
var told_by := {}                # clue id -> first name


func next_for(p: Person) -> Dictionary:
	if p.tie <= -10.0:
		return {}
	for c in ALL:
		if not known.has(c["id"]):
			return c
	return {}


func learn(c: Dictionary, from: String) -> void:
	if not known.has(c["id"]):
		known.append(c["id"])
		told_by[c["id"]] = from


func hint_places() -> Array:
	var out := []
	for c in ALL:
		if known.has(c["id"]):
			out.append(c["place"])
	return out
