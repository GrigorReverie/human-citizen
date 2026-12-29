extends RefCounted
## "Ask the crew": eight small moving pictures of how to play (12-29). One picture sheet (pixel/ui/start/help.webp): four
## real game views, the people's own steps, the ship from above; the fingers are drawn. Loaded when the sheet opens,
## dropped when it closes.

const SHEET := "res://pixel/ui/start/help.webp"
## [picture, words (, words when he moves with the stick)]
const TILES := [["walk", "Tap to walk", "Left thumb to walk"], ["run", "Tap twice to run", "Push further to run"],
	["zoom", "Two fingers to look closer"], ["talk", "Tap a person to talk"], ["squad", "Hold SQUAD to give an order"],
	["ring", "Hold the captain for more"], ["drive", "By the rover, press DRIVE"], ["fly", "By the ship, press FLY"]]
## strip: x, y, frame w, h, frames, foot x, foot y
const CAP := {"idle": [0, 164, 12, 27, 7, 6, 24], "walk": [86, 164, 20, 28, 12, 10, 23], "run": [328, 164, 22, 28, 8, 11, 23]}
const RHEA := [506, 164, 12, 27, 7, 6, 24]
const SHIP := Rect2(0, 200, 111, 105)        # the Mule
const W := 200.0                   # the views' own size; everything below is in these pixels
const H := 160.0

var _tex: Texture2D
var _t := 0.0


func tick(d: float) -> void:
	_t += d


func drop() -> void:
	_tex = null


func _spr(c: CanvasItem, r: Rect2, k: float, s: Array, at: Vector2, fps: float, z := 1.6) -> void:
	var f := int(_t * fps) % int(s[4])
	var src := Rect2(s[0] + f * s[2], s[1], s[2], s[3])
	c.draw_texture_rect_region(_tex, Rect2(r.position + (at - Vector2(s[5], s[6]) * z) * k, Vector2(s[2], s[3]) * z * k), src)


func _chip(c: CanvasItem, r: Rect2, k: float, at: Vector2, s: String, hot := false) -> void:
	var w := V3Style.text_size(s, 10, 600).x + V3Style.pt(12)
	var h := V3Style.pt(19) * V3Style.text_scale
	var p := r.position + at * k
	p.x = clampf(p.x, r.position.x + w * 0.5 + V3Style.pt(3), r.end.x - w * 0.5 - V3Style.pt(3))
	var b := Rect2(p - Vector2(w, h) * 0.5, Vector2(w, h))
	c.draw_style_box(V3Style.box(V3Style.AMBER if hot else V3Style.a(V3Style.SMOKE, 0.92), Color(0, 0, 0, 0), 20), b)
	V3Style.text(c, Vector2(b.position.x + V3Style.pt(6), b.get_center().y + V3Style.pt(V3Style.size_of(10)) * 0.36), s, 10, V3Style.SMOKE if hot else V3Style.DAY_TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, 600)


func draw(c: CanvasItem, r: Rect2, id: String, main) -> void:
	if _tex == null:
		_tex = load(SHEET)
	var k := r.size.x / W
	var view: int = {"talk": 1, "drive": 2}.get(id, 0)
	var src := Rect2(view * W, 0, W, H)
	var u := fmod(_t, 3.0) / 3.0
	var pt := V3Style.unit
	var stick: bool = main != null and not main.ctl.tap_mode()
	if id == "zoom":
		var z := 1.0 + 0.7 * smoothstep(0.15, 0.7, u) * (1.0 - smoothstep(0.9, 1.0, u))
		src = Rect2(Vector2(100, 82) * (1.0 - 1.0 / z), Vector2(W, H) / z)
		c.draw_texture_rect_region(_tex, r, src)
		_spr(c, r, k, CAP["idle"], Vector2(100, 82), 8.0, 1.6 * z)
		var d := 14.0 + 44.0 * smoothstep(0.15, 0.7, u) * (1.0 - smoothstep(0.9, 1.0, u))
		for sg in [-1.0, 1.0]:
			V3Welcome.draw_finger(c, r.position + (Vector2(100, 84) + Vector2(d, -d * 0.7) * sg) * k, "", 0.0, pt)
		return
	c.draw_texture_rect_region(_tex, r, src)
	match id:
		"walk", "run":
			var a := Vector2(46, 124)
			var b := Vector2(150, 62)
			var go := clampf((u - 0.22) / (0.7 if id == "walk" else 0.42), 0.0, 1.0)
			_spr(c, r, k, CAP["idle" if go <= 0.0 or go >= 1.0 else id], a.lerp(b, go), 12.0)
			if stick:
				var o := r.position + Vector2(34, 132) * k
				c.draw_circle(o, pt * 15, V3Style.a(V3Style.SMOKE, 0.4))
				c.draw_arc(o, pt * 15, 0, TAU, 32, V3Style.a(V3Style.DAY_TEXT, 0.7), maxf(1.0, pt), true)
				var push := (b - a).normalized() * pt * (14.0 if id == "run" else 8.0) * (1.0 if go > 0.0 and go < 1.0 else 0.0)
				V3Welcome.draw_finger(c, o + push, "", 0.0, pt)
			elif u < 0.5:
				V3Welcome.draw_finger(c, r.position + b * k, "two" if id == "run" else "tap", u * 3.0, pt)
		"talk":
			_spr(c, r, k, RHEA, Vector2(92, 82), 8.0)
			_spr(c, r, k, CAP["idle"], Vector2(66, 108), 8.0)
			if u < 0.45:
				V3Welcome.draw_finger(c, r.position + Vector2(92, 66) * k, "tap", u * 3.0, pt)
			else:
				_chip(c, r, k, Vector2(100, 30), "Captain.")
		"squad":
			_spr(c, r, k, CAP["idle"], Vector2(46, 116), 8.0)
			var at := Vector2(168, 80)
			c.draw_circle(r.position + at * k, pt * 17, V3Style.a(V3Style.SMOKE, 0.92))
			c.draw_arc(r.position + at * k, pt * 17, 0, TAU, 40, V3Style.DAY_TEXT, maxf(1.0, pt * 1.4), true)
			if u > 0.25:
				_chip(c, r, k, Vector2(112, 40), "On me", u > 0.6)
				_chip(c, r, k, Vector2(96, 80), "Hold")
				_chip(c, r, k, Vector2(112, 120), "Scan here")
			var slide := smoothstep(0.45, 0.62, u)
			V3Welcome.draw_finger(c, r.position + at.lerp(Vector2(128, 48), slide) * k, "hold" if slide <= 0.0 else "", u * 3.0, pt)
		"ring":
			_spr(c, r, k, CAP["idle"], Vector2(100, 92), 8.0)
			if u > 0.25:
				for e in [[Vector2(46, 48), "Drink"], [Vector2(154, 48), "Torch"], [Vector2(46, 122), "Rest"], [Vector2(154, 122), "Pack"]]:
					_chip(c, r, k, e[0], e[1])
			V3Welcome.draw_finger(c, r.position + Vector2(100, 80) * k, "hold", u * 3.0, pt)
		"drive", "fly":
			if id == "fly":
				var up := 14.0 * smoothstep(0.2, 0.9, u)
				var sh := PackedVector2Array()
				for i in 24:
					sh.append(r.position + (Vector2(88, 92) + Vector2(cos(TAU * i / 24.0) * 40.0, sin(TAU * i / 24.0) * 17.0)) * k)
				c.draw_colored_polygon(sh, Color(0.35, 0.16, 0.12, 0.34 - 0.008 * up))
				c.draw_texture_rect_region(_tex, Rect2(r.position + (Vector2(88, 74 - up) - SHIP.size * 0.5) * k, SHIP.size * k), SHIP)
			var bp := r.position + Vector2(168, 128) * k
			c.draw_circle(bp, pt * 18, V3Style.AMBER_DOWN if u < 0.2 else V3Style.AMBER)
			V3Style.caps_fit(c, Vector2(bp.x - pt * 17, bp.y + V3Style.pt(V3Style.size_of(10)) * 0.36), id, 10, V3Style.SMOKE, pt * 34, 700)
