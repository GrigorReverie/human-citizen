class_name Tactics
extends Node
## TACTICAL VIEW (Grigor 2026-12-17: "I don't like the way the new tac view works. I'd like the functions and everything
## to be the way it is before I click tac view ... for tac view I want to just activate those"). The full-screen
## Tactics board is gone: TAC is a switch on the normal view. The same controls stay: the stick or a tap moves you, tap a
## squad face (or ALL / A / B) then a spot to send them, hold and drag for the ORDER panel, hold a face for its menu.
##
## TAC on adds only what a commander wants to see:
##   - every view cone: yours, the squad's, the watchers' and hostiles' (the cone rule: thin, fading with distance)
##   - the spot each member of the squad was assigned, as a small ring with their letter (ui/sight_lines.gd)
##   - the view pulls back just enough to keep the squad on screen (never more than 3 x what you had; your own
##     pinch zoom stays the base; leaving TAC puts it back)
##
## Orders live in the people, not in the view: a member sent to a spot keeps that spot RELATIVE TO YOU (people.gd
## `_station`), so when you walk the squad walks with you in the same formation, in TAC or out of it. Their stance,
## fire rule and what they do on arrival (guard, scan ...) stay until you give a new order, call them back or HOLD them.

const ZOOM_MAX_K := 3.0
const MARGIN := Vector2(78.0, 120.0)   # screen points kept clear at the sides (squad faces) and top / bottom (bars, buttons)

var main: Node3D
var is_open := false               # TAC is on (the name stays: the HUD, sight lines and tests ask it)
var _base := 0.0                   # the zoom as the player left it
var _applied := 0.0                # the zoom TAC last set (a different value on the rig = the player zoomed)
var _t := 0.0


func open() -> void:
	set_on(true)


func close() -> void:
	set_on(false)


func toggle() -> void:
	set_on(not is_open)


func set_on(on: bool) -> void:
	if on == is_open:
		return
	if on and main.people.squad.is_empty():
		main.ui.toast("No squad to command. Ask someone to join you first.")
		return
	is_open = on
	var rig = main.rig
	if on:
		_base = rig._goal
		_applied = rig._goal
		_t = 0.0
		main.ui.toast("Tactical view on: squad tags, team buttons and view cones. Your squad keeps its places round you.")
	else:
		if is_equal_approx(rig._goal, _applied):
			rig._goal = _base                        # untouched by hand: back to what it was
		main.people.clear_selection()                # the tags are hidden now, so nobody stays selected unseen
		main.ui.toast("Tactical view off. Orders and places stay.")
	if main.hud:
		main.hud.refresh_squad()


func _process(delta: float) -> void:
	if not is_open:
		return
	if main.people.squad.is_empty():
		set_on(false)
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var rig = main.rig
	if not is_equal_approx(rig._goal, _applied):
		_base = rig._goal                            # he pinched: that is the base now
	# how far past the safe part of the screen the farthest member stands (1 = just at the edge): the view scales by it
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var cam: Camera3D = rig.camera
	var hw := maxf(vs.x * 0.5 - MARGIN.x, 40.0)
	var hh := maxf(vs.y * 0.5 - MARGIN.y, 40.0)
	var k := 0.0
	var cap = main.captain
	if cap.mode == "world":
		for p in main.people.squad:
			if p.mode == "world" and p.hp > 0.0:
				var sp := cam.unproject_position(p.world_pos() + Vector3(0, 0.9, 0)) - vs * 0.5
				k = maxf(k, maxf(absf(sp.x) / hw, absf(sp.y) / hh))
	var goal := clampf(cam.size * maxf(k, 0.05), _base, _base * ZOOM_MAX_K)
	goal = clampf(goal, rig.ZOOM_MIN, minf(rig.ZOOM_MAX, 100.0))
	_applied = goal
	rig._goal = goal
