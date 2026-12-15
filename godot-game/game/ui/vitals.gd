class_name Vitals
extends Node
## The captain's body numbers for the mobiGlas Body app and the character icon (greybox, round 1).
## Sam's rates: in Halden's dry heat water lasts about half an hour of play from full, faster when running;
## food about two hours; rest drains while walking and comes back sitting down. Nothing kills him yet:
## the numbers only show and raise the character icon. The canteen (3 drinks) refills aboard the Brask.
## Clothes and injuries are read live from the captain sprite's coat (wet / mud / dust per body lane, wounds per part).

var main: Node3D
var water := 0.82
var food := 0.74
var rest := 0.9
var canteen := 3
var resting := false             # REST from his own ring: kneels and gets his breath back (a minute or so); moving ends it
const CANTEEN_MAX := 3
var air_temp := 31.0
var o2 := 1.0
var health := 1.0
var wound := 0.0                 # damage taken in a fight (0..1): takes health down, heals about 1 per 100 s
var effects: Array = []          # [[name, warn]]
var lanes := {}                  # "trunk"/"legs"/"arms" -> Vector3(wet, mud, dust) averages 0..1
var wounds: Array = []           # [[part name, kind]] for the body outline
var _lane_t := 0.0
var _seen_alert := ""            # the alert key the player last opened Body for (the icon stops glowing)


func _process(delta: float) -> void:
	wound = maxf(0.0, wound - delta * 0.01)
	var cap = main.captain
	var spd: float = cap.moving_speed if cap.get("moving_speed") != null else 0.0
	air_temp = _temp()
	var heat := clampf((air_temp - 22.0) / 12.0, 0.0, 1.2)
	var work := clampf(spd / 3.6, 0.0, 1.0)
	if cap.mode == "seat":
		work = 0.0
	water = clampf(water - delta * (1.0 + heat * 0.8 + work * 0.9) / 2400.0, 0.0, 1.0)
	food = clampf(food - delta * (1.0 + work * 0.5) / 7200.0, 0.0, 1.0)
	if resting and (spd > 0.05 or cap.mode != "world" and cap.mode != "ship" or cap.stance != 1 or rest >= 1.0):
		resting = false
		if rest >= 1.0:
			main.ui.toast("Rested.")
	if resting:
		rest = clampf(rest + delta / 200.0, 0.0, 1.0)
	elif cap.mode == "seat" or spd < 0.05:
		rest = clampf(rest + delta / (900.0 if cap.mode == "seat" else 2400.0), 0.0, 1.0)
	else:
		rest = clampf(rest - delta * (0.6 + work) / 3600.0, 0.0, 1.0)
	# aboard the Brask: the galley tap tops the canteen up
	if cap.mode == "ship" and canteen < CANTEEN_MAX and cap.lp.distance_to(Interior.spot("galley_b")) < 3.0:
		canteen = CANTEEN_MAX
		main.ui.toast("Canteen filled at the galley tap.")
	o2 = 0.0 if main.env_key == "space" and cap.mode == "world" else 1.0
	_lane_t -= delta
	if _lane_t <= 0.0:
		_lane_t = 0.5
		_read_body()
	_effects()


func start_rest() -> String:
	if rest >= 0.97:
		return "Not tired."
	main.captain.stance = 1
	resting = true
	return "Resting. Move to stop."


func drink() -> String:
	if canteen <= 0:
		return "Canteen's empty. The galley tap aboard the Brask fills it."
	canteen -= 1
	water = minf(1.0, water + 0.34)
	return "Drank from the canteen (%d left)." % canteen


func _temp() -> float:
	if main.captain.mode != "world":
		return 20.0              # aboard: the cabin is kept at 20
	return _temp_outside()


func _temp_outside() -> float:
	var wx = main.get("weather")
	var t := 31.0
	if main.night > 0.5:
		t = 12.0
	elif main.sun_preset == 0:
		t = 19.0
	elif main.sun_preset == 3:
		t = 22.0
	if wx:
		t -= 9.0 * float(wx.cur["rain"]) + 14.0 * float(wx.cur["fog"]) + 3.0 * float(wx.cur["storm"])
		t -= clampf((wx.wind_now - 8.0) * 0.25, 0.0, 4.0)
		t += float(wx.cur.get("tempd", 0.0)) * 0.8
	return t


func _read_body() -> void:
	var cs = main.captain.get("sprite")
	wounds.clear()
	if cs == null:
		return
	var coat: CaptainCoat = cs.coat
	var n := CaptainCoat.W * CaptainCoat.ROWS
	for lane_set in [["trunk", [0]], ["legs", [1, 2]], ["arms", [3, 4]]]:
		var acc := Vector3.ZERO
		var cnt := 0
		for lane in lane_set[1]:
			var o: int = int(lane) * n
			# every 4th sample is plenty for an average
			var i := 0
			while i < n:
				acc += Vector3(coat.wet[o + i], coat.mud[o + i], coat.dust[o + i])
				cnt += 1
				i += 4
		lanes[lane_set[0]] = acc / maxf(1.0, float(cnt))
	for p in CaptainCoat.PARTS.size():
		if p == 0:
			continue
		var v: Vector4 = coat.inj[p]
		if coat.bleeding[p] > 0.0:
			wounds.append([CaptainCoat.PARTS[p], "BLEEDING"])
		elif v.y > 0.5:
			wounds.append([CaptainCoat.PARTS[p], "SPLINT"])
		elif v.x > 0.5:
			wounds.append([CaptainCoat.PARTS[p], "BANDAGE"])
		elif v.z > 0.3 or v.w > 0.3:
			wounds.append([CaptainCoat.PARTS[p], "CUT"])
	match cs.health:
		&"leg":
			wounds.append(["shin.L", "SPRAIN"])
		&"arm":
			wounds.append(["farm.R", "HURT ARM"])
		&"bleed":
			if wounds.is_empty():
				wounds.append(["torso", "BLEEDING"])
		&"headache", &"dizzy":
			wounds.append(["head", String(cs.health).to_upper()])


func _effects() -> void:
	effects.clear()
	var cs = main.captain.get("sprite")
	var hs: StringName = cs.health if cs else &""
	health = 1.0
	if hs != &"":
		health -= 0.25
	if hs == &"bleed" or _has_wound("BLEEDING"):
		health -= 0.2
		effects.append(["Bleeding", true])
	if hs == &"leg":
		effects.append(["Sprained ankle", true])
	if hs == &"arm":
		effects.append(["Hurt arm", true])
	if hs in [&"dizzy", &"headache", &"sick"]:
		effects.append([String(hs).capitalize(), true])
	if water < 0.35:
		effects.append(["Thirsty", true])
	if food < 0.3:
		effects.append(["Hungry", true])
	if rest < 0.3 or hs == &"tired":
		effects.append(["Tired", true])
	if air_temp >= 30.0 and main.captain.mode == "world":
		effects.append(["Hot", false])
	if air_temp <= 10.0:
		effects.append(["Cold", air_temp < 4.0])
	var t: Vector3 = lanes.get("trunk", Vector3.ZERO)
	var l: Vector3 = lanes.get("legs", Vector3.ZERO)
	var ar: Vector3 = lanes.get("arms", Vector3.ZERO)
	var wet := maxf(t.x, maxf(l.x, ar.x))
	if wet > 0.2:
		effects.append(["Soaked" if wet > 0.6 else "Wet", false])
	if maxf(t.y, l.y) > 0.15:
		effects.append(["Muddy", false])
	if maxf(t.z, maxf(l.z, ar.z)) > 0.15:
		effects.append(["Dusty", false])
	health = clampf(health - wound, 0.0, 1.0)
	var sy = main.get("systems")
	if sy and sy.lifeline:
		health = minf(health, sy.lifeline.hp)
	if wound > 0.05:
		effects.append(["Shot", true])


func _has_wound(kind: String) -> bool:
	for w in wounds:
		if w[1] == kind:
			return true
	return false


## the warn effects joined: "" when nothing needs him
func alert_key() -> String:
	var out := []
	for e in effects:
		if e[1]:
			out.append(e[0])
	return ",".join(out)


## the character icon glows while there is an alert he has not looked at yet
func icon_glow() -> bool:
	var k := alert_key()
	return k != "" and k != _seen_alert


func mark_seen() -> void:
	_seen_alert = alert_key()


func needs_you() -> Array:
	var out := []
	for e in effects:
		if e[1]:
			out.append(e[0])
	return out
