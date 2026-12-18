class_name ActionBar
extends Control
## Action mode's bottom bar (Grigor 2026-12-18): STANCE, ITEMS, ORDERS, PACK and MAP along the bottom edge; the first
## three open a row of choices just above them, the last two open the pack and the map. Chill mode (tap to move)
## shows none of this. Also here: the TAC team buttons (MODE, HOLD / FOLLOW, FORM, FIRE), one tap each for the whole
## squad (MODE includes the captain), drawn beside the TAC button while TAC is on.
## Look A: dark glass, cream hairlines, amber for the lit one; every button is a line icon with one word.

const BAR_H := 54.0
const GAP := 6.0
const ROW_N := 6

var main: Node3D
var hud
var cat := ""                      # the open category: "", stance, items, orders
var _bar: HBoxContainer
var _row: HBoxContainer
var _team: HBoxContainer
var _sig := ""
var area := Rect2()                # where the bar sits: left, bottom edge (y), width (the HUD sets it each layout)
var _tsig := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", GAP)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bar.visible = false
	add_child(_bar)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", GAP)
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.visible = false
	add_child(_row)
	_team = HBoxContainer.new()
	_team.add_theme_constant_override("separation", GAP)
	_team.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_team.visible = false
	add_child(_team)


func _chip(g: String, cap: String, lit: bool, more: bool, fn: Callable, w := 58.0) -> IconChip:
	var c := IconChip.new(g, cap, lit, more)
	c.w = w
	c.tapped.connect(fn)
	return c


## keeps the open row clear of the right-thumb buttons (it stands above them when they are in its way)
func place_row(top_limit: float) -> void:
	var y := area.end.y - BAR_H * 2.0 - GAP
	if top_limit > 0.0:
		y = minf(y, top_limit - GAP - BAR_H)
	_row.position = Vector2(area.position.x, y)


func _clear(box: Container) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


## the five category buttons (STANCE ITEMS ORDERS open a row above; PACK and MAP open a screen)
func build_bar(width: float) -> void:
	_clear(_bar)
	var w := minf(62.0, (width - GAP * 4.0) / 5.0)
	for k in [["stance", "stand", "STANCE", true], ["items", "pack", "ITEMS", true], ["orders", "follow", "ORDERS", true], ["pack", "crate", "PACK", false], ["map", "report", "MAP", false]]:
		var key: String = k[0]
		_bar.add_child(_chip(String(k[1]), String(k[2]), cat == key, bool(k[3]), func(): _tap(key), w))
	_bar.size = Vector2(width, BAR_H)
	_bar.position = Vector2(area.position.x, area.end.y - BAR_H)


func _tap(key: String) -> void:
	match key:
		"pack":
			cat = ""
			main.inventory.open(null)
		"map":
			cat = ""
			main.mobiglas.open("map")
		_:
			cat = "" if cat == key else key
	_sig = ""
	refresh()


## the bar and its row show in Action mode only; the TAC team row below has its own switch
func show_bar(on: bool) -> void:
	_bar.visible = on
	_row.visible = on


func is_bar_shown() -> bool:
	return _bar.visible


func close_row() -> void:
	if cat != "":
		cat = ""
		_sig = ""
		refresh()


## rebuild the open row (and the bar's lit state) when what it shows changed
func refresh() -> void:
	var sig := cat + "|" + String(main.get("status")) + "|" + str(main.captain.stance) + "|" + _pack_sig() + "|" + str(area)
	if sig == _sig:
		return
	_sig = sig
	build_bar(area.size.x)
	_clear(_row)
	if cat == "":
		_row.size = Vector2.ZERO
		return
	var w := minf(58.0, (area.size.x - GAP * (ROW_N - 1)) / float(ROW_N))
	match cat:
		"stance":
			var st: String = String(main.get("status"))
			for k in [["relaxed", "stand", "RELAXED"], ["sneak", "sneak", "SNEAK"], ["combat", "gun", "COMBAT"]]:
				var key: String = k[0]
				_row.add_child(_chip(String(k[1]), String(k[2]), st == key, false, func(): main.set_status(key), w))
			for k in [[0, "stand", "STAND"], [1, "line", "KNEEL"], [2, "x", "CRAWL"]]:
				var n: int = k[0]
				_row.add_child(_chip(String(k[1]), String(k[2]), main.captain.stance == n, false, func(): _set_stance(n), w))
		"items":
			var shown := 0
			for e in _pack_items():
				if shown >= ROW_N:
					break
				var id: String = e[0]
				var ch := _chip(Glyphs.for_label(Items.name_of(id)) if Inventory.art_of(id) == null else "", _short(id) + (" x%d" % int(e[1]) if int(e[1]) > 1 else ""), false, false, func(): _item(id), w)
				ch.art = Inventory.art_of(id)
				_row.add_child(ch)
				shown += 1
			if shown == 0:
				_row.add_child(MgStyle.label("Nothing in the pack.", 13, MgStyle.a(MgStyle.CREAM, 0.7), 1, true))
		"orders":
			for k in [["follow", "FOLLOW"], ["hold", "HOLD"], ["fire", "ATTACK"], ["post", "RETREAT"]]:
				var key: String = k[0]
				_row.add_child(_chip(String(k[0]), String(k[1]), false, false, func(): _order(key), w))
	_row.size = Vector2(area.size.x, BAR_H)


func _set_stance(n: int) -> void:
	main.captain.stance = n
	_sig = ""
	refresh()


func _pack_items() -> Array:
	var sy = main.get("systems")
	if sy == null or sy.pack == null:
		return []
	return sy.pack.store.list()


func _pack_sig() -> String:
	if cat != "items":
		return ""
	return str(_pack_items())


const SHORT := {"lamp": "LAMP", "scanner": "SCANNER", "medkit": "MEDKIT", "o2can": "O2", "meal": "RATION", "water": "WATER", "multitool": "TOOL",
	"sidearm": "SIDEARM", "pry": "PRY BAR", "sealant": "SEALANT"}


func _short(id: String) -> String:
	return String(SHORT.get(id, Items.name_of(id).to_upper().split(" ")[-1].substr(0, 8)))


## round 1: a weapon in the pack readies him; the rest name themselves (the item options come in round 2)
func _item(id: String) -> void:
	if id in ["sidearm", "ammo"]:
		main.set_status("combat", false)
		main.ui.toast("Weapon ready.")
		cat = ""
		_sig = ""
		refresh()
		return
	main.ui.toast("%s: options on tap and hold are next." % Items.name_of(id))


## quick squad orders: everyone at once
func _order(key: String) -> void:
	var people: People = main.people
	var sq: Array = people.squad.filter(func(p): return p.hp > 0.0)
	if sq.is_empty():
		main.ui.toast("No squad to order.")
		return
	match key:
		"follow":
			for p in sq:
				people.join_squad(p)
			people.say(sq[0], "With you, Captain.")
		"hold":
			for p in sq:
				p.order = "hold"
				p.path.clear()
				p.act = "holding here"
			people.say(sq[0], "Holding here.")
		"fire":
			_attack(sq)
		"post":
			for p in sq:
				people.join_squad(p)
				p.roe = "hold"
				p.act = "falling back"
			people.say(sq[0], "Falling back, holding fire.")
	cat = ""
	_sig = ""
	refresh()


func _attack(sq: Array) -> void:
	var people: People = main.people
	main.set_status("combat", false)
	for p in sq:
		p.status = "combat"
		p.roe = "will"
	var cb = main.get("combat")
	var h = null
	var bd := 1e9
	if cb != null:
		for w in cb.alive_hostiles():
			var d: float = w.global_position.distance_to(main.captain.global_position)
			if d < bd:
				bd = d
				h = w
	if h == null:
		people.say(sq[0], "Weapons free. Nothing in sight.")
		return
	for p in people.squad:
		p.set_meta("sel", sq.has(p))
	var tgt := Vector2(h.global_position.x, h.global_position.z)
	if people.send("world", tgt, Vector2.ZERO, 2.0, OrderPanel.form):
		for p in sq:
			p.set_meta("then", "hunt")
			p.act = "moving up: hunt"
	people.clear_selection()
	people.say(sq[0], "Moving on it.")


# ------------------------------------------------------------------ the TAC team buttons
func build_team(width: float) -> void:
	_clear(_team)
	var people: People = main.people
	var sq: Array = people.squad.filter(func(p): return p.hp > 0.0)
	if sq.is_empty():
		return
	var st: String = String(main.get("status"))
	var all_follow: bool = sq.all(func(p): return p.order == "follow")
	var roe: String = String(sq[0].roe)
	var w := clampf((width - GAP * 3.0) / 4.0, 44.0, 58.0)
	_team.add_child(_chip({"relaxed": "stand", "sneak": "sneak", "combat": "gun"}[st], st.to_upper(), false, true, _team_mode, w))
	_team.add_child(_chip("follow" if all_follow else "hold", "FOLLOW" if all_follow else "HOLD", false, true, _team_hold, w))
	_team.add_child(_chip(OrderPanel.form, OrderPanel.form.to_upper(), false, true, _team_form, w))
	_team.add_child(_chip({"hold": "hold_fire", "return": "return_fire", "will": "fire"}.get(roe, "fire"), {"hold": "HOLD FIRE", "return": "RETURN", "will": "AT WILL"}.get(roe, "FIRE"), false, true, _team_fire, w))
	_team.size = Vector2(width, BAR_H)


## MODE: relaxed > sneak > combat for everybody, the captain too (the squad copies him)
func _team_mode() -> void:
	var order := ["relaxed", "sneak", "combat"]
	var i := order.find(String(main.get("status")))
	main.set_status(order[(i + 1) % 3])
	_tsig = ""


## HOLD / FOLLOW toggles for the whole squad
func _team_hold() -> void:
	var people: People = main.people
	var sq: Array = people.squad.filter(func(p): return p.hp > 0.0)
	if sq.is_empty():
		return
	if sq.all(func(p): return p.order == "follow"):
		_order("hold")
	else:
		_order("follow")
	team_dirty()


## FORM: the next formation, and the squad takes its places round the captain in it
func _team_form() -> void:
	var order := ["line", "column", "wedge", "spread"]
	var i := order.find(OrderPanel.form)
	OrderPanel.form = order[(i + 1) % 4]
	var people: People = main.people
	for p in people.squad:
		p.set_meta("sel", p.hp > 0.0)
	var cp: Vector2 = main.captain.pos2()
	if people.send("world", cp + main.captain.facing * 2.5, main.captain.facing, 2.0, OrderPanel.form):
		people.say(people.squad[0], "%s." % OrderPanel.form.capitalize())
	people.clear_selection()
	team_dirty()


## FIRE: hold fire > return fire > at will for the whole squad
func _team_fire() -> void:
	var order := ["hold", "return", "will"]
	var people: People = main.people
	var sq: Array = people.squad.filter(func(p): return p.hp > 0.0)
	if sq.is_empty():
		return
	var i := order.find(String(sq[0].roe))
	var nx: String = order[(i + 1) % 3]
	for p in sq:
		p.roe = nx
	people.say(sq[0], {"hold": "Holding fire.", "return": "Only if they shoot first.", "will": "Weapons free."}[nx])
	team_dirty()


func team_dirty() -> void:
	_tsig = ""


## the team row: shown beside the TAC button while TAC is on; rebuilt only when what it shows changed
func place_team(show: bool, pos: Vector2, width: float) -> void:
	_team.visible = show
	if not show:
		return
	var people: People = main.people
	var sq: Array = people.squad.filter(func(p): return p.hp > 0.0)
	var sig := ""
	if not sq.is_empty():
		sig = "%s|%s|%s|%s|%d" % [main.get("status"), sq.all(func(p): return p.order == "follow"), OrderPanel.form, sq[0].roe, int(width)]
	if sig != _tsig:
		_tsig = sig
		build_team(width)
	_team.position = pos
