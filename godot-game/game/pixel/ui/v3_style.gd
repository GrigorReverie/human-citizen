class_name V3Style
extends RefCounted
## Version 3 interface design system: the NEUTRAL wrist-device brand (Grigor's sheet
## look-ref/pixel-pivot/ui-system-neutral.png, 12-19: universal, not tied to any ship maker).
## Tokens: smoke, glass, hairline, text, amber (the one thing to press), teal (good readings), danger.
## Type: Saira (OFL, pixel/ui/fonts/OFL.txt), wide caps with open tracking. Icons: pixel icons, a 15 x 15 grid
## rasterised once without smoothing and drawn at a whole number of screen pixels so they stay crisp.
## Sizes are given in phone points (CSS px) and turned into game units with pt(), so every phone sees the same size.

const SMOKE := Color("1c2024")
const GLASS := Color("343a41")
## words and hairlines go softer at night and in caves (design system 12-24): bright white glares on a dark screen
static var HAIRLINE := Color("5c636b")
static var TEXT := Color("ece9e3")
const DAY_TEXT := Color("ece9e3")
const DAY_HAIRLINE := Color("5c636b")
const DARK_TEXT := Color("b9ad98")
const DARK_HAIRLINE := Color("4a4a48")
const DARK_MAIN := Color("c98f3a")      # the main button at night: an outline in this on smoke, not an amber fill
static var dark := false


static func set_dark(on: bool) -> void:
	if on == dark:
		return
	dark = on
	TEXT = DARK_TEXT if on else DAY_TEXT
	HAIRLINE = DARK_HAIRLINE if on else DAY_HAIRLINE
const AMBER := Color("f4ac3c")
const AMBER_DOWN := Color("b77a24")
static var TEAL := Color("3b9a8f")
const DAY_TEAL := Color("3b9a8f")
const BLUE_CREW := Color("7cc4ff")      # settings: blue crew colour (easier to tell from green-brown ground)
static var text_scale := 1.0            # settings: bigger text = 1.3


static func set_options(big_text: bool, blue_crew: bool) -> void:
	text_scale = 1.3 if big_text else 1.0
	TEAL = BLUE_CREW if blue_crew else DAY_TEAL
const DANGER := Color("d9534f")
const DIM_TEXT := Color("a9aaa8")
## design system v3 (Grigor "Go, all seven", 12-24 06:53Z): lighter teal and red for words and thin lines on glass
const TEAL_LINE := Color("6fc7bb")
const DANGER_LINE := Color("ff8078")
## glass over the world / a full sheet
const GLASS_OVER := 0.88
const GLASS_SHEET := 0.97
## lettering: four sizes only, nothing under 10 pt ("readable in the sun")
const SIZES := [10.0, 12.0, 14.0, 20.0]
static var snap_sizes := true


## corners: three only, 6 (cards, chips' insides), 14 (sheets, big panels) and round (pills, buttons)
static func corner_of(r_pt: float) -> float:
	if not snap_sizes:
		return r_pt
	if r_pt <= 9.0:
		return 6.0
	if r_pt <= 16.0:
		return 14.0
	return 400.0


static func size_of(size_pt: float) -> float:
	return _snap_size(size_pt) * text_scale


static func _snap_size(size_pt: float) -> float:
	if not snap_sizes:
		return size_pt
	if size_pt >= 17.0:
		return 20.0
	if size_pt >= 13.0:
		return 14.0
	if size_pt >= 11.0:
		return 12.0
	return 10.0

static var _fonts := {}
static var _icons := {}
static var _boxes := {}
static var unit := 1.0          # game px per phone point (set by V3Hud from the window each layout)
static var phys := 1.0          # screen pixels per game px


static func pt(v: float) -> float:
	return v * unit


static func a(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, alpha)


## Saira at a width (100 normal, 112 semi expanded) and weight; caps get open tracking
static func font(weight := 500, wide := 110.0, track := 0.0) -> Font:
	var key := "%d_%d_%d" % [weight, int(wide), int(track * 10)]
	if _fonts.has(key):
		return _fonts[key]
	var base: Font = load("res://pixel/ui/fonts/Saira.ttf") if ResourceLoader.exists("res://pixel/ui/fonts/Saira.ttf") else ThemeDB.fallback_font
	var fv := FontVariation.new()
	fv.base_font = base
	fv.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight,
			TextServerManager.get_primary_interface().name_to_tag("wdth"): wide}
	fv.spacing_glyph = int(round(track))
	_fonts[key] = fv
	return fv


## caps label: size in points, tracking about 12 % of the size (as on the sheet)
static func caps(ci, at: Vector2, s: String, size_pt: float, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT,
		width := -1.0, weight := 500) -> void:
	var fs := int(round(pt(size_of(size_pt))))
	var f := font(weight, 112.0, fs * 0.12)
	ci.draw_string(f, at, s.to_upper(), align, width, fs, col)


## caps that must fit a width (a round button): open tracking first goes, then the letters narrow; never smaller type
static func caps_fit(ci, at: Vector2, s: String, size_pt: float, col: Color, width: float, weight := 600) -> void:
	var fs := int(round(pt(size_of(size_pt))))
	for v in [[112.0, fs * 0.12], [112.0, 0.0], [100.0, 0.0], [88.0, 0.0], [75.0, 0.0], [62.0, 0.0]]:
		var f := font(weight, v[0], v[1])
		var w: float = f.get_string_size(s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if w <= width or v[0] == 62.0:
			ci.draw_string(f, at + Vector2((width - w) * 0.5, 0), s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
			return


## Grigor 12-24 06:50Z picked "a small mark on the button": a button with choices behind a hold carries a tiny corner
## bracket, top left (the side its choices open), in the text colour with a smoke edge, never amber
static func hold_mark(ci, c: Vector2, r: float) -> void:
	var k := pt(4.0)
	var o := c + Vector2(-r, -r) * 0.62
	var w := maxf(1.0, pt(1.3))
	for pass_i in 2:
		var col: Color = a(SMOKE, 0.9) if pass_i == 0 else TEXT
		var ww: float = w + pt(1.4) if pass_i == 0 else w
		ci.draw_line(o, o + Vector2(k, 0), col, ww, true)
		ci.draw_line(o, o + Vector2(0, k), col, ww, true)


## design system: every touch area is at least 44 x 44 pt, whatever the drawn size (the drawn shape stays as it is)
const TOUCH_MIN := 44.0


static func touch(r: Rect2, min_pt := TOUCH_MIN) -> Rect2:
	var m := pt(min_pt)
	var gx := maxf(0.0, (m - r.size.x) * 0.5)
	var gy := maxf(0.0, (m - r.size.y) * 0.5)
	return r.grow_individual(gx, gy, gx, gy)


## which of these rects a finger at p means: the touch areas can overlap once grown, so the nearest drawn rect wins
static func pick(rects: Array, p: Vector2) -> int:
	var best := -1
	var bd := INF
	for k in rects.size():
		var r: Rect2 = rects[k]
		if not touch(r).has_point(p):
			continue
		var q := Vector2(clampf(p.x, r.position.x, r.end.x), clampf(p.y, r.position.y, r.end.y))
		var d := q.distance_to(p)
		if d < bd:
			bd = d
			best = k
	return best


static func caps_width(s: String, size_pt: float, weight := 500) -> float:
	var fs := int(round(pt(size_of(size_pt))))
	return font(weight, 112.0, fs * 0.12).get_string_size(s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


static func text(ci, at: Vector2, s: String, size_pt: float, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT,
		width := -1.0, weight := 400) -> void:
	var fs := int(round(pt(size_of(size_pt))))
	ci.draw_string(font(weight, 100.0, 0.0), at, s, align, width, fs, col)


static func text_size(s: String, size_pt: float, weight := 400) -> Vector2:
	var fs := int(round(pt(size_of(size_pt))))
	return font(weight, 100.0, 0.0).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)


## the panel every card and sheet uses: smoke glass, a hairline, small corners
static func box(fill: Color, line: Color, radius_pt := 6.0, line_w := 1.0) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d|%.2f" % [fill.to_html(), line.to_html(), int(radius_pt * 10), int(line_w * 10), unit]
	if _boxes.has(key):
		return _boxes[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = line
	sb.set_border_width_all(maxi(1, int(round(pt(line_w)))) if line.a > 0.0 else 0)
	sb.set_corner_radius_all(int(round(pt(corner_of(radius_pt)))))
	sb.anti_aliasing = true
	_boxes[key] = sb
	return sb


static func panel(ci, r: Rect2, fill := Color(0, 0, 0, 0), line := Color(0, 0, 0, 0), radius_pt := 6.0) -> void:
	if fill.a <= 0.0:
		fill = a(SMOKE, GLASS_OVER)
	if line.a <= 0.0:
		line = a(HAIRLINE, 0.9)
	ci.draw_style_box(box(fill, line, radius_pt), r)


# ------------------------------------------------------------------ pixel icons
## each icon: a list of strokes on a 15 x 15 grid. ["L", pts...] polyline, ["C", cx, cy, r] ring, ["D", cx, cy, r] dot,
## ["R", x, y, w, h] filled block
const ICONS := {
	"battery": [["L", Vector2(2, 3), Vector2(12, 3), Vector2(12, 13), Vector2(2, 13), Vector2(2, 3)], ["R", 5, 1, 5, 2], ["L", Vector2(7, 5), Vector2(7, 11)], ["L", Vector2(4, 8), Vector2(10, 8)]],
	"chip": [["L", Vector2(3, 3), Vector2(11, 3), Vector2(11, 11), Vector2(3, 11), Vector2(3, 3)], ["R", 6, 6, 3, 3], ["L", Vector2(5, 0), Vector2(5, 2)], ["L", Vector2(9, 0), Vector2(9, 2)], ["L", Vector2(5, 12), Vector2(5, 14)], ["L", Vector2(9, 12), Vector2(9, 14)], ["L", Vector2(0, 5), Vector2(2, 5)], ["L", Vector2(0, 9), Vector2(2, 9)], ["L", Vector2(12, 5), Vector2(14, 5)], ["L", Vector2(12, 9), Vector2(14, 9)]],
	"fan": [["C", 7, 7, 6.0], ["D", 7, 7, 1.0], ["L", Vector2(7, 5), Vector2(6, 2), Vector2(8, 2)], ["L", Vector2(9, 7), Vector2(12, 6), Vector2(12, 8)], ["L", Vector2(7, 9), Vector2(8, 12), Vector2(6, 12)], ["L", Vector2(5, 7), Vector2(2, 8), Vector2(2, 6)]],
	"legs": [["R", 4, 0, 7, 3], ["L", Vector2(7, 3), Vector2(7, 12)], ["L", Vector2(3, 5), Vector2(7, 9)], ["R", 3, 12, 9, 2]],
	"ramp": [["L", Vector2(8, 2), Vector2(13, 2), Vector2(13, 10), Vector2(8, 10)], ["L", Vector2(8, 10), Vector2(1, 13)], ["L", Vector2(3, 3), Vector2(3, 9)], ["L", Vector2(1, 7), Vector2(3, 9), Vector2(5, 7)]],
	"plate": [["L", Vector2(1, 1), Vector2(13, 1), Vector2(13, 13), Vector2(1, 13), Vector2(1, 1)], ["D", 4, 4, 1.0], ["D", 10, 4, 1.0], ["D", 4, 10, 1.0], ["D", 10, 10, 1.0], ["L", Vector2(5, 8), Vector2(7, 6), Vector2(8, 8), Vector2(10, 6)]],
	"pod": [["L", Vector2(2, 4), Vector2(9, 4), Vector2(12, 6), Vector2(12, 9), Vector2(9, 11), Vector2(2, 11), Vector2(2, 4)], ["L", Vector2(5, 4), Vector2(5, 11)], ["L", Vector2(13, 5), Vector2(14, 4)], ["L", Vector2(13, 10), Vector2(14, 11)]],
	"settings": [["L", Vector2(1, 3), Vector2(13, 3)], ["L", Vector2(1, 7), Vector2(13, 7)], ["L", Vector2(1, 11), Vector2(13, 11)], ["R", 8, 2, 3, 3], ["R", 3, 6, 3, 3], ["R", 9, 10, 3, 3]],
	"fuel": [["L", Vector2(3, 4), Vector2(11, 4), Vector2(11, 14), Vector2(3, 14), Vector2(3, 4)], ["L", Vector2(8, 3), Vector2(8, 1), Vector2(4, 1), Vector2(4, 3)], ["L", Vector2(11, 3), Vector2(13, 1)], ["L", Vector2(5, 7), Vector2(9, 12)], ["L", Vector2(9, 7), Vector2(5, 12)]],
	"weather": [["L", Vector2(3, 8), Vector2(1, 7), Vector2(1, 5), Vector2(3, 4), Vector2(5, 1), Vector2(8, 1), Vector2(10, 4), Vector2(13, 5), Vector2(13, 7), Vector2(11, 8), Vector2(3, 8)], ["L", Vector2(3, 11), Vector2(2, 13)], ["L", Vector2(7, 11), Vector2(6, 13)], ["L", Vector2(11, 11), Vector2(10, 13)]],
	"peak": [["L", Vector2(0, 13), Vector2(5, 3), Vector2(8, 8), Vector2(10, 5), Vector2(14, 13), Vector2(0, 13)], ["L", Vector2(3, 7), Vector2(5, 9), Vector2(7, 7)]],
	"clean": [["L", Vector2(7, 1), Vector2(11, 7), Vector2(11, 10), Vector2(9, 13), Vector2(5, 13), Vector2(3, 10), Vector2(3, 7), Vector2(7, 1)], ["L", Vector2(5, 9), Vector2(6, 11)]],
	"temp": [["L", Vector2(5, 9), Vector2(5, 2), Vector2(6, 1), Vector2(8, 1), Vector2(9, 2), Vector2(9, 9)], ["C", 7, 11, 3.0], ["R", 6, 10, 3, 3], ["R", 7, 5, 1, 5]],
	"combat": [["L", Vector2(1, 1), Vector2(13, 13)], ["L", Vector2(13, 1), Vector2(1, 13)], ["L", Vector2(1, 4), Vector2(4, 1)], ["L", Vector2(10, 1), Vector2(13, 4)], ["L", Vector2(9, 12), Vector2(12, 9)], ["L", Vector2(2, 9), Vector2(5, 12)]],
	"firerule": [["C", 7, 7, 6.0], ["D", 4, 7, 1.0], ["D", 7, 7, 1.0], ["D", 10, 7, 1.0]],
	"scan": [["L", Vector2(1, 4), Vector2(1, 1), Vector2(4, 1)], ["L", Vector2(10, 1), Vector2(13, 1), Vector2(13, 4)],
			["L", Vector2(1, 10), Vector2(1, 13), Vector2(4, 13)], ["L", Vector2(10, 13), Vector2(13, 13), Vector2(13, 10)],
			["L", Vector2(7, 4), Vector2(7, 10)], ["L", Vector2(4, 7), Vector2(10, 7)]],
	"map": [["L", Vector2(1, 3), Vector2(5, 1), Vector2(9, 3), Vector2(13, 1), Vector2(13, 11), Vector2(9, 13), Vector2(5, 11), Vector2(1, 13), Vector2(1, 3)],
			["L", Vector2(5, 1), Vector2(5, 11)], ["L", Vector2(9, 3), Vector2(9, 13)]],
	"crew": [["D", 7, 3, 2.2], ["D", 2.5, 5, 1.6], ["D", 11.5, 5, 1.6], ["R", 4, 7, 7, 6], ["R", 0, 8, 4, 4], ["R", 11, 8, 4, 4]],
	"cargo": [["L", Vector2(1, 4), Vector2(7, 1), Vector2(13, 4), Vector2(13, 10), Vector2(7, 13), Vector2(1, 10), Vector2(1, 4)],
			["L", Vector2(1, 4), Vector2(7, 7), Vector2(13, 4)], ["L", Vector2(7, 7), Vector2(7, 13)]],
	"ship": [["L", Vector2(7, 0), Vector2(9, 5), Vector2(14, 8), Vector2(14, 10), Vector2(9, 10), Vector2(8, 13), Vector2(6, 13), Vector2(5, 10), Vector2(0, 10), Vector2(0, 8), Vector2(5, 5), Vector2(7, 0)]],
	"fly": [["L", Vector2(7, 1), Vector2(7, 10)], ["L", Vector2(3, 5), Vector2(7, 1), Vector2(11, 5)], ["R", 1, 12, 13, 2]],
	"land": [["L", Vector2(7, 0), Vector2(7, 9)], ["L", Vector2(3, 5), Vector2(7, 9), Vector2(11, 5)], ["R", 1, 12, 13, 2]],
	"up": [["L", Vector2(2, 9), Vector2(7, 4), Vector2(12, 9)], ["L", Vector2(2, 10), Vector2(7, 5), Vector2(12, 10)]],
	"down": [["L", Vector2(2, 4), Vector2(7, 9), Vector2(12, 4)], ["L", Vector2(2, 5), Vector2(7, 10), Vector2(12, 5)]],
	"torch": [["L", Vector2(1, 5), Vector2(5, 5), Vector2(5, 9), Vector2(1, 9), Vector2(1, 5)], ["L", Vector2(5, 5), Vector2(8, 3), Vector2(8, 11), Vector2(5, 9)],
			["L", Vector2(10, 4), Vector2(13, 2)], ["L", Vector2(10, 7), Vector2(14, 7)], ["L", Vector2(10, 10), Vector2(13, 12)]],
	"camera": [["L", Vector2(1, 4), Vector2(13, 4), Vector2(13, 12), Vector2(1, 12), Vector2(1, 4)], ["L", Vector2(4, 4), Vector2(5, 2), Vector2(9, 2), Vector2(10, 4)], ["C", 7, 8, 2.4]],
	"clock": [["C", 7, 7, 6.2], ["L", Vector2(7, 3), Vector2(7, 7), Vector2(10, 9)]],
	"device": [["L", Vector2(4, 0), Vector2(10, 0)], ["L", Vector2(4, 14), Vector2(10, 14)], ["L", Vector2(2, 2), Vector2(12, 2), Vector2(12, 12), Vector2(2, 12), Vector2(2, 2)],
			["L", Vector2(7, 4), Vector2(10, 7), Vector2(7, 10), Vector2(4, 7), Vector2(7, 4)]],
	"close": [["L", Vector2(3, 3), Vector2(11, 11)], ["L", Vector2(11, 3), Vector2(3, 11)]],
	"waypoint": [["L", Vector2(7, 1), Vector2(13, 7), Vector2(7, 13), Vector2(1, 7), Vector2(7, 1)], ["D", 7, 7, 1.2]],
	"camp": [["L", Vector2(0, 13), Vector2(7, 1), Vector2(14, 13), Vector2(0, 13)], ["L", Vector2(7, 1), Vector2(7, 6)], ["L", Vector2(5, 13), Vector2(7, 8), Vector2(9, 13)]],
	"cave": [["L", Vector2(1, 13), Vector2(1, 8), Vector2(3, 4), Vector2(7, 1), Vector2(11, 4), Vector2(13, 8), Vector2(13, 13)],
			["L", Vector2(4, 13), Vector2(4, 9), Vector2(7, 6), Vector2(10, 9), Vector2(10, 13)]],
	"danger": [["L", Vector2(7, 1), Vector2(13, 13), Vector2(1, 13), Vector2(7, 1)], ["L", Vector2(7, 5), Vector2(7, 9)], ["R", 7, 11, 1, 1]],
	"rover": [["L", Vector2(0, 6), Vector2(14, 6), Vector2(14, 10), Vector2(0, 10), Vector2(0, 6)], ["L", Vector2(3, 6), Vector2(5, 2), Vector2(10, 2), Vector2(11, 6)],
			["D", 3, 11, 1.8], ["D", 7, 11, 1.8], ["D", 11, 11, 1.8]],
	"health": [["L", Vector2(1, 1), Vector2(13, 1), Vector2(13, 13), Vector2(1, 13), Vector2(1, 1)], ["R", 6, 3, 3, 9], ["R", 3, 6, 9, 3]],
	"oxygen": [["C", 5, 6, 3.6], ["L", Vector2(10, 9), Vector2(13, 9), Vector2(13, 11), Vector2(10, 11), Vector2(10, 13), Vector2(13, 13)]],
	"talk": [["L", Vector2(1, 2), Vector2(13, 2), Vector2(13, 9), Vector2(6, 9), Vector2(3, 12), Vector2(3, 9), Vector2(1, 9), Vector2(1, 2)]],
	"drive": [["C", 7, 7, 6.2], ["D", 7, 7, 1.4], ["L", Vector2(1, 7), Vector2(5, 7)], ["L", Vector2(9, 7), Vector2(13, 7)], ["L", Vector2(7, 9), Vector2(7, 13)]],
	"brake": [["C", 7, 7, 4.6], ["L", Vector2(5.9, 9.6), Vector2(5.9, 4.6), Vector2(7.8, 4.6), Vector2(8.5, 5.9), Vector2(7.8, 7.2), Vector2(5.9, 7.2)], ["L", Vector2(1.9, 2.2), Vector2(0.7, 7), Vector2(1.9, 11.8)], ["L", Vector2(12.1, 2.2), Vector2(13.3, 7), Vector2(12.1, 11.8)]],
	"exit": [["L", Vector2(7, 1), Vector2(1, 1), Vector2(1, 13), Vector2(7, 13)], ["L", Vector2(4, 7), Vector2(13, 7)], ["L", Vector2(10, 4), Vector2(13, 7), Vector2(10, 10)]],
	"enter": [["L", Vector2(7, 1), Vector2(13, 1), Vector2(13, 13), Vector2(7, 13)], ["L", Vector2(1, 7), Vector2(10, 7)], ["L", Vector2(7, 4), Vector2(10, 7), Vector2(7, 10)]],
	"ping": [["D", 7, 7, 1.3], ["C", 7, 7, 4.0], ["L", Vector2(1, 4), Vector2(1, 1), Vector2(4, 1)], ["L", Vector2(13, 10), Vector2(13, 13), Vector2(10, 13)]],
	"back": [["L", Vector2(9, 2), Vector2(4, 7), Vector2(9, 12)], ["L", Vector2(10, 2), Vector2(5, 7), Vector2(10, 12)]],
	"you": [["D", 7, 3, 2.2], ["L", Vector2(7, 5), Vector2(7, 10)], ["L", Vector2(3, 7), Vector2(11, 7)], ["L", Vector2(7, 10), Vector2(4, 14)], ["L", Vector2(7, 10), Vector2(10, 14)]],
	"globe": [["C", 7, 7, 6.0], ["L", Vector2(1, 7), Vector2(13, 7)], ["L", Vector2(7, 1), Vector2(4, 4), Vector2(4, 10), Vector2(7, 13)], ["L", Vector2(7, 1), Vector2(10, 4), Vector2(10, 10), Vector2(7, 13)]],
	"centre": [["C", 7, 7, 4.0], ["L", Vector2(7, 0), Vector2(7, 3)], ["L", Vector2(7, 11), Vector2(7, 14)], ["L", Vector2(0, 7), Vector2(3, 7)], ["L", Vector2(11, 7), Vector2(14, 7)]],
	"plus": [["L", Vector2(2, 7), Vector2(12, 7)], ["L", Vector2(7, 2), Vector2(7, 12)]],
	"minus": [["L", Vector2(2, 7), Vector2(12, 7)]],
	"more": [["D", 2.5, 7, 1.3], ["D", 7, 7, 1.3], ["D", 11.5, 7, 1.3]],
	"home": [["L", Vector2(1, 7), Vector2(7, 1), Vector2(13, 7)], ["L", Vector2(3, 6), Vector2(3, 13), Vector2(11, 13), Vector2(11, 6)], ["L", Vector2(6, 13), Vector2(6, 9), Vector2(8, 9), Vector2(8, 13)]],
	"city": [["L", Vector2(1, 13), Vector2(1, 7), Vector2(4, 7), Vector2(4, 13)], ["L", Vector2(5, 13), Vector2(5, 3), Vector2(9, 3), Vector2(9, 13)], ["L", Vector2(7, 3), Vector2(7, 0)], ["L", Vector2(10, 13), Vector2(10, 6), Vector2(13, 6), Vector2(13, 13)], ["L", Vector2(0, 13), Vector2(14, 13)], ["R", 7, 6, 1, 1], ["R", 7, 9, 1, 1]],
	"town": [["L", Vector2(0, 13), Vector2(0, 6), Vector2(4, 3), Vector2(8, 6), Vector2(8, 13)], ["L", Vector2(8, 9), Vector2(14, 9), Vector2(14, 13)], ["L", Vector2(0, 13), Vector2(14, 13)], ["R", 3, 8, 2, 2]],
	"pad": [["L", Vector2(1, 1), Vector2(13, 1), Vector2(13, 13), Vector2(1, 13), Vector2(1, 1)], ["L", Vector2(4, 4), Vector2(4, 10)], ["L", Vector2(10, 4), Vector2(10, 10)], ["L", Vector2(4, 7), Vector2(10, 7)]],
	"wreck": [["L", Vector2(1, 12), Vector2(4, 8), Vector2(7, 10), Vector2(9, 5), Vector2(13, 3)], ["L", Vector2(9, 5), Vector2(11, 9)], ["R", 2, 13, 11, 1], ["D", 12, 1, 0.8]],
	"water": [["L", Vector2(0, 5), Vector2(3, 3), Vector2(7, 5), Vector2(11, 3), Vector2(14, 5)], ["L", Vector2(0, 10), Vector2(3, 8), Vector2(7, 10), Vector2(11, 8), Vector2(14, 10)]],
	"tree": [["L", Vector2(7, 0), Vector2(12, 8), Vector2(2, 8), Vector2(7, 0)], ["L", Vector2(7, 4), Vector2(13, 12), Vector2(1, 12), Vector2(7, 4)], ["L", Vector2(7, 12), Vector2(7, 14)]],
	"lock": [["R", 2, 6, 11, 8], ["L", Vector2(4, 6), Vector2(4, 3), Vector2(6, 1), Vector2(8, 1), Vector2(10, 3), Vector2(10, 6)]],
	"mast": [["L", Vector2(7, 5), Vector2(7, 11)], ["R", 6, 3, 3, 3], ["L", Vector2(4, 1), Vector2(3, 3), Vector2(3, 5), Vector2(4, 7)], ["L", Vector2(10, 1), Vector2(11, 3), Vector2(11, 5), Vector2(10, 7)], ["R", 3, 12, 9, 2]],
	"paint": [["R", 1, 1, 10, 4], ["L", Vector2(11, 3), Vector2(13, 3), Vector2(13, 7), Vector2(6, 7), Vector2(6, 9)], ["R", 5, 9, 3, 5]],
	"sun": [["C", 7, 7, 3.2], ["L", Vector2(7, 0), Vector2(7, 2)], ["L", Vector2(7, 12), Vector2(7, 14)], ["L", Vector2(0, 7), Vector2(2, 7)], ["L", Vector2(12, 7), Vector2(14, 7)],
			["L", Vector2(2, 2), Vector2(3, 3)], ["L", Vector2(11, 11), Vector2(12, 12)], ["L", Vector2(12, 2), Vector2(11, 3)], ["L", Vector2(2, 12), Vector2(3, 11)]],
	"water_can": [["L", Vector2(4, 1), Vector2(10, 1)], ["L", Vector2(3, 3), Vector2(11, 3), Vector2(11, 13), Vector2(3, 13), Vector2(3, 3)], ["R", 5, 7, 4, 4]],
	"pick": [["L", Vector2(1, 6), Vector2(4, 2), Vector2(8, 1), Vector2(12, 2), Vector2(14, 4)], ["L", Vector2(1, 6), Vector2(5, 4), Vector2(9, 3), Vector2(14, 4)], ["L", Vector2(8, 3), Vector2(3, 14)], ["L", Vector2(9, 3), Vector2(4, 14)]],
	"bolt": [["L", Vector2(9, 0), Vector2(3, 8), Vector2(7, 8), Vector2(5, 14), Vector2(11, 6), Vector2(7, 6), Vector2(9, 0)]],
	"crate": [["L", Vector2(1, 3), Vector2(13, 3), Vector2(13, 13), Vector2(1, 13), Vector2(1, 3)], ["L", Vector2(1, 3), Vector2(13, 13)], ["L", Vector2(13, 3), Vector2(1, 13)], ["R", 0, 1, 15, 1]],
	"box": [["L", Vector2(1, 5), Vector2(13, 5), Vector2(13, 13), Vector2(1, 13), Vector2(1, 5)], ["L", Vector2(0, 2), Vector2(14, 2), Vector2(14, 5), Vector2(0, 5), Vector2(0, 2)], ["R", 5, 8, 4, 1]],
	"search": [["C", 6, 6, 4.4], ["L", Vector2(9, 9), Vector2(13, 13)], ["L", Vector2(10, 9), Vector2(14, 13)]],
	"wrench": [["L", Vector2(2, 12), Vector2(8, 6)], ["L", Vector2(3, 13), Vector2(9, 7)], ["L", Vector2(8, 6), Vector2(8, 3), Vector2(10, 1)], ["L", Vector2(9, 7), Vector2(12, 7), Vector2(14, 5)], ["L", Vector2(10, 1), Vector2(11, 4), Vector2(14, 5)]],
	"beacon": [["D", 7, 5, 1.6], ["L", Vector2(7, 7), Vector2(7, 13)], ["L", Vector2(4, 13), Vector2(10, 13)], ["L", Vector2(3, 2), Vector2(2, 5), Vector2(3, 8)], ["L", Vector2(11, 2), Vector2(12, 5), Vector2(11, 8)]],
	"fire": [["L", Vector2(7, 1), Vector2(11, 6), Vector2(11, 9), Vector2(9, 12), Vector2(5, 12), Vector2(3, 9), Vector2(3, 6), Vector2(5, 7), Vector2(7, 1)], ["L", Vector2(7, 7), Vector2(9, 10), Vector2(5, 10), Vector2(7, 7)], ["L", Vector2(1, 14), Vector2(13, 14)]],
	"medkit": [["L", Vector2(1, 4), Vector2(13, 4), Vector2(13, 13), Vector2(1, 13), Vector2(1, 4)], ["L", Vector2(5, 4), Vector2(5, 2), Vector2(9, 2), Vector2(9, 4)], ["R", 6, 6, 2, 6], ["R", 4, 8, 6, 2]],
	"rope": [["C", 7, 6, 4.5], ["C", 7, 6, 2.2], ["L", Vector2(10, 9), Vector2(12, 12), Vector2(10, 14)]],
	"board": [["L", Vector2(1, 1), Vector2(13, 1), Vector2(13, 10), Vector2(1, 10), Vector2(1, 1)], ["L", Vector2(4, 10), Vector2(4, 14)], ["L", Vector2(10, 10), Vector2(10, 14)], ["R", 3, 3, 4, 1], ["R", 3, 5, 8, 1], ["R", 3, 7, 6, 1]],
	"person": [["D", 7, 3, 2.4], ["L", Vector2(3, 14), Vector2(3, 9), Vector2(5, 7), Vector2(9, 7), Vector2(11, 9), Vector2(11, 14)]],
	"lamp": [["L", Vector2(5, 1), Vector2(9, 1)], ["L", Vector2(4, 3), Vector2(10, 3), Vector2(10, 11), Vector2(4, 11), Vector2(4, 3)], ["R", 6, 5, 2, 4], ["L", Vector2(3, 13), Vector2(11, 13)]],
	"eye": [["L", Vector2(0, 7), Vector2(4, 3), Vector2(10, 3), Vector2(14, 7), Vector2(10, 11), Vector2(4, 11), Vector2(0, 7)], ["D", 7, 7, 1.8]],
	"sneak": [["L", Vector2(0, 7), Vector2(4, 4), Vector2(10, 4), Vector2(14, 7)], ["L", Vector2(2, 9), Vector2(4, 10)], ["L", Vector2(7, 10), Vector2(7, 12)], ["L", Vector2(12, 9), Vector2(10, 10)]],
	"pistol": [["L", Vector2(1, 3), Vector2(13, 3), Vector2(13, 6), Vector2(9, 6), Vector2(8, 9), Vector2(6, 9), Vector2(5, 13), Vector2(1, 13), Vector2(3, 6), Vector2(1, 6), Vector2(1, 3)], ["L", Vector2(9, 3), Vector2(9, 2), Vector2(12, 2)]],
	"mag": [["L", Vector2(4, 3), Vector2(10, 3), Vector2(12, 13), Vector2(6, 13), Vector2(4, 3)], ["L", Vector2(5, 2), Vector2(9, 2)], ["L", Vector2(7, 6), Vector2(9, 6)]],
	"target": [["C", 7, 7, 5.0], ["L", Vector2(7, 0), Vector2(7, 4)], ["L", Vector2(7, 10), Vector2(7, 14)], ["L", Vector2(0, 7), Vector2(4, 7)], ["L", Vector2(10, 7), Vector2(14, 7)], ["D", 7, 7, 0.8]],
	"relax": [["C", 7, 7, 6.2], ["D", 5, 5, 0.8], ["D", 9, 5, 0.8], ["L", Vector2(4, 9), Vector2(6, 11), Vector2(8, 11), Vector2(10, 9)]],
	"journal": [["L", Vector2(2, 1), Vector2(12, 1), Vector2(12, 13), Vector2(2, 13), Vector2(2, 1)], ["L", Vector2(4, 1), Vector2(4, 13)], ["R", 6, 4, 4, 1], ["R", 6, 7, 4, 1]],
	"drink": [["L", Vector2(3, 2), Vector2(11, 2), Vector2(10, 13), Vector2(4, 13), Vector2(3, 2)], ["L", Vector2(4, 6), Vector2(10, 6)]],
	"eat": [["L", Vector2(4, 1), Vector2(4, 13)], ["L", Vector2(2, 1), Vector2(2, 5), Vector2(6, 5), Vector2(6, 1)], ["L", Vector2(10, 13), Vector2(10, 1), Vector2(12, 4), Vector2(12, 8), Vector2(10, 8)]],
	"rest": [["L", Vector2(1, 9), Vector2(13, 9), Vector2(13, 13)], ["L", Vector2(1, 6), Vector2(1, 13)], ["R", 3, 6, 3, 3], ["L", Vector2(8, 1), Vector2(12, 1), Vector2(8, 5), Vector2(12, 5)]],
	"chalk": [["L", Vector2(2, 12), Vector2(10, 4), Vector2(12, 6), Vector2(4, 14), Vector2(2, 12)], ["L", Vector2(1, 3), Vector2(4, 1)], ["L", Vector2(1, 7), Vector2(7, 1)]],
	"gear": [["C", 7, 7, 3.0], ["L", Vector2(7, 0), Vector2(7, 2)], ["L", Vector2(7, 12), Vector2(7, 14)], ["L", Vector2(0, 7), Vector2(2, 7)], ["L", Vector2(12, 7), Vector2(14, 7)], ["L", Vector2(2, 2), Vector2(3, 3)], ["L", Vector2(11, 11), Vector2(12, 12)], ["L", Vector2(12, 2), Vector2(11, 3)], ["L", Vector2(2, 12), Vector2(3, 11)]],
	"suit": [["D", 7, 2, 1.8], ["L", Vector2(3, 6), Vector2(11, 6), Vector2(11, 13), Vector2(3, 13), Vector2(3, 6)], ["L", Vector2(1, 6), Vector2(1, 11)], ["L", Vector2(13, 6), Vector2(13, 11)], ["L", Vector2(7, 6), Vector2(7, 13)]],
	"hand": [["L", Vector2(3, 13), Vector2(3, 6), Vector2(5, 6), Vector2(5, 2), Vector2(7, 2), Vector2(7, 6), Vector2(9, 3), Vector2(11, 4), Vector2(11, 13), Vector2(3, 13)]],
}


## the icon as a texture (15 x 15, white on clear; tinted when drawn)
static func icon_tex(name: String) -> Texture2D:
	if _icons.has(name):
		return _icons[name]
	var t := ImageTexture.create_from_image(_icon_img(name))
	_icons[name] = t
	return t


## every icon in one picture (phone budget, 12-21): icons drawn from it batch together instead of a draw each
static var _atlas: ImageTexture
static var _cell := {}
static func _atlas_cell(name: String) -> Rect2:
	if _atlas == null:
		var names: Array = ICONS.keys()
		var cols := 16
		var rows := int(ceil(names.size() / float(cols))) + 1
		var img := Image.create(cols * 16, rows * 16, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		for k in names.size():
			var at := Vector2i((k % cols) * 16, (k / cols) * 16)
			img.blit_rect(_icon_img(String(names[k])), Rect2i(0, 0, 15, 15), at)
			_cell[String(names[k])] = Rect2(at, Vector2(15, 15))
		_atlas = ImageTexture.create_from_image(img)
	return _cell.get(name, _cell.get("more", Rect2(0, 0, 15, 15)))


static func _icon_img(name: String) -> Image:
	var img := Image.create(15, 15, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var on := Color(1, 1, 1, 1)
	for s in ICONS.get(name, ICONS["more"]):
		match String(s[0]):
			"L":
				for i in range(1, s.size() - 1):
					_line(img, s[i], s[i + 1], on)
			"C":
				var c := Vector2(s[1], s[2])
				var r: float = s[3]
				for y in 15:
					for x in 15:
						var d := Vector2(x, y).distance_to(c)
						if absf(d - r) < 0.55:
							img.set_pixel(x, y, on)
			"D":
				var c2 := Vector2(s[1], s[2])
				for y in 15:
					for x in 15:
						if Vector2(x, y).distance_to(c2) <= float(s[3]) + 0.25:
							img.set_pixel(x, y, on)
			"R":
				for y in range(int(s[2]), int(s[2]) + int(s[4])):
					for x in range(int(s[1]), int(s[1]) + int(s[3])):
						if x >= 0 and y >= 0 and x < 15 and y < 15:
							img.set_pixel(x, y, on)
	return img


static func _line(img: Image, p0: Vector2, p1: Vector2, col: Color) -> void:
	var x0 := int(round(p0.x))
	var y0 := int(round(p0.y))
	var x1 := int(round(p1.x))
	var y1 := int(round(p1.y))
	var dx := absi(x1 - x0)
	var dy := -absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx + dy
	while true:
		if x0 >= 0 and y0 >= 0 and x0 < 15 and y0 < 15:
			img.set_pixel(x0, y0, col)
		if x0 == x1 and y0 == y1:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x0 += sx
		if e2 <= dx:
			err += dx
			y0 += sy


## draw an icon centred at c, about size_pt points tall, snapped to whole screen pixels per icon pixel (crisp)
static func icon(ci, name: String, c: Vector2, size_pt: float, col: Color) -> void:
	var want := pt(size_pt) * phys / 15.0                 # screen pixels per icon pixel
	var px := maxf(1.0, round(want)) / maxf(phys, 0.001)   # back in game px
	var s := px * 15.0
	var tl := c - Vector2(s, s) * 0.5
	if phys > 0.0:
		tl = (tl * phys).round() / phys
	var cell := _atlas_cell(name)
	ci.draw_texture_rect_region(_atlas, Rect2(tl, Vector2(s, s)), cell, col)
