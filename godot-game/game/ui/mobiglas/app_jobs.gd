extends Control
## JOBS (mobiGlas round 3, Tim): work and the journal on one screen (it took in the old Journal app).
## Jobs you took, then the journal: word you picked up from people, what you did that people will remember, and
## the people you have met with how they feel about you. All of it is read live from the people system; there is no
## job board in the slice yet, so the jobs list says how work comes your way.

var mg: MobiGlas
var main: Node3D
var _scroll: ScrollContainer
var _col: VBoxContainer
var _key := "-"


func build() -> void:
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 8)
	_scroll.add_child(_col)


func opened() -> void:
	mg.header("JOBS + JOURNAL")
	_key = "-"
	tick(0.0)


func relayout(sz: Vector2) -> void:
	_scroll.position = Vector2.ZERO
	_scroll.size = sz
	_col.custom_minimum_size = Vector2(sz.x - 6.0, 0)


func tick(_dt: float) -> void:
	var people: People = main.people
	var met: Array = []
	for p in people.pad:
		if p.met:
			met.append(p)
	var key := "%d|%d|%d|" % [people.leads.size(), people.deeds.size(), met.size()]
	for p in met:
		key += People.mood(p.tie, p.met)
	if key == _key:
		return
	_key = key
	for c in _col.get_children():
		_col.remove_child(c)
		c.queue_free()
	_col.add_child(MgStyle.head("JOBS", MgStyle.a(MgStyle.AMBER, 0.9)))
	_line("No jobs taken yet. People here sometimes need a hand: hold on them and pick HELP, or ask for RUMOURS.", 0.7)
	_col.add_child(MgStyle.head("WORD AROUND"))
	if people.leads.is_empty():
		_line("Nothing yet.", 0.55)
	for i in range(people.leads.size() - 1, maxi(-1, people.leads.size() - 8), -1):
		var l: Array = people.leads[i]
		_line("%s: “%s”" % [l[0], l[1]], 0.92)
	_col.add_child(MgStyle.head("WHAT YOU DID"))
	if people.deeds.is_empty():
		_line("Nothing people will talk about. Yet.", 0.55)
	for i in range(people.deeds.size() - 1, maxi(-1, people.deeds.size() - 8), -1):
		var d: Dictionary = people.deeds[i]
		var t: Person = people.by_id.get(d["target"])
		_line("You %s %s." % [d["verb"], t.first if t else "someone"], 0.92)
	_col.add_child(MgStyle.head("PEOPLE YOU MET"))
	if met.is_empty():
		_line("No one on Halden yet. Tap someone near you to say hello.", 0.55)
	for p in met:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var n := MgStyle.label(p.pname, 15, MgStyle.CREAM, 1)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		var md := People.mood(p.tie, p.met)
		h.add_child(MgStyle.label(md, 14, MgStyle.AMBER if p.tie >= 10.0 else (MgStyle.BLOOD if p.tie <= -10.0 else MgStyle.a(MgStyle.CREAM, 0.7)), 1, true))
		_col.add_child(h)


func _line(t: String, alpha: float) -> void:
	var l := MgStyle.label(t, 15, MgStyle.a(MgStyle.CREAM, alpha), 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(l)
