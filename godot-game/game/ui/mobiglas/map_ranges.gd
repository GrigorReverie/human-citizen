class_name MapRanges
extends RefCounted
## MAP range modes (Grigor 2026-12-16): SHIP (deck plan) / LOCAL / SECTOR / REGION / PLANET / SYSTEM (the planet and its
## moons) / SOLAR / GALAXY (later). This file holds the three pieces the MAP app adds to the live world chart:
## RangeBar (the row of ranges), ShipPlan (the Brask's decks) and SystemView (Tessaly, Pell and the Halyard Ring).

const NAMES := ["SHIP", "LOCAL", "SECTOR", "REGION", "PLANET", "SYSTEM", "SOLAR", "GALAXY"]
const TITLES := ["SHIP", "LOCAL", "SECTOR", "REGION", "PLANET", "PLANET SYSTEM", "SOLAR SYSTEM", "GALAXY"]
## how much of the planet chart each of the three chart ranges shows across its short side (metres)
const SPANS := {2: 5_000.0, 3: 50_000.0, 4: 1_000_000.0}


## the row of ranges: one tap each, the active one amber; unavailable ones dim
class RangeBar extends Control:
	signal picked(i: int)
	var sel := 1
	var avail: Array = [true, true, true, true, true, true, false, false]

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		custom_minimum_size = Vector2(0, 30)

	func _gui_input(ev: InputEvent) -> void:
		var pos := Vector2.ZERO
		var hit := false
		if ev is InputEventScreenTouch and not ev.pressed:
			pos = ev.position
			hit = true
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
			pos = ev.position
			hit = true
		if hit:
			accept_event()
			picked.emit(clampi(int(pos.x / size.x * NAMES.size()), 0, NAMES.size() - 1))

	func _draw() -> void:
		var n := NAMES.size()
		var w := size.x / n
		var f := MgStyle.font(1, true)
		for i in n:
			var on := i == sel
			var ok: bool = avail[i]
			var r := Rect2(i * w + 1.5, 2, w - 3.0, size.y - 4.0)
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(int(r.size.y * 0.5))
			sb.bg_color = MgStyle.a(MgStyle.AMBER, 0.16) if on else Color(1, 1, 1, 0.04)
			sb.set_border_width_all(1)
			sb.border_color = MgStyle.AMBER if on else MgStyle.a(MgStyle.CREAM, 0.22 if ok else 0.10)
			draw_style_box(sb, r)
			var col := MgStyle.AMBER if on else MgStyle.a(MgStyle.CREAM, 0.85 if ok else 0.32)
			var ts := f.get_string_size(NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
			draw_string(f, Vector2(r.position.x + (r.size.x - ts.x) * 0.5, r.position.y + r.size.y * 0.5 + 4.0), NAMES[i],
					HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)


## the ship's decks, nose to the right: the walk maps (floor), the hold areas, room names, you and the crew
class ShipPlan extends Control:
	var main: Node3D
	var deck := "main"                 # "main" or "up"
	var auto := true                   # follow the deck the captain is on
	var _tex := {}                     # deck -> ImageTexture
	var _chip_rects := {}

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE

	func _gui_input(ev: InputEvent) -> void:
		var pos := Vector2.ZERO
		var hit := false
		if ev is InputEventScreenTouch and not ev.pressed:
			pos = ev.position
			hit = true
		elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
			pos = ev.position
			hit = true
		if not hit:
			return
		accept_event()
		for k in _chip_rects:
			if (_chip_rects[k] as Rect2).has_point(pos):
				deck = k
				auto = false
				queue_redraw()

	func tick() -> void:
		var it: Interior = main.interior
		var cap = main.captain
		if auto and it != null and (cap.mode == "ship" or cap.mode == "seat"):
			deck = it.deck_of(cap.lp)
		queue_redraw()

	func _floor_tex(it: Interior, dk: String) -> ImageTexture:
		if _tex.has(dk):
			return _tex[dk]
		var g: Dictionary = it.walk[dk]
		var nx: int = g["nx"]
		var ny: int = g["ny"]
		var d: PackedByteArray = g["d"]
		var out := PackedByteArray()
		out.resize(nx * ny * 4)
		for j in ny:
			var j2 := ny - 1 - j                      # row j is z = -(y0 + j cell): flip so rows run with +z
			for i in nx:
				var v: int = d[j * nx + i]
				var o := (j2 * nx + i) * 4
				if v == 0:
					continue
				out[o] = 239
				out[o + 1] = 230
				out[o + 2] = 212
				out[o + 3] = 70 if v == 255 else 26
		var img := Image.create_from_data(nx, ny, false, Image.FORMAT_RGBA8, out)
		var t := ImageTexture.create_from_image(img)
		_tex[dk] = t
		return t

	func _s() -> float:
		return minf(size.x * 0.94 / 62.0, (size.y - 30.0) * 0.94 / 16.0)

	func _o() -> Vector2:
		return Vector2(size.x * 0.5, size.y * 0.5 + 8.0)          # ship-local (0, 0)

	func _draw() -> void:
		var f := MgStyle.font(1, true)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.05, 0.05, 0.06, 0.55)
		bg.set_corner_radius_all(8)
		bg.set_border_width_all(1)
		bg.border_color = MgStyle.a(MgStyle.CREAM, 0.3)
		draw_style_box(bg, Rect2(Vector2.ZERO, size))
		var it: Interior = main.interior
		if it == null or it.walk.is_empty():
			draw_string(f, Vector2(14, 28), "NO DECK PLAN HERE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MgStyle.a(MgStyle.CREAM, 0.6))
			return
		var s := _s()
		var o := _o()
		# the forward decks: floor from the walk map
		if it.walk.has(deck):
			var g: Dictionary = it.walk[deck]
			var zmin: float = -float(g["y0"]) - (int(g["ny"]) - 1) * float(g["cell"])
			var tl := o + Vector2(float(g["x0"]), zmin) * s
			draw_texture_rect(_floor_tex(it, deck), Rect2(tl, Vector2(int(g["nx"]), int(g["ny"])) * float(g["cell"]) * s), false)
		# the aft hold areas: the main deck's hold and ramp, the upper deck's catwalk, the stairs on both
		for a in it.areas:
			var nm: String = a["name"]
			if (nm == "catwalk") != (deck == "up") and nm != "stairs":
				continue
			var r: Rect2 = a["rect"]
			var rr := Rect2(o + r.position * s, r.size * s)
			draw_rect(rr, MgStyle.a(MgStyle.CREAM, 0.16))
			draw_rect(rr, MgStyle.a(MgStyle.CREAM, 0.45), false, 1.0)
			if r.size.x * s > 34.0:
				draw_string(f, rr.position + Vector2(4, 12), nm.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.CREAM, 0.6))
		# room names on the forward decks
		for r in it.rooms:
			if r["sheet"] != ("up" if deck == "up" else "main") or r["name"] == "hold":
				continue
			var q: Rect2 = r["rect"]
			var px: float = q.position.x - (Interior.MAIN_OFF if r["sheet"] == "main" else 0.0)
			var c := o + (Vector2(px, q.position.y) + q.size * 0.5) * s
			var w := q.size.x * s
			var txt := String(r["name"]).to_upper()
			var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9)
			if w > ts.x + 6.0 and q.size.y * s > 12.0:
				draw_string(f, c + Vector2(-ts.x * 0.5, 3), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MgStyle.a(MgStyle.CREAM, 0.55))
		# nose + deck chips
		draw_string(f, Vector2(size.x - 44, size.y - 10), "NOSE >", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.CREAM, 0.5))
		_chip_rects.clear()
		var x := 10.0
		for k in ["up", "main"]:
			var label: String = "UPPER" if k == "up" else "MAIN"
			var cr := Rect2(x, 8, 54, 26)
			_chip_rects[k] = cr
			var sb := StyleBoxFlat.new()
			sb.set_corner_radius_all(13)
			sb.bg_color = MgStyle.a(MgStyle.AMBER, 0.16) if deck == k else Color(1, 1, 1, 0.04)
			sb.set_border_width_all(1)
			sb.border_color = MgStyle.AMBER if deck == k else MgStyle.a(MgStyle.CREAM, 0.25)
			draw_style_box(sb, cr)
			var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(f, Vector2(cr.position.x + (cr.size.x - tw) * 0.5, cr.position.y + 17), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
					MgStyle.AMBER if deck == k else MgStyle.a(MgStyle.CREAM, 0.8))
			x += 60.0
		# the crew aboard, then you
		for p in main.people.everyone:
			if p.mode != "ship" or it.deck_of(p.lp) != deck:
				continue
			var c := o + Interior.real(p.lp) * s
			var col: Color = p.color if "color" in p else MgStyle.CREAM
			draw_circle(c, 4.0, Color(col.r, col.g, col.b, 0.95))
			draw_arc(c, 4.0, 0, TAU, 14, MgStyle.a(MgStyle.CREAM, 0.8), 1.0, true)
		var cap = main.captain
		if cap.mode == "ship" or cap.mode == "seat":
			if it.deck_of(cap.lp) == deck:
				var y := o + Interior.real(cap.lp) * s
				var fd: Vector2 = cap.facing
				if fd.length() < 0.1:
					fd = Vector2(1, 0)
				fd = fd.normalized()
				draw_colored_polygon(PackedVector2Array([y + fd * 10.0, y + fd.rotated(2.4) * 6.0, y + fd.rotated(-2.4) * 6.0]), MgStyle.AMBER)
				draw_arc(y, 6.5, 0, TAU, 20, MgStyle.INK, 1.2, true)
			else:
				draw_string(f, Vector2(size.x - 120, 22), "YOU ARE ON THE %s DECK" % ("UPPER" if it.deck_of(cap.lp) == "up" else "MAIN"),
						HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.AMBER, 0.8))
		else:
			draw_string(f, Vector2(size.x - 100, 22), "YOU ARE OUTSIDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.CREAM, 0.55))


## Tessaly, its moon Pell on a slow orbit, the Halyard Ring, the sun's side, and the land you can chart
class SystemView extends Control:
	var main: Node3D
	var _stars := PackedVector2Array()

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for i in 70:
			_stars.append(Vector2(rng.randf(), rng.randf()))

	func tick() -> void:
		queue_redraw()

	func _draw() -> void:
		var f := MgStyle.font(1, true)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.03, 0.03, 0.05, 0.85)
		bg.set_corner_radius_all(8)
		bg.set_border_width_all(1)
		bg.border_color = MgStyle.a(MgStyle.CREAM, 0.3)
		draw_style_box(bg, Rect2(Vector2.ZERO, size))
		for st in _stars:
			draw_circle(st * size, 0.8, MgStyle.a(MgStyle.CREAM, 0.25))
		var c := size * 0.5 + Vector2(-size.x * 0.04, 0)
		var r := minf(size.x, size.y) * 0.17                 # Tessaly
		# the sun lies off to the left
		draw_string(f, Vector2(10, size.y * 0.5 + 4), "< SUN", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MgStyle.a(MgStyle.AMBER, 0.75))
		# orbit of Pell + the ring
		var pell_r := minf(r * 2.9, size.y * 0.5 - 22.0)
		draw_arc(c, pell_r, 0, TAU, 96, MgStyle.a(MgStyle.CREAM, 0.20), 1.0, true)
		draw_arc(c, r * 1.55, 0, TAU, 80, MgStyle.a(MgStyle.CREAM, 0.30), 1.0, true)
		draw_arc(c, r * 1.75, 0, TAU, 80, MgStyle.a(MgStyle.CREAM, 0.18), 1.0, true)
		# the planet: lit from the sun side (left), a snow cap, the lakes, the desert
		draw_circle(c, r + 1.5, MgStyle.a(MgStyle.CREAM, 0.35))
		draw_circle(c, r, Color("b9763a"))
		draw_circle(c + Vector2(-r * 0.16, 0), r * 0.82, Color("c98d4a"))
		draw_arc(c, r * 0.80, -PI * 0.78, -PI * 0.22, 24, Color("eef1f2"), r * 0.34, true)       # the frozen north
		draw_arc(c, r * 0.9, -PI * 0.42, PI * 0.42, 24, Color(0, 0, 0, 0.38), r * 0.22, true)    # the night limb
		# the charted land: a small square, with you on it
		var patch := c + Vector2(-r * 0.25, -r * 0.05)
		draw_rect(Rect2(patch - Vector2(5, 5), Vector2(10, 10)), MgStyle.a(MgStyle.AMBER, 0.35))
		draw_rect(Rect2(patch - Vector2(5, 5), Vector2(10, 10)), MgStyle.AMBER, false, 1.2)
		draw_circle(patch, 2.0, MgStyle.CREAM)
		# Pell, slowly round (a real clock: it keeps its place between visits)
		var t := Time.get_unix_time_from_system()
		var ang := TAU * fmod(t / 3600.0, 1.0)
		var pp := c + Vector2(cos(ang), sin(ang)) * pell_r
		draw_circle(pp, 6.0, Color("8a8a90"))
		draw_arc(pp, 6.0, 0, TAU, 16, MgStyle.a(MgStyle.CREAM, 0.7), 1.0, true)
		# names
		draw_string(f, c + Vector2(-r, r + 18), "TESSALY", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MgStyle.CREAM)
		draw_string(f, pp + Vector2(10, 4), "PELL", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MgStyle.CREAM)
		draw_string(f, pp + Vector2(10, 16), "airless moon", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, MgStyle.a(MgStyle.CREAM, 0.55))
		draw_string(f, c + Vector2(r * 1.62, -r * 1.2), "HALYARD RING", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.CREAM, 0.6))
		draw_string_outline(f, patch + Vector2(-30, 20), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 3, Color(0, 0, 0, 0.8))
		draw_string(f, patch + Vector2(-30, 20), "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, MgStyle.AMBER)
		draw_string(f, Vector2(12, size.y - 12), "Orbits drawn for the day, not to scale.", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, MgStyle.a(MgStyle.CREAM, 0.45))
