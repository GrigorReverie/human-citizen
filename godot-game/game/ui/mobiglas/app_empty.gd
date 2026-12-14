extends Control
## An app that comes in a later round: the frame keeps its place in the rail so the device already reads whole.

const WHAT := {
	"map": ["Map", "Room, area, planet and system. Opens at the level that fits where you are; only what you have seen is drawn. Caves stay map-free."],
	"journal": ["Journal", "Leads, log, news, laws and codex, in your captain's voice. A lead can point to the map; nothing is marked in the world."],
	"jobs": ["Jobs", "Work you took from boards and people, with pay, place and time."],
	"bag": ["Bag", "On me, pack and the ship's hold, in the compact split view."],
	"ship": ["Ship", "Brask status, fuel, parts and water, who has the controls and the crew's goal: hold course, go to, land, hover."],
	"people": ["People", "Crew, contacts and factions, with trust and what they remember of you."],
}

var mg: MobiGlas
var main: Node3D
var app := ""
var _card: PanelContainer


func build() -> void:
	var w: Array = WHAT.get(app, [app.capitalize(), ""])
	var c: Array = MgStyle.card(w[0])
	_card = c[0]
	var l := MgStyle.label(w[1], 15, MgStyle.a(MgStyle.CREAM, 0.75), 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c[1].add_child(l)
	c[1].add_child(MgStyle.label("Comes in a later round.", 12, MgStyle.a(MgStyle.AMBER, 0.85), 1, true))
	add_child(_card)


func opened() -> void:
	mg.header(MobiGlas.NAMES.get(app, app.to_upper()))


func relayout(sz: Vector2) -> void:
	_card.position = Vector2.ZERO
	_card.custom_minimum_size = Vector2(minf(sz.x, 420.0), 0)
	_card.size = Vector2(minf(sz.x, 420.0), 0)
