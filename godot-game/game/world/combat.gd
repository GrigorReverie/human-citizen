class_name Combat
extends Node
## Basic fights, ported from the old crew demo (Grigor 2026-12-15: "the fighting there was very basic, we can still
## implement it as it was"). Hostiles are placed from a menu (Place hostile / Clear hostiles / Hostiles fire).
##   - a hostile that has noticed someone (alert) shoots the nearest of the captain and the squad inside its cone
##     and 25 m, every 1.4 s; the captain's chance to be hit falls with cover (Cover.evaluate "seen")
##   - the squad follows its FIRE RULE: HOLD FIRE never, RETURN FIRE after being shot at, FIRE AT WILL at any
##     hostile in range; three hits put a hostile down, four put a squad member down (they stop and lie still)
##   - tracers are drawn by the sight lines layer (ui/sight_lines.gd) for a moment
## Greybox on purpose: no ammo, no wounds beyond a number, no captain gun yet.

const RANGE := 16.0              # base engagement range (was 25): shorter at night and in bad weather, see range_k()
const VIEW_HALF := 55.0          # degrees: the 110 degree view cone nobody shoots outside of
const HIT_HOSTILE := 0.40
const HIT_SQUAD := 0.40
const HIT_CAPTAIN := 0.38
const COSTS := 1.4

var main: Node3D
var hostiles: Array = []         # Watcher with hostile = true
var fire_on := true              # test switch: Hostiles fire
var shots: Array = []            # [{a: Vector3, b: Vector3, t: float, hit: bool, hostile: bool}]
var _clock := 0.0
var _said := {}
var aim_target: Watcher          # the captain's weapon: AIM picks a hostile, FIRE shoots (never fires by itself)
var _cap_cd := 0.0
const CAP_HIT := 0.5             # his chance, x0.6 while moving
const CONE_HALF := 10.0          # degrees: the 20 degree cone of his aim


## night and weather shorten how far anyone can see to shoot (main.night 1 = night preset)
func range_k() -> float:
	var w: Weather = main.get("weather")
	return (1.0 - 0.45 * float(main.get("night"))) * (w.sight_factor() if w else 1.0)


func _fol():
	return main.cover.foliage


## is `to` inside the view cone of someone at `from` facing `fwd` (flat vector), within `reach` metres?
func in_view(from: Vector3, fwd: Vector2, to: Vector3, reach: float) -> bool:
	var d := Vector2(to.x - from.x, to.z - from.z)
	if d.length() > reach or d.length() < 0.3:
		return false
	return absf(rad_to_deg(fwd.angle_to(d))) <= VIEW_HALF


func _stance_of(n) -> int:
	if n == main.captain:
		return int(main.captain.stance)
	if n is Person:
		return 1 if n.crouch else 0
	if n is Watcher:
		return 1 if n.cover_spot != null and n.cover_spot_ok else 0
	return 0


func place_hostile(x: float, z: float) -> void:
	var w: Watcher = main._add_watcher("Hostile", [Vector3(x, 0, z)], true)
	hostiles.append(w)
	main.ui.toast("Hostile placed. It reacts once it sees or hears someone.")


func clear_hostiles() -> void:
	aim_target = null
	for h in hostiles:
		if is_instance_valid(h):
			main.watchers.erase(h)
			main.hands.erase(h)
			h.queue_free()
	hostiles.clear()
	shots.clear()
	main.ui.toast("Hostiles cleared.")


func alive_hostiles() -> Array:
	var out := []
	for h in hostiles:
		if is_instance_valid(h) and h.hp > 0:
			out.append(h)
	return out


## ---- the captain's weapon: aim (AIM / tap a hostile), and he fires by himself inside a 20 degree cone ----
func gun_ready() -> bool:
	return main.get("status") == "combat" and main.captain.mode == "world"


func aimable(h) -> bool:
	if not (is_instance_valid(h) and h.hp > 0):
		return false
	var cap: Node3D = main.captain
	var reach := RANGE * range_k()
	return in_view(cap.global_position, cap.facing, h.global_position, reach) \
		and not CoverProps.blocked(cap.global_position + Vector3(0, 1.0, 0), h.global_position, _stance_of(h), _fol())


func nearest_aimable() -> Watcher:
	var best: Watcher = null
	var bd := 1e9
	for h in alive_hostiles():
		var d: float = h.global_position.distance_to(main.captain.global_position)
		if d < bd and aimable(h):
			bd = d
			best = h
	return best


func is_aiming() -> bool:
	return aim_target != null and aimable(aim_target) and gun_ready()


func aim_at(h: Watcher) -> void:
	if not gun_ready() or h == null:
		return
	if not aimable(h):
		main.ui.toast("Can't see that target from here.")
		return
	aim_target = h
	main.captain.stop_route()
	_turn_to(h)
	main.ui.toast("Aiming. He fires by himself while it is in the cone.")


func stop_aim() -> void:
	aim_target = null


func _turn_to(h: Watcher) -> void:
	var d: Vector3 = h.global_position - main.captain.global_position
	if Vector2(d.x, d.z).length() > 0.2:
		main.captain.facing = Vector2(d.x, d.z).normalized()


## he fires by himself while a hostile stands inside the 20 degree cone of his aim (Grigor 2026-12-15 07:55Z: "instead of a
## fire button, the character shoots automatically when I aim within a 20 degree cone at an enemy"). Aiming = AIM or a tap
## on the hostile turns him onto it; walking or steering that way works too. Called each frame from _process.
func _auto_fire() -> void:
	if not gun_ready() or _cap_cd > 0.0:
		return
	var cap: Node3D = main.captain
	var best: Watcher = null
	var ba := 1e9
	for h in alive_hostiles():
		var d: Vector3 = h.global_position - cap.global_position
		var flat := Vector2(d.x, d.z)
		if flat.length() > RANGE * range_k() or flat.length() < 0.5 or not aimable(h):
			continue
		var ang := absf(rad_to_deg(cap.facing.angle_to(flat)))
		if ang <= CONE_HALF and ang < ba:
			ba = ang
			best = h
	if best == null:
		return
	_cap_cd = 0.9
	var moving := Vector2(cap.velocity.x, cap.velocity.z).length() > 0.3
	var hit := randf() < CAP_HIT * (0.6 if moving else 1.0)
	shots.append({"a": cap.global_position + Vector3(0, 1.3, 0), "b": best.global_position + Vector3(0, 1.0, 0), "t": 0.16, "hit": hit, "hostile": false})
	best.notice = 1.3
	best._last = cap.global_position
	if hit:
		best.hp -= 1
		_hit_fx(best.global_position, cap.global_position)
		if best.hp <= 0:
			_hostile_down(best, null)
			if aim_target == best:
				aim_target = null


func _process(delta: float) -> void:
	_clock += delta
	_cap_cd = maxf(0.0, _cap_cd - delta)
	if aim_target != null:
		if not is_aiming():
			aim_target = null
		elif Vector2(main.captain.velocity.x, main.captain.velocity.z).length() < 0.3:
			_turn_to(aim_target)          # standing still: he keeps the muzzle on it
	_auto_fire()
	_bleed_trail(delta)
	for i in range(shots.size() - 1, -1, -1):
		shots[i]["t"] -= delta
		if shots[i]["t"] <= 0.0:
			shots.remove_at(i)
	var hs := alive_hostiles()
	if hs.is_empty():
		return
	var people: People = main.people
	var mates: Array = []
	for p in people.squad:
		if p.mode == "world" and p.visible and p.hp > 0.0:
			mates.append(p)
	for p in people.squad:
		if p.hp <= 0.0:
			p.order = "hold"
			p.path.clear()
	_hostile_turn(hs, mates, delta)
	_squad_cover(mates, hs, delta)
	_squad_turn(hs, mates, delta)


var _cover_t := 0.0
## hostiles that are alert step to the nearest cover from the nearest target (re-picked every 1.5 s)
func _hostile_cover(h: Watcher, cap: Node3D, mates: Array, delta: float) -> void:
	if h.state != "alert":
		h.cover_spot = null
		return
	h.cover_t -= delta
	if h.cover_t > 0.0:
		return
	h.cover_t = 1.5
	var foe: Vector3 = cap.global_position
	var fd := foe.distance_to(h.global_position)
	for p in mates:
		var q: Vector3 = p.world_pos()
		if q.distance_to(h.global_position) < fd:
			foe = q
			fd = q.distance_to(h.global_position)
	if fd > RANGE * range_k() * 1.4:
		h.cover_spot = null
		return
	var sp = CoverProps.spot_behind(h.global_position, foe, 9.0, _fol())
	h.cover_spot = null if sp == null else Vector3(sp.x, 0, sp.y)
	h.cover_spot_ok = false


func _squad_cover(mates: Array, hs: Array, delta: float) -> void:
	_cover_t -= delta
	if _cover_t > 0.0:
		return
	_cover_t = 1.5
	for p in mates:
		if p.order != "" or p.mode != "world":
			continue
		var wp: Vector3 = p.world_pos()
		var foe: Watcher = null
		var fd := RANGE * range_k() * 1.5
		for h in hs:
			var d := wp.distance_to(h.global_position)
			if d < fd:
				fd = d
				foe = h
		if foe == null:
			p.crouch = false
			continue
		if p.has_meta("cover_at") and wp.distance_to(p.get_meta("cover_at")) < 0.8:
			p.crouch = true
			continue
		var sp = CoverProps.spot_behind(wp, foe.global_position, 10.0, _fol())
		if sp != null and p.go_to("world", sp):
			p.set_meta("cover_at", Vector3(sp.x, wp.y, sp.y))
			p.run = true
		else:
			p.crouch = true

func _hostile_turn(hs: Array, mates: Array, delta: float) -> void:
	var cap: Node3D = main.captain
	for h in hs:
		var hp3: Vector3 = h.global_position
		var fwd := Vector2(-sin(h.rotation.y), -cos(h.rotation.y))
		# they notice the squad too: one of them in the cone and close enough alerts the hostile
		for p in mates:
			var wp: Vector3 = p.world_pos()
			var to := Vector2(wp.x - hp3.x, wp.z - hp3.z)
			if to.length() < 22.0 and fwd.dot(to.normalized()) > 0.5 and h.notice < 1.0:
				h.notice = minf(1.3, h.notice + 0.5 * delta)
				h._last = wp
		h.fire_cd -= delta
		_hostile_cover(h, cap, mates, delta)
		if not fire_on or h.state != "alert" or h.fire_cd > 0.0:
			continue
		var best: Variant = null
		var bd := 1e9
		var k := range_k()
		if cap.mode == "world":
			var cs := Vector3(cap.velocity.x, 0, cap.velocity.z).length()
			var cv0: Dictionary = h.cover.evaluate(cap.global_position, cap.stance, cs, hp3)
			var reach := RANGE * k * (0.4 + 0.6 * clampf(float(cv0["seen"]), 0.0, 1.0))
			if in_view(hp3, fwd, cap.global_position, reach) and fwd.dot(Vector2(cap.global_position.x - hp3.x, cap.global_position.z - hp3.z).normalized()) > 0.5 \
					and not CoverProps.blocked(hp3 + Vector3(0, 1.3, 0), cap.global_position, cap.stance, _fol()):
				best = cap
				bd = Vector2(cap.global_position.x - hp3.x, cap.global_position.z - hp3.z).length()
		for p in mates:
			var wp2: Vector3 = p.world_pos()
			var pd := Vector2(wp2.x - hp3.x, wp2.z - hp3.z).length()
			if pd < bd and in_view(hp3, fwd, wp2, RANGE * k) and not CoverProps.blocked(hp3 + Vector3(0, 1.3, 0), wp2, _stance_of(p), _fol()):
				best = p
				bd = pd
		if best == null:
			continue
		h.fire_cd = COSTS
		var chance := HIT_SQUAD
		var tpos: Vector3
		if best == cap:
			var spd := Vector2(cap.velocity.x, cap.velocity.z).length()
			var cv: Dictionary = h.cover.evaluate(cap.global_position, cap.stance, spd, hp3)
			chance = HIT_CAPTAIN * clampf(float(cv["seen"]), 0.15, 1.0)
			tpos = cap.global_position + Vector3(0, 1.0, 0)
		else:
			tpos = (best as Person).world_pos() + Vector3(0, 1.0, 0)
		var hit := randf() < chance
		shots.append({"a": hp3 + Vector3(0, 1.3, 0), "b": tpos, "t": 0.16, "hit": hit, "hostile": true})
		if hit:
			_hit_fx(tpos, hp3)
		if best == cap:
			if hit:
				main.vitals.wound = minf(0.95, main.vitals.wound + 0.12)
				main.ui.toast("You're hit.")
		else:
			var p2: Person = best
			p2.shot_t = _clock
			if hit:
				p2.hp -= 0.25
				if p2.hp <= 0.0:
					_down(p2)
				elif not _said.has(p2.id) or _clock - float(_said[p2.id]) > 8.0:
					_said[p2.id] = _clock
					main.people.say(p2, "I'm hit!")


func _squad_turn(hs: Array, mates: Array, delta: float) -> void:
	for p in mates:
		var roe: String = p.roe
		var gun: float = p.get_meta("fire_cd", 0.0) - delta
		p.set_meta("fire_cd", gun)
		if roe == "hold" or gun > 0.0:
			continue
		if roe == "return" and _clock - p.shot_t > 8.0:
			continue
		var wp: Vector3 = p.world_pos()
		var tgt: Watcher = null
		var bd := RANGE * range_k()
		var fwd := Vector2(-sin(p.yaw), -cos(p.yaw))
		var turn_to: Watcher = null
		for h in hs:
			var hp3: Vector3 = h.global_position
			var d := Vector2(hp3.x - wp.x, hp3.z - wp.z).length()
			if d >= bd:
				continue
			if CoverProps.blocked(wp + Vector3(0, 1.0, 0), hp3, _stance_of(h), _fol()):
				continue
			if in_view(wp, fwd, hp3, bd):
				bd = d
				tgt = h
			else:
				turn_to = h
		if tgt == null:
			if turn_to != null:
				p.yaw = lerp_angle(p.yaw, atan2(-(turn_to.global_position.x - wp.x), -(turn_to.global_position.z - wp.z)), minf(1.0, 3.0 * delta))
			continue
		p.set_meta("fire_cd", COSTS * 0.9)
		var moving: bool = p.speed > 0.3
		var hit := randf() < (HIT_HOSTILE * (0.6 if moving else 1.0))
		shots.append({"a": wp + Vector3(0, 1.3, 0), "b": tgt.global_position + Vector3(0, 1.0, 0), "t": 0.16, "hit": hit, "hostile": false})
		if tgt.state != "alert":
			tgt.notice = 1.3
		tgt._last = wp
		if hit:
			tgt.hp -= 1
			_hit_fx(tgt.global_position, wp)
			if tgt.hp <= 0:
				_hostile_down(tgt, p)


## blood: a splatter when someone is hit, a pool when they go down, drops while a hurt one walks around
var _bleed_t := 0.0
func _hit_fx(pos: Vector3, from: Vector3) -> void:
	var fx: Fx = main.get("fx")
	if fx == null:
		return
	var d := pos - from
	d.y = 0.0
	fx.blood_splat(Vector3(pos.x, 0, pos.z), d.normalized() if d.length() > 0.01 else Vector3.FORWARD)


func _pool_fx(pos: Vector3) -> void:
	var fx: Fx = main.get("fx")
	if fx:
		fx.blood_pool(Vector3(pos.x, 0, pos.z))


func _bleed_trail(delta: float) -> void:
	_bleed_t -= delta
	if _bleed_t > 0.0:
		return
	_bleed_t = 0.7
	var fx: Fx = main.get("fx")
	if fx == null:
		return
	for h in hostiles:
		if is_instance_valid(h) and h.hp > 0 and h.hp < 3 and h.state == "alert":
			fx.blood(h.global_position, -h.rotation.y, 0.6)
	for p in main.people.squad:
		if p.hp > 0.0 and p.hp < 1.0 and p.mode == "world":
			fx.blood(p.world_pos(), p.yaw, maxf(p.speed, 0.3))


func _hostile_down(h: Watcher, by: Person) -> void:
	h.state = "down"
	_pool_fx(h.global_position)
	h.rotation.x = -1.45
	h.position.y += 0.15
	if by != null:
		main.people.say(by, "Target down.")
	else:
		main.ui.toast("Target down.")


func _down(p: Person) -> void:
	p.hp = 0.0
	p.order = "hold"
	p.path.clear()
	p.act = "down"
	_pool_fx(p.world_pos())
	p.set_meta("sel", false)
	if p.body:
		p.body.rotation.x = -1.45
		p.body.position.y += 0.15
	main.people.say(p, "I'm down...")
	main.hud.refresh_squad()
