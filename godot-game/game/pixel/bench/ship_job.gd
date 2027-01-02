class_name ShipJob
extends RefCounted
## One machine opened up in front of him, and what his hands do to it (Grigor 2027-01-01: "I want to see more details
## visually too and have some sort of gameplay mechanic if I decide to fix it myself or maintain it that is related to
## each system"). A job draws the machine in its own state of wear, and while it is `live` the lower part of the picture
## holds what he moves. Each system has its own (ShipJobs.KINDS). Rules for all: nobody fails; a slip only takes a little
## off the result; what he grips is amber, where it belongs is teal; no gauge lies under the finger that works it.
## The picture is W wide and TOP high, ALL with the bench below it. Points come in the same measure.

const W := 172
const TOP := 112
const ALL := 204
const AMBER := Color("f4ac3c")
const DOWN := Color("b77a24")
const TEAL := Color("6fc7bb")
const KEEP := Color("3b9a8f")
const RED := Color("ff8078")
const PALE := Color("ece9e3")
const INK := Color("101316")
const DARK := Color("3c2c10")

var g: Pix
var v := 1.0                          # how good the machine is, 0..1 (what the picture shows)
var live := false                     # under his hands
var fit := false                      # with a new part
var part := "coil"
var t := 0.0
var step := 0                         # done of `of`, the little marks at the top
var of := 3
var slips := 0
var done := false
var slip_says := ""
var says := ""                        # what to do now, when it changes on the way
var flash := 0.0
var sounds: Array = []                # [name, loudness]: the window plays them
var _bits: Array = []


## where the part sits in the picture (Vector2.ZERO: the job handles it itself)
func slot_at() -> Vector2:
	return Vector2(148, 56)


## what is bad about it, for the label; and where that label points
func bad() -> String:
	return "Worn"


func task() -> String:
	return ""


## two fingers at once?
func two_hands() -> bool:
	return false


## fitting a part is its first step: pull the old one out, slide the new one in
func swaps() -> bool:
	return slot_at() != Vector2.ZERO


## does it move while he only looks at it?
func moves() -> bool:
	return false


func begin() -> void:
	pass


func draw() -> void:
	pass


func tick(_dt: float) -> void:
	pass


func down(_p: Vector2, _i := 0) -> void:
	pass


func move(_p: Vector2) -> void:
	pass


func up() -> void:
	pass


## finger i lets go (a job for two hands tells them apart)
func let_go(_i: int) -> void:
	up()


## a part that is laid on the picture instead of slid into a slot: where its middle goes, half its size, what he is told,
## and how it looks. The job has a `laid` and hears by it that the part is on.
func lay_at() -> Vector2:
	return Vector2(86, 56)


func lay_half() -> Vector2:
	return Vector2(27, 19)


func swap_says() -> String:
	return "Drag the new patch over the crack"


func draw_part(x: float, y: float, old: bool) -> void:
	g.part(part, x, y, old)


# ------------------------------------------------------------------ for the jobs
func slip(why: String) -> void:
	slips += 1
	slip_says = why
	flash = 0.25
	snd("ui_release", 1.6)


func win() -> void:
	done = true


func say(s: String) -> void:
	says = s


func snd(n: String, vol := 1.0) -> void:
	if sounds.size() < 4:
		sounds.append([n, vol])


func click() -> void:
	snd("ui_tick")


func clunk() -> void:
	snd("ui_press")


func good() -> void:
	snd("ui_ring", 0.8)


func wall(c: Color, seed: int) -> void:
	g.plate(0, 0, W, TOP, c, (1.0 - v) * 0.5, seed)
	for e in [[6, 6], [165, 6], [6, 105], [165, 105]]:
		g.bolt(e[0], e[1], e[0])


func deck() -> void:
	g.box(0, TOP, W, ALL - TOP, Color("23282d"))
	g.box(0, TOP, W, 1, Color("4c545c"))
	for x in range(0, W, 24):
		g.box(x, TOP + 1, 1, ALL - TOP, Color("1d2226"))


func puff(kind: String, x: float, y: float) -> void:
	if _bits.size() > 50:
		return
	match kind:
		"spark": _bits.append([kind, Vector2(x, y), Vector2(randf_range(-45, 45), -randf() * 70.0), 0.45])
		"steam": _bits.append([kind, Vector2(x, y), Vector2(randf_range(-5, 5), -16.0 - randf() * 10.0), 1.3])
		_: _bits.append([kind, Vector2(x, y), Vector2(0, 5), 1.1])


func bits(dt: float) -> void:
	for b in _bits:
		b[3] -= dt
		b[1] += b[2] * dt
		if b[0] != "steam":
			b[2].y += 170.0 * dt
	_bits = _bits.filter(func(b): return b[3] > 0.0)
	for b in _bits:
		var p: Vector2 = b[1]
		match b[0]:
			"steam": g.disc(p.x, p.y, 7.0 - b[3] * 3.0, Color(0.87, 0.91, 0.92, clampf(b[3] * 0.28, 0.0, 1.0)))
			"spark": g.line(p.x, p.y, p.x - b[2].x * 0.03, p.y - b[2].y * 0.03, Color("fff2b0") if b[3] > 0.2 else Color("f4903c"))
			_: g.box(p.x, p.y, 1, 3, Color("d79a3a"))


## how far along `p` turned round `c` since the last point
static func turned(c: Vector2, from: Vector2, to: Vector2) -> float:
	return Pix.turn((to - c).angle() - (from - c).angle())
