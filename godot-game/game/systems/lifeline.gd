class_name Lifeline
extends Node
## Health, death and waking in your bed (ported from the old game's death rule: respawn in the ship bed).
## hp is the hard number behind the mobiGlas health bar. It drains on thirst, hunger, no air and wounds, and
## comes back slowly when he is fed and watered. At zero he dies: the screen goes black, and he wakes in the
## T-20's bunk, a little shaken (water, food and rest back to half or better), the wound cleared. Anything may
## call damage(amount, cause), for example a fight or a hard fall.

signal died(cause: String)

var main: Node3D
var hp := 1.0
var dead := false
var deaths := 0
var cause := ""
var last_cause := ""
var _fade: ColorRect
var _drain_cause := ""


func setup(m: Node3D) -> void:
	main = m


func damage(amount: float, why: String) -> void:
	if dead:
		return
	hp = clampf(hp - amount, 0.0, 1.0)
	_drain_cause = why
	if hp <= 0.0:
		die(why)


func _process(dt: float) -> void:
	if dead or main.vitals == null:
		return
	var v = main.vitals
	var cap = main.captain
	var t20: T20Ship = main.get("t20")
	if t20 and t20.flying:
		return                               # in the seat nothing reaches him
	var drain := 0.0
	var why := ""
	if v.water <= 0.01:
		drain += 0.004
		why = "thirst"
	if v.food <= 0.01:
		drain += 0.0015
		why = why if why != "" else "hunger"
	var sealed_ok: bool = main.systems.gear != null and main.systems.gear.sealed() and main.systems.gear.suit_air > 0.0
	if v.o2 <= 0.01 and not sealed_ok:
		drain += 0.05
		why = "no air"
	if v.wound > 0.02:
		drain += v.wound * 0.05
		why = "wounds"
	if drain > 0.0:
		hp -= drain * dt
		_drain_cause = why
		if hp <= 0.0:
			die(why)
	elif v.water > 0.2 and v.food > 0.2 and hp < 1.0:
		hp = minf(1.0, hp + dt * 0.004)
	v.health = minf(v.health, hp)


func die(why: String) -> void:
	if dead:
		return
	dead = true
	deaths += 1
	cause = why
	last_cause = why
	hp = 0.0
	died.emit(why)
	main.captain.stop_route()
	if main.get("ui") != null:
		main.ui.toast("You died: %s." % why)
	if _fade == null and main.get("ui") != null:
		_fade = ColorRect.new()
		_fade.color = Color(0, 0, 0, 0)
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
		main.ui.add_child(_fade)
	if _fade:
		var tw := create_tween()
		tw.tween_property(_fade, "color:a", 1.0, 0.7)
		tw.tween_callback(respawn)
		tw.tween_interval(0.8)
		tw.tween_property(_fade, "color:a", 0.0, 1.2)
	else:
		respawn()


## wake in the bunk
func respawn() -> void:
	var t20: T20Ship = main.t20
	var life = main.systems.life if main.get("systems") else null
	var cap = main.captain
	if t20 and life:
		var p: Vector2 = life.spot_pos("bunk") + Vector2(0.45, -0.3)
		if t20.phase != "parked":
			t20.land()
		cap.place_world(t20.global_transform * Vector3(p.x, T20Ship.FLOOR_H + 0.05, -p.y))
		cap.visible = true
		cap.set_physics_process(true)
		t20.flying = false
	var v = main.vitals
	v.water = maxf(v.water, 0.6)
	v.food = maxf(v.food, 0.5)
	v.rest = maxf(v.rest, 0.8)
	v.wound = 0.0
	v.o2 = 1.0
	v.resting = false
	cap.stance = 0
	hp = 0.6
	dead = false
	var clk = main.systems.clock if main.get("systems") else null
	if clk:
		clk.advance_hours(6.0)
	if main.get("ui") != null:
		main.ui.toast("You wake in your bunk. It is %s." % (clk.clock_text() if clk else "later"))
