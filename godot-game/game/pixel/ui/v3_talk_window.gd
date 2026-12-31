class_name V3TalkWindow
extends RefCounted
## The conversation window (Grigor 12-29 16:22Z picked "Faces": "Dark glass with a pixel portrait beside the words").
## A sheet of dark glass along the bottom: who speaks and their portrait, what they say, and up to four things he can
## say back (five on a person's own page, V3Tales, when the phone stands up). One speaker at a time. Anyone may open it: Halden's people, the crew with an idea, a raider who sits down.
##
##   hud.talk.open(who, line, rows, opts)
##     who   {id, name, role, node (Node3D: the view moves to them, it closes when he walks off), kind "town"|"crew"|"foe"}
##     line  what they say
##     rows  [[id, his words, tag, crew]]  tag = what sways it, at the right ("Nerve"), crew = true: teal, a crew member's.
##           The last row with leave = true (5th) is what a tap outside means.
##           6th: hint [lead, verdict, tone], small under his words: what the reply is and how it will go (V3Hints)
##     opts  pick: Callable(id, words)     a row was tapped (the window stays open: call open() again, or close())
##           you:  [name, words, crew]     what was just said to them, small above their answer
##           chips: [[words, bad]]         what the last choice did
##           quick: true                   no letter by letter
##           leave: Callable               what a tap outside does when no row is a goodbye (else the rows blink)
##           top_h: pt, top_draw: Callable(c, Rect2), top_tap: Callable(p) -> bool
##                                         a free strip above the speaker (the crew's five faces)
##   hud.talk.close(), .is_open(), .rect(), .row_rects(), signal chosen(id), signal closed
##
## Words are never cut: every line wraps and the sheet grows with them. No amber on the rows (nothing here is "the"
## button). Drawn through V3Hud's batch like the rest; the hud asks it to draw and hands it its touches.

signal chosen(id: String)
signal closed

const PAD := 14.0
const GAP := 4.0
const FACE := 76.0
const CREW_FACES := ["kaia", "rook", "mira", "odile", "sefu", "ama", "toby", "wenna"]      # v3_faces_crew.png, 40 x 40 each
## v3_faces_town.png, 84 x 84 each, 8 in a row (made by tools/v3_faces/folk.py; run it again when their clothes change)
const TOWN_FACES := ["juno", "rhea", "ruk", "marlo", "nadia", "halvar", "senna", "wenna", "petr", "ama", "lio", "doran", "teodor", "saba",
	"bex", "oren", "cass", "ivo", "tamsin", "gus", "yara", "kofi", "ansel", "miri", "toby", "lena", "niko",
	"brann", "vella", "dax", "runa", "emil", "suri", "jory", "kesh",
	"isko", "edda", "bram", "liv", "tove", "maren", "cato", "reva", "dita", "hild", "pim", "zora"]
static var guests := {}             # people of generated places (PlaceFolk) -> their spare portrait
const SHAPE := 13.0                 # pt, the column of the hint's little shape
const SPEAK_CPS := 95.0

var hud
var who := {}
var line := ""
var rows: Array = []
var opts := {}
var t := 0.0                       # seconds since this line came up
var up := 0.0                      # 0..1 the sheet coming in
var _open := false
var _pressed := -1
var _key := ""
var _box := Rect2()
var _lay := {}
var _rr: Array = []                # the rows' rects
var _top_r := Rect2()
var _said_n := 0                   # letters in the line
var _nudge := 0.0
var _tight := false

static var _tex := {}


func _init(h) -> void:
	hud = h


func is_open() -> bool:
	return _open


func rect() -> Rect2:
	return _box if _open else Rect2()


## how many replies fit without hiding the two of them
func rows_max() -> int:
	var vs: Vector2 = hud.vsize()
	return 4 if vs.x > vs.y else 5


func row_rects() -> Array:
	return _rr if _open else []


func open(w: Dictionary, say: String, r: Array, o := {}) -> void:
	if not _open:
		up = 0.0
	_open = true
	who = w
	line = say
	rows = r.slice(0, 5) if r.size() > 5 else r
	opts = o
	t = 0.0
	_pressed = -1
	_key = ""
	layout()


func close() -> void:
	if not _open:
		return
	_open = false
	_rr = []
	_box = Rect2()
	closed.emit()


func typing() -> bool:
	return not bool(opts.get("quick", false)) and t * SPEAK_CPS < float(_said_n)


# ------------------------------------------------------------------ touches (the hud passes them on while it is open)
func down(p: Vector2) -> void:
	_pressed = -1 if typing() else V3Style.pick(_rr, p)


## a finger let go without wandering
func tap(p: Vector2) -> void:
	var was := _pressed
	_pressed = -1
	if typing():
		t = 1000.0                    # the first tap shows the rest of the line
		return
	if opts.has("top_tap") and _top_r.has_point(p) and bool((opts["top_tap"] as Callable).call(p)):
		return
	var k := V3Style.pick(_rr, p)
	if k >= 0 and k == was:
		pick(k)
	elif not _box.has_point(p):
		var l := leave_row()
		if l >= 0:
			pick(l)
		elif opts.has("leave"):
			(opts["leave"] as Callable).call()
		else:
			_nudge = 1.0              # someone waits for an answer: the rows blink once


func leave_row() -> int:
	for k in rows.size():
		if (rows[k] as Array).size() > 4 and bool(rows[k][4]):
			return k
	return -1


func pick(k: int) -> void:
	if k < 0 or k >= rows.size():
		return
	var id := String(rows[k][0])
	var words := String(rows[k][1])
	chosen.emit(id)
	if opts.has("pick"):
		(opts["pick"] as Callable).call(id, words)


func tick(delta: float) -> void:
	if not _open:
		return
	t += delta
	up = minf(1.0, up + delta * 6.0)
	_nudge = maxf(0.0, _nudge - delta * 1.6)
	layout()


# ------------------------------------------------------------------ layout (only when something changed)
func _fs(size_pt: float) -> int:
	# 16 pt speech is this window's own size: between the system's 14 and 20, read at arm's length
	return int(round(V3Style.pt(size_pt * (minf(1.0, V3Style.text_scale) if _tight else V3Style.text_scale))))


static func wrap_words(f: Font, s: String, fs: int, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	for para in s.split("\n"):
		var cur := ""
		for w in para.split(" ", false):
			var tr: String = w if cur == "" else cur + " " + w
			if cur != "" and f.get_string_size(tr, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
				out.append(cur)
				cur = w
			else:
				cur = tr
		out.append(cur)
	return out


static func hint_of(row: Array) -> Array:
	return row[5] if row.size() > 5 else []


static func _hint_words(h: Array) -> String:
	return String(h[0]) + (": " + String(h[1]) if String(h[1]) != "" else "")


func _widest(f: Font, ls: PackedStringArray, fs: int) -> float:
	var w := 0.0
	for l in ls:
		w = maxf(w, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
	return w


func layout() -> void:
	if not _open:
		return
	var vs: Vector2 = hud.vsize()
	var key := "%s|%.3f|%.2f|%.1f" % [vs, V3Style.unit, V3Style.text_scale, hud.safe_bottom]
	if key == _key:
		return
	_key = key
	var pt := V3Style.unit
	var wide: bool = vs.x > vs.y and vs.y < pt * 520.0
	_measure(vs, wide, 16.0)
	if _box.size.y > vs.y - hud.safe_top - hud.safe_bottom - pt * 60.0:
		_measure(vs, wide, 14.0)      # a lying phone and a long line: the next size down before anything is lost
	if wide and _box.size.y > vs.y - hud.safe_top - hud.safe_bottom - pt * 24.0:
		_measure(vs, wide, 14.0, true)      # still too long (bigger text on a lying phone): a wider sheet, plain size


func _measure(vs: Vector2, wide: bool, say_pt: float, tight := false) -> void:
	var pt := V3Style.unit
	_tight = tight
	var w := minf(vs.x - pt * 16, pt * (460.0 if wide else 560.0))
	if wide:
		w = minf(w, vs.x * 0.58) if not tight else minf(vs.x * 0.74, pt * 620.0)
	var x := vs.x - w - pt * 8 if wide else (vs.x - w) * 0.5
	var pad := pt * PAD
	var f4 := V3Style.font(400, 100.0, 0.0)
	var f5 := V3Style.font(500, 100.0, 0.0)
	var f6 := V3Style.font(600, 100.0, 0.0)
	var y := pad
	_lay = {"w": w, "say_fs": _fs(say_pt)}
	var top_h: float = pt * float(opts.get("top_h", 0.0))
	if top_h > 0.0:
		_lay["top"] = Rect2(Vector2(pad, y), Vector2(w - pad * 2.0, top_h))
		y += top_h + pt * 8
	# the portrait: whole screen pixels per art pixel, so it stays crisp
	var fc := face_of(String(who.get("id", "")), String(who.get("kind", "town")))
	var tx := pad
	var fsz := 0.0
	if not fc.is_empty():
		var src: Rect2 = fc["src"]
		var ph := maxf(V3Style.phys, 0.01)
		fsz = src.size.x * maxf(1.0, round(pt * FACE * ph / src.size.x)) / ph
		_lay["face"] = Rect2(Vector2(pad, y), Vector2(fsz, fsz))
		tx = pad + fsz + pt * 12
	var tw := w - pad - tx
	var y0 := y
	var n_fs := _fs(14)
	var r_fs := _fs(12)
	var name_s := String(who.get("name", ""))
	_lay["name"] = Vector2(tx, y + n_fs * 0.95)
	var nw: float = f6.get_string_size(name_s, HORIZONTAL_ALIGNMENT_LEFT, -1, n_fs).x
	var role_s := String(who.get("role", ""))
	var role_w: float = f5.get_string_size(role_s, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs).x
	if nw + pt * 8 + role_w > tw:
		y += n_fs * 1.25
		_lay["role"] = Vector2(tx, y + r_fs * 0.95)
		y += r_fs * 1.35
	else:
		_lay["role"] = Vector2(tx + nw + pt * 8, y + n_fs * 0.95)
		y += n_fs * 1.35
	var you: Array = opts.get("you", [])
	if not you.is_empty() and String(you[1]) != "":
		var yl := wrap_words(f4, "%s: %s" % [you[0], you[1]], r_fs, tw)
		_lay["you"] = [Vector2(tx, y + pt * 2 + r_fs * 0.95), yl, String(you[0]).length() + 1, you.size() > 2 and bool(you[2])]
		y += pt * 2 + yl.size() * r_fs * 1.3
	var sfs: int = _lay["say_fs"]
	var sl := wrap_words(f4, line, sfs, tw)
	_said_n = 0
	for l in sl:
		_said_n += l.length()
	_lay["say"] = [Vector2(tx, y + pt * 4 + sfs * 0.95), sl]
	y += pt * 4 + sl.size() * sfs * 1.35
	y = maxf(y, y0 + fsz)
	# what the last choice did
	var chips := []
	for ch in opts.get("chips", []):
		var cl := wrap_words(f5, String(ch[0]), r_fs, w - pad * 2.0 - pt * 14)
		y += pt * 6 if chips.is_empty() else pt * 2
		chips.append([Vector2(pad + pt * 14, y + r_fs * 0.95), cl, ch.size() > 1 and bool(ch[1])])
		y += cl.size() * r_fs * 1.3
	_lay["chips"] = chips
	y += pt * 12
	# his words
	var rl := []
	_rr = []
	var row_fs := _fs(14)
	for r in rows:
		var tag := String(r[2]) if r.size() > 2 else ""
		var rw := w - pad * 2.0
		var tl := PackedStringArray()
		var tagw := 0.0
		if tag != "":
			tl = wrap_words(f6, tag, r_fs, rw * 0.36)
			tagw = _widest(f6, tl, r_fs) + pt * 12
		var wl := wrap_words(f5, String(r[1]), row_fs, rw - pt * 24 - tagw)
		var hl := PackedStringArray()
		var hint := hint_of(r)
		if not hint.is_empty():
			hl = wrap_words(f5, _hint_words(hint), r_fs, rw - pt * 24 - tagw - (pt * SHAPE if String(hint[2]) != "" else 0.0))
		var h := maxf(pt * 44, maxf(wl.size() * row_fs * 1.3 + hl.size() * r_fs * 1.25, tl.size() * r_fs * 1.25) + pt * (16 if hl.is_empty() else 12))
		_rr.append(Rect2(Vector2(pad, y), Vector2(rw, h)))
		rl.append([wl, tl, hl])
		y += h + pt * GAP
	_lay["rows"] = rl
	y += pad - pt * GAP if not rows.is_empty() else 0.0
	_box = Rect2(Vector2(x, vs.y - hud.safe_bottom - y), Vector2(w, y))
	for k in _rr.size():
		_rr[k] = Rect2((_rr[k] as Rect2).position + _box.position, (_rr[k] as Rect2).size)
	_top_r = Rect2((_lay["top"] as Rect2).position + _box.position, (_lay["top"] as Rect2).size) if _lay.has("top") else Rect2()


# ------------------------------------------------------------------ portraits
static func _load_tex(n: String) -> Texture2D:
	if not _tex.has(n):
		var p := "res://pixel/ui/%s.png" % n
		_tex[n] = load(p) if ResourceLoader.exists(p) else null
	return _tex[n]


## {tex, src} of someone's portrait, {} for people who have none yet. The extra townsfolk are "ansel4", "miri9" ...:
## the number is dropped. A crew member and a townsperson can share a name, so the kind picks the picture.
static func face_of(id: String, kind := "town") -> Dictionary:
	if guests.has(id) and kind == "town" and _load_tex("v3_faces_pool") != null:
		var g: int = guests[id]
		return {"tex": _load_tex("v3_faces_pool"), "src": Rect2((g % 8) * 84 + 2, (g / 8) * 84 + 2, 80, 80)}
	var k := CREW_FACES.find(id.to_lower())
	if kind == "crew":
		return {"tex": _load_tex("v3_faces_crew"), "src": Rect2(k * 40, 0, 40, 40)} if k >= 0 and _load_tex("v3_faces_crew") != null else {}
	k = TOWN_FACES.find(id.rstrip("0123456789"))
	if k >= 0 and _load_tex("v3_faces_town") != null:
		return {"tex": _load_tex("v3_faces_town"), "src": Rect2((k % 8) * 84 + 2, (k / 8) * 84 + 2, 80, 80)}
	return {}


# ------------------------------------------------------------------ drawing
func draw(c) -> void:
	if not _open or _lay.is_empty():
		return
	var pt := V3Style.unit
	var al := up
	var o: Vector2 = _box.position + Vector2(0, (1.0 - up) * pt * 14)
	V3Style.panel(c, Rect2(o, _box.size), V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER * al), V3Style.a(V3Style.HAIRLINE, al), 14)
	if _lay.has("top") and opts.has("top_draw"):
		(opts["top_draw"] as Callable).call(c, Rect2((_lay["top"] as Rect2).position + o, (_lay["top"] as Rect2).size))
	if _lay.has("face"):
		var fr := Rect2((_lay["face"] as Rect2).position + o, (_lay["face"] as Rect2).size)
		var ph := maxf(V3Style.phys, 0.01)
		fr.position = (fr.position * ph).round() / ph
		var fc := face_of(String(who.get("id", "")), String(who.get("kind", "town")))
		c.draw_rect(fr, V3Style.a(V3Style.GLASS, al))
		c.draw_texture_rect_region(fc["tex"], fr, fc["src"], Color(1, 1, 1, al))
		c.draw_rect(fr, V3Style.a(V3Style.HAIRLINE, al), false, maxf(1.0, pt))
	var f4 := V3Style.font(400, 100.0, 0.0)
	var f5 := V3Style.font(500, 100.0, 0.0)
	var f6 := V3Style.font(600, 100.0, 0.0)
	var kind: String = String(who.get("kind", "town"))
	var ncol: Color = V3Style.DANGER_LINE if kind == "foe" else (V3Style.TEAL_LINE if kind == "crew" else V3Style.TEXT)
	c.draw_string(f6, o + _lay["name"], String(who.get("name", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(14), V3Style.a(ncol, al))
	c.draw_string(f5, o + _lay["role"], String(who.get("role", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, _fs(12), V3Style.a(V3Style.DIM_TEXT, al))
	var r_fs := _fs(12)
	if _lay.has("you"):
		var yy: Array = _lay["you"]
		var ls: PackedStringArray = yy[1]
		var head: String = ls[0].substr(0, int(yy[2]))
		for k in ls.size():
			var at: Vector2 = o + yy[0] + Vector2(0, k * r_fs * 1.3)
			var s: String = ls[k]
			if k == 0:
				c.draw_string(f6, at, head, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs, V3Style.a(V3Style.TEAL_LINE if yy[3] else V3Style.TEXT, al))
				at.x += f6.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs).x
				s = s.substr(head.length())
			c.draw_string(f4, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs, V3Style.a(V3Style.DIM_TEXT, al))
	var left := 1 << 20 if not typing() else int(t * SPEAK_CPS)
	var sfs: int = _lay["say_fs"]
	var say: Array = _lay["say"]
	for k in (say[1] as PackedStringArray).size():
		var s2: String = say[1][k]
		if left <= 0:
			break
		c.draw_string(f4, o + say[0] + Vector2(0, k * sfs * 1.35), s2.substr(0, left), HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, V3Style.a(V3Style.TEXT, al))
		left -= s2.length()
	if typing():
		return                         # his answers come up once they have finished
	for ch in _lay["chips"]:
		var col: Color = V3Style.DANGER_LINE if ch[2] else V3Style.TEAL_LINE
		var m: Vector2 = o + ch[0] + Vector2(-pt * 9, -r_fs * 0.33)
		var d := pt * 3.5
		c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, 0), m + Vector2(0, d), m + Vector2(-d, 0)]), V3Style.a(col, al))
		for k in (ch[1] as PackedStringArray).size():
			c.draw_string(f5, o + ch[0] + Vector2(0, k * r_fs * 1.3), ch[1][k], HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs, V3Style.a(col if ch[2] else V3Style.TEXT, al))
	var row_fs := _fs(14)
	for k in _rr.size():
		var r := Rect2((_rr[k] as Rect2).position + o - _box.position, (_rr[k] as Rect2).size)
		var hot := k == _pressed
		var g := 0.95 if hot else 0.72 + 0.25 * _nudge
		V3Style.panel(c, r, V3Style.a(V3Style.HAIRLINE if hot else V3Style.GLASS, g * al), V3Style.a(V3Style.HAIRLINE, (0.9 if _nudge > 0.0 else 0.0) * al), 6)
		var wl: PackedStringArray = _lay["rows"][k][0]
		var tl: PackedStringArray = _lay["rows"][k][1]
		var row: Array = rows[k]
		var bye: bool = row.size() > 4 and bool(row[4])
		var hl: PackedStringArray = _lay["rows"][k][2]
		var ty := r.get_center().y - (wl.size() * row_fs * 1.3 + hl.size() * r_fs * 1.25) * 0.5 + row_fs * 1.0
		for i in wl.size():
			c.draw_string(f5, Vector2(r.position.x + pt * 12, ty + i * row_fs * 1.3), wl[i], HORIZONTAL_ALIGNMENT_LEFT, -1, row_fs, V3Style.a(V3Style.DIM_TEXT if bye else V3Style.TEXT, al))
		if not hl.is_empty():
			_draw_hint(c, Vector2(r.position.x + pt * 12, ty + (wl.size() - 1) * row_fs * 1.3 + row_fs * 0.3 + r_fs * 0.98), hint_of(row), hl, r_fs, al)
		var gy := r.get_center().y - tl.size() * r_fs * 1.25 * 0.5 + r_fs * 0.98
		for i in tl.size():
			var tw2: float = f6.get_string_size(tl[i], HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs).x
			c.draw_string(f6, Vector2(r.end.x - pt * 12 - tw2, gy + i * r_fs * 1.25), tl[i], HORIZONTAL_ALIGNMENT_LEFT, -1, r_fs,
				V3Style.a(V3Style.TEAL_LINE if row.size() > 3 and bool(row[3]) else V3Style.TEXT, al))


## the small line under a reply: a shape, what he is after, how it will go. The shape says it without the colour:
## up = good, a half diamond = partly or at a price, a flat bar = nothing comes of it, down = bad
func _draw_hint(c, at: Vector2, hint: Array, ls: PackedStringArray, fs: int, al: float) -> void:
	var pt := V3Style.unit
	var f5 := V3Style.font(500, 100.0, 0.0)
	var tone := String(hint[2])
	var col: Color = {"good": V3Style.TEAL_LINE, "bad": V3Style.DANGER_LINE, "some": V3Style.TEXT}.get(tone, V3Style.DIM_TEXT)
	if tone != "":
		var m := at + Vector2(pt * 4, -fs * 0.35)
		var d := pt * 4.0
		match tone:
			"good":
				c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, d * 0.8), m + Vector2(-d, d * 0.8)]), V3Style.a(col, al))
			"bad":
				c.draw_colored_polygon(PackedVector2Array([m + Vector2(-d, -d * 0.8), m + Vector2(d, -d * 0.8), m + Vector2(0, d)]), V3Style.a(col, al))
			"some":
				c.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -d), m + Vector2(0, d), m + Vector2(-d, 0)]), V3Style.a(col, al))
				c.draw_polyline(PackedVector2Array([m + Vector2(0, -d), m + Vector2(d, 0), m + Vector2(0, d)]), V3Style.a(col, al), maxf(1.0, pt))
			_:
				c.draw_rect(Rect2(m - Vector2(d, pt), Vector2(d * 2.0, pt * 2.0)), V3Style.a(col, al))
		at.x += pt * SHAPE
	var lead := String(hint[0]).length() + (2 if String(hint[1]) != "" else 0)       # letters before the verdict
	for l in ls:
		var a: String = l.substr(0, maxi(0, lead))
		if a != "":
			c.draw_string(f5, at, a, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, V3Style.a(V3Style.DIM_TEXT, al))
		if a.length() < l.length():
			c.draw_string(f5, at + Vector2(f5.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, 0), l.substr(a.length()), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, V3Style.a(col, al))
		lead -= l.length() + 1
		at.y += fs * 1.25


# ------------------------------------------------------------------ the view: the two of them stand clear above the sheet
var _look_was := Vector3.ZERO
var _viewing := false
const VIEW_M := 19.0                 # metres of screen height while they talk (never further out than he already is)


func view(rig, captain: Node3D, delta: float) -> void:
	var n = who.get("node")
	var want: bool = _open and typeof(n) == TYPE_OBJECT and is_instance_valid(n) and captain != null and captain.visible \
		and rig.target == captain
	if not want:
		if _viewing:
			_viewing = false
			rig.look = _look_was
			rig.look_held = false
		if _mix > 0.0:
			_mix = maxf(0.0, _mix - delta * 2.2)
			rig.view_mix = smoothstep(0.0, 1.0, _mix)
		return
	if not _viewing:
		_viewing = true
		_look_was = Vector3.ZERO
		if _mix <= 0.0:
			rig.view_size = minf(VIEW_M if hud.vsize().y > hud.vsize().x else VIEW_M * 0.75, rig.size)
	_mix = minf(1.0, _mix + delta * 2.2)
	rig.view_mix = smoothstep(0.0, 1.0, _mix)
	var vs: Vector2 = hud.vsize()
	var mid: Vector3 = ((n as Node3D).global_position - captain.global_position) * 0.5
	mid.y = 0.0
	# where they should stand on the screen: the middle of what the sheet leaves free (beside it on a lying phone)
	var pt := V3Style.unit
	var free := Rect2(Vector2(0, hud.safe_top + pt * 50), Vector2(vs.x, _box.position.y - hud.safe_top - pt * 50))
	if _box.position.x > vs.x * 0.35:
		free = Rect2(Vector2(0, hud.safe_top), Vector2(_box.position.x, vs.y - hud.safe_top))
	var off: Vector2 = free.get_center() - vs * 0.5
	var mpp: float = rig.view_size / vs.y
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, rig.yaw)
	var down_dir := Vector3(0, 0, 1).rotated(Vector3.UP, rig.yaw)
	rig.look_held = true
	rig.look = mid - right * off.x * mpp - down_dir * off.y * mpp / sin(deg_to_rad(rig.PITCH_DEG))


var _mix := 0.0
