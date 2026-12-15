class_name AimFire
extends Node
## Aim-then-fire (old controls rule): he never fires by letting go of a stick. He aims first (tap a spot: an aim line
## shows where the muzzle points), and only then a FIRE button appears; the shot goes when he presses it. The aim
## drops when he walks off, sits, or after a few seconds of nothing. Greybox: one sidearm, a magazine item of
## 6 shots, a hit chance that falls when the target is far, rises when he kneels. A shot is noisy: hostiles near
## it come to look. Uses the fight system (world/combat.gd) for hostiles and tracers.

const RANGE := 25.0
const CONE := deg_to_rad(6.0)
const MAG := 6
const COOL := 0.5
const AIM_HOLD := 8.0

var main: Node3D
var pack: Pack
var aim := Vector2.ZERO            # world x z direction, zero = not aiming
var aim_t := 0.0
var enabled := true                # off while the fight system has its own captain weapon (combat.gd aim_at), see setup
var rounds := 0                    # loaded
var _cool := 0.0
var last_said := ""


func setup(m: Node3D, p: Pack) -> void:
	main = m
	pack = p
	var cb = m.get("combat")
	if cb != null and cb.has_method("aim_at"):
		enabled = false                # the fight system's own AIM button is live: this one stays dormant (logic kept, no buttons)


func has_gun() -> bool:
	return enabled and pack.count("sidearm") > 0


func aim_at(world_xz: Vector2) -> bool:
	if not has_gun():
		last_said = "No weapon in the pack."
		return false
	var c: Vector3 = main.captain.global_position
	var d := world_xz - Vector2(c.x, c.z)
	if d.length() < 0.3:
		return false
	aim = d.normalized()
	aim_t = AIM_HOLD
	main.captain.facing = aim
	return true


func aiming() -> bool:
	return aim != Vector2.ZERO


func can_fire() -> bool:
	return aiming() and has_gun() and _cool <= 0.0


## the HUD shows FIRE only while this is true
func fire_visible() -> bool:
	return aiming() and has_gun()


func reload() -> String:
	if rounds >= MAG:
		return "Magazine full."
	if pack.take("ammo", 1) <= 0:
		return "No magazines left."
	rounds = MAG
	return "Reloaded: %d rounds." % rounds


func fire() -> String:
	if not can_fire():
		return ""
	if rounds <= 0:
		last_said = reload()
		return last_said
	rounds -= 1
	_cool = COOL
	var cap: Node3D = main.captain
	var from := cap.global_position + Vector3(0, 1.3, 0)
	var best: Node3D = null
	var best_d := RANGE
	var combat = main.get("combat")
	if combat:
		for h in combat.alive_hostiles():
			var dv := Vector2(h.global_position.x - cap.global_position.x, h.global_position.z - cap.global_position.z)
			if dv.length() > RANGE or dv.length() < 0.5:
				continue
			if absf(aim.angle_to(dv.normalized())) > CONE:
				continue
			if dv.length() < best_d:
				best_d = dv.length()
				best = h
	var said := "Bang. Nothing in the line."
	var end := from + Vector3(aim.x, 0, aim.y) * 12.0
	if best:
		var chance := 0.75 - 0.012 * best_d
		if cap.stance >= 1:
			chance += 0.12
		if cap.moving_speed > 0.3:
			chance -= 0.25
		var hit := randf() < clampf(chance, 0.1, 0.95)
		end = best.global_position + Vector3(0, 1.0, 0)
		if hit:
			best.hp -= 1
			said = "Hit."
			if best.hp <= 0:
				best.state = "down"
				best.rotation.x = -1.45
				best.position.y += 0.15
				said = "Target down."
		else:
			said = "Missed."
		if best.state != "down":
			best.notice = 1.3
			best._last = cap.global_position
	if combat:
		combat.shots.append({"a": from, "b": end, "t": 0.16, "hit": best != null, "hostile": false})
	main.captain.facing = aim
	last_said = "%s (%d left)" % [said, rounds]
	return last_said


func _process(dt: float) -> void:
	_cool = maxf(0.0, _cool - dt)
	if aiming():
		aim_t -= dt
		var cap = main.captain
		if aim_t <= 0.0 or cap.mode != "world" or cap.moving_speed > 1.0:
			aim = Vector2.ZERO
