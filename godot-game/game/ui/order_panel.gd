class_name OrderPanel
extends Control
## The staged order, ported from the crew squad demo (Grigor 2026-12-15 07:10Z: "I want the same controls ... I just
## don't like the way [the current one] works"). Hold on a spot and drag with crew selected: the spot, the way they
## will face and the line they will stand in are drawn, and this panel comes up. Nothing moves until GO.
##   THEN, once there:  Hold, Guard, Look, Scan, Hunt  (More: Watch, Cover, Ship)
##   Settings:          Stance, Formation, Fire rule, Careful
## A tap anywhere else in the world cancels it. Look A: dark glass, cream hairlines, amber for the lit one.
## The demo's Sample and Fix are left out: the game has no finds to sample or fix yet.

const THEN1 := [["hold", "Hold"], ["guard", "Guard"], ["look", "Look"], ["scan", "Scan"], ["hunt", "Hunt"]]
const THEN2 := [["watch", "Watch"], ["cover", "Cover"], ["ship", "Ship"]]
const STANCES := [["relaxed", "Relaxed"], ["sneak", "Sneak"], ["combat", "Combat"]]
const FORMS := [["line", "Line"], ["column", "Column"], ["wedge", "Wedge"], ["spread", "Spread"]]
const ROES := [["hold", "Hold fire"], ["return", "Return"], ["will", "At will"]]
const SAY := {
	"guard": "Going to hold the spot and guard it.",
	"watch": "Going to watch from there.",
	"look": "Going to look around there.",
	"scan": "Going to scan there.",
	"hunt": "Going to clear that area.",
	"cover": "Going to take cover there.",
	"ship": "Going there, then back to the ship.",
}

static var form := "line"        # the formation and Careful stay as he last set them
static var careful := false

var main: Node3D
var hud
var panel: PanelContainer
var col: VBoxContainer
var P := {}                      # the staged order: {m, p, face, sp, sel, act, stance, roe, pg}


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MgStyle.box(MgStyle.GLASS, MgStyle.a(MgStyle.CREAM, MgStyle.LINE_A), 1, 10))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.gui_input.connect(func(_ev): panel.accept_event())      # a finger on the panel is never a walk
	add_child(panel)
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 8)
	panel.add_child(pad)
	col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	pad.add_child(col)


func _process(_d: float) -> void:
	if visible and main.people.selected().is_empty():
		cancel()
	elif visible:
		# the chips wrap once the width is known, so the height settles a frame later: keep the bottom edge fixed
		var vs := get_viewport().get_visible_rect().size
		var sa: Vector4 = main.safe if main.get("safe") != null else Vector4.ZERO
		panel.position.y = vs.y - maxf(8.0, sa.z) - 30.0 - panel.size.y


## stage an order for the selected crew: where (m, p), the way they face, the spacing the drag gave
func open(m: String, p: Vector2, face: Vector2, sp: float) -> void:
	var sel: Array = []
	for q in main.people.selected():
		if q.hp > 0.0:
			sel.append(q)
	if sel.is_empty():
		return
	P = {"m": m, "p": p, "face": face, "sp": sp, "sel": sel, "act": "hold", "stance": "", "roe": "", "pg": "then1"}
	visible = true
	_build()


func cancel() -> void:
	if not visible:
		return
	visible = false
	P = {}


func _same(key: String) -> String:
	var v := ""
	for i in P["sel"].size():
		var q: Person = P["sel"][i]
		var x: String = String(q.status) if key == "stance" else String(q.roe)
		if i == 0:
			v = x
		elif v != x:
			return ""
	return v


func _chip(text: String, lit: bool, fn: Callable) -> MgStyle.Chip:
	var ch := MgStyle.Chip.new(text, lit)
	ch.tapped.connect(fn)
	return ch


func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 5)
	return f


## icon chips (a line icon + one word); `more` = a small chevron: it opens another set of choices
func _ic(g: String, text: String, lit: bool, more: bool, fn: Callable) -> IconChip:
	var ch := IconChip.new(g, text, lit, more)
	ch.tapped.connect(fn)
	return ch


const GL := {"hold": "hold", "guard": "guard", "look": "look", "scan": "scan", "hunt": "target", "watch": "watch", "cover": "cover", "ship": "board",
	"relaxed": "stand", "sneak": "sneak", "combat": "gun", "line": "line", "column": "column", "wedge": "wedge", "spread": "spread",
	"return": "return_fire", "will": "fire"}


func _go_to(pg: String) -> void:
	P["pg"] = pg
	_build()


func _build() -> void:
	for c in col.get_children():
		col.remove_child(c)
		c.queue_free()
	var sel: Array = P["sel"]
	var pg: String = P["pg"]
	var who: String = String(sel[0].first) if sel.size() == 1 else "%d crew" % sel.size()
	var title: String = {"then1": "Then, once there", "then2": "Then, once there: more", "stance": "Stance", "form": "Formation", "fire": "Fire rule"}[pg]
	var hd := HBoxContainer.new()
	hd.add_child(MgStyle.label("ORDER · %s" % who.to_upper(), 13, MgStyle.AMBER, 1, true))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hd.add_child(sp)
	hd.add_child(MgStyle.label(title.to_upper(), 11, MgStyle.a(MgStyle.CREAM, 0.65), 1, true))
	col.add_child(hd)
	var row := _flow()
	match pg:
		"then1":
			for t in THEN1:
				var k: String = t[0]
				row.add_child(_ic(String(GL[k]), String(t[1]), P["act"] == k, false, func():
					P["act"] = k
					_build()))
			row.add_child(_ic("more", "More", P["act"] in ["watch", "cover", "ship"], true, func(): _go_to("then2")))
		"then2":
			for t in THEN2:
				var k: String = t[0]
				row.add_child(_ic(String(GL[k]), String(t[1]), P["act"] == k, false, func():
					P["act"] = k
					_build()))
			row.add_child(_ic("back", "Back", false, false, func(): _go_to("then1")))
		"stance":
			var cur := _same("stance") if P["stance"] == "" else String(P["stance"])
			for t in STANCES:
				var k: String = t[0]
				row.add_child(_ic(String(GL[k]), String(t[1]), cur == k, false, func():
					P["stance"] = k
					_go_to("then1")))
			row.add_child(_ic("back", "Back", false, false, func(): _go_to("then1")))
		"form":
			for t in FORMS:
				var k: String = t[0]
				row.add_child(_ic(String(GL[k]), String(t[1]), form == k, false, func():
					form = k
					_go_to("then1")))
			row.add_child(_ic("back", "Back", false, false, func(): _go_to("then1")))
		_:
			var cur2 := _same("roe") if P["roe"] == "" else String(P["roe"])
			for t in ROES:
				var k: String = t[0]
				var g: String = "hold_fire" if k == "hold" else String(GL[k])
				row.add_child(_ic(g, String(t[1]), cur2 == k, false, func():
					P["roe"] = k
					_go_to("then1")))
			row.add_child(_ic("back", "Back", false, false, func(): _go_to("then1")))
	col.add_child(row)
	col.add_child(MgStyle.label("SETTINGS", 11, MgStyle.a(MgStyle.CREAM, 0.65), 1, true))
	var st := _flow()
	var cs := _same("stance") if P["stance"] == "" else String(P["stance"])
	st.add_child(_ic(String(GL.get(cs, "stand")), cs.capitalize() if cs != "" else "Stance", pg == "stance", true, func(): _go_to("stance")))
	st.add_child(_ic(String(GL[form]), form.capitalize(), pg == "form", true, func(): _go_to("form")))
	var cr := _same("roe") if P["roe"] == "" else String(P["roe"])
	var rn := "Fire rule"
	var rg := "fire"
	for t in ROES:
		if t[0] == cr:
			rn = String(t[1])
			rg = "hold_fire" if cr == "hold" else String(GL[cr])
	st.add_child(_ic(rg, rn, pg == "fire", true, func(): _go_to("fire")))
	st.add_child(_ic("careful", "Careful", careful, false, func():
		careful = not careful
		_build()))
	col.add_child(st)
	var tk := HBoxContainer.new()
	tk.add_theme_constant_override("separation", 8)
	tk.add_child(_ic("go", "Go", true, false, _go))
	tk.add_child(_ic("x", "Cancel", false, false, cancel))
	col.add_child(tk)
	_place()


## bottom centre, above the phone's own bottom edge and the device swipe strip
func _place() -> void:
	if not visible:
		return
	panel.reset_size()
	var vs := get_viewport().get_visible_rect().size
	var sa: Vector4 = main.safe if main.get("safe") != null else Vector4.ZERO
	var w := minf(vs.x - 16.0 - sa.y - sa.w, 460.0)
	panel.custom_minimum_size = Vector2(w, 0)
	panel.size = Vector2(w, 0)
	panel.position = Vector2((vs.x - w) * 0.5, vs.y)


func _go() -> void:
	if P.is_empty():
		return
	var people: People = main.people
	var order := P.duplicate()
	cancel()
	var sel: Array = []
	for q in order["sel"]:
		if q.hp > 0.0 and q.get_meta("sel", false):
			sel.append(q)
	if sel.is_empty():
		return
	for q in sel:
		if order["stance"] != "":
			q.status = order["stance"]
		if order["roe"] != "":
			q.roe = order["roe"]
	if not people.send(order["m"], order["p"], order["face"], order["sp"], form):
		main.ui.toast("They can't get there.")
		return
	var act: String = order["act"]
	for q in sel:
		q.set_meta("then", "" if act == "hold" else act)
		q.set_meta("careful", careful)
		if act != "hold":
			q.act = "moving up: " + act
	if act != "hold":
		people.say(sel[0], String(SAY[act]))
	main.touch.ping(order["m"], order["p"])
