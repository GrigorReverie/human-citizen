class_name Voyage
extends Node
## Space flight and travel, ported as logic from the old game (the climb through the clouds, space flight, the Pell moon,
## the station and docking, landing from orbit). One state machine: ground -> ascent -> orbit -> transit -> orbit
## (or station approach -> docked) -> descent -> ground. Time passes on the clock during a transit (6 s real per game
## hour), the crew keep eating, fuel is spent, the engines and hull wear. Worn engines make a worse docking approach.
## Scene-side looks are other threads' work: this node publishes alt_km, band, sky_k and world, and nothing else.
## Settings canon: long voyages, a cruise drive for the legs, no magic.

## world id -> {name, gravity (m/s2), air, hours from Tessaly orbit at cruise, pad (Vector2 or null)}
const WORLDS := {
	"tessaly": {"name": "Tessaly", "gravity": 9.8, "air": true, "hours": 0.0, "temp": 24.0},
	"pell": {"name": "Pell", "gravity": 1.6, "air": false, "hours": 3.0, "temp": -60.0},
	"station": {"name": "Corrie Station", "gravity": 0.0, "air": true, "hours": 0.6, "temp": 20.0},
}
const FUEL_PER_HOUR := 0.05          # of a tank
const ASCENT_MIN_ALT := 80.0         # m, he must be in the air above this
const ASCENT_T := 60.0
const DESCENT_T := 45.0
const LOW_ALT := 400.0              # m: the descent hands the stick back here (Tessaly only for now, Grigor 12-15)
const TRANSIT_PER_HOUR := 6.0        # real seconds per game hour
const ORBIT_KM := 100.0
const BANDS := [["ground", 0.0], ["low air", 0.5], ["cloud deck", 2.0], ["high air", 9.0], ["thin air", 40.0], ["space", 70.0]]

var main: Node3D
var phase := "ground"                # ground | air | ascent | orbit | transit | approach | docked | descent
var at := "tessaly"                  # the world he is at or orbiting
var dest := ""
var alt_km := 0.0
var t := 0.0
var transit_hours := 0.0
var _hours_done := 0.0
var last_said := ""
var visits := {"tessaly": 1}
var ship: Node = null                # the flying ship (T-20 or Brask): the voyage drives her height
var _from_m := 0.0


func setup(m: Node3D) -> void:
	main = m


static func band_of(km: float) -> String:
	var b := "ground"
	for e in BANDS:
		if km >= float(e[1]):
			b = e[0]
	return b


func band() -> String:
	return band_of(alt_km)


## 0 = day sky, 1 = black space (the day cycle darkens the sky with it)
func sky_k() -> float:
	return smoothstep(9.0, 70.0, alt_km)


## how thick the clouds are around him: fully inside the cloud deck (2-9 km)
func cloud_k() -> float:
	return smoothstep(1.2, 2.4, alt_km) * (1.0 - smoothstep(7.0, 9.5, alt_km))


func world_info(id := "") -> Dictionary:
	return WORLDS[id if id != "" else at]


func fuel() -> float:
	return main.systems.life.state.fuel


func _eff_engines() -> float:
	return main.systems.wear.eff("engines") if main.systems.wear else 1.0


# ------------------------------------------------------------------ what the HUD may offer
## [[label, id, main], ...] while the T-20 is in flight
func flight_actions(s: Node) -> Array:
	var out := []
	if phase in ["ground", "air"]:
		ship = s
	match phase:
		"ground", "air":
			if s.phase == "air" and s.alt >= ASCENT_MIN_ALT:
				out.append(["TO ORBIT", "voy_up", false])
		"orbit":
			# Pell is parked (Grigor 12-15 17:04Z: "let's not do the moon part"); the logic stays for later
			if at != "tessaly":
				out.append(["TO TESSALY", "voy_tessaly", false])
			if at != "station" and at == "tessaly":
				out.append(["TO STATION", "voy_station", false])
			out.append(["DESCEND", "voy_down", true])
		"approach":
			out.append(["DOCK", "voy_dock", true])
		"docked":
			out.append(["UNDOCK", "voy_undock", true])
	return out


func press(id: String) -> String:
	match id:
		"voy_up":
			return ascend()
		"voy_pell":
			return depart("pell")
		"voy_tessaly":
			return depart("tessaly")
		"voy_station":
			return depart("station")
		"voy_down":
			return descend()
		"voy_dock":
			return dock()
		"voy_undock":
			return undock()
	return ""


# ------------------------------------------------------------------ the legs
func ascend() -> String:
	var s: Node = ship if ship != null else main.t20
	ship = s
	if phase not in ["ground", "air"] or s.phase != "air" or s.alt < ASCENT_MIN_ALT:
		return "Climb above %d m first." % int(ASCENT_MIN_ALT)
	if _eff_engines() < 0.3:
		return "The engines are too worn for the climb."
	if fuel() < 0.15:
		return "Not enough fuel to reach orbit."
	main.systems.life.state.fuel -= 0.1
	phase = "ascent"
	t = 0.0
	_from_m = s.alt
	return "Climbing through the clouds. Hold on."


func depart(to: String) -> String:
	if phase != "orbit":
		return "Reach orbit first."
	if to == at:
		return "You are already there."
	var hours: float = absf(float(WORLDS[to]["hours"]) - float(WORLDS[at]["hours"]))
	if at == "station" and to != "tessaly":
		hours += float(WORLDS["station"]["hours"])
	if hours <= 0.0:
		hours = 0.4
	var cost := hours * FUEL_PER_HOUR / maxf(0.4, _eff_engines())
	if fuel() < cost:
		return "Not enough fuel: %d%% needed, %d%% left." % [int(cost * 100.0), int(fuel() * 100.0)]
	main.systems.life.state.fuel -= cost
	dest = to
	transit_hours = hours
	_hours_done = 0.0
	t = 0.0
	phase = "transit"
	return "Cruise to %s: about %.1f hours." % [WORLDS[to]["name"], hours]


func descend() -> String:
	if phase != "orbit":
		return "You are not in orbit."
	if at == "station":
		return "The station has no ground. Dock instead."
	if not WORLDS[at]["air"] and _eff_engines() < 0.4:
		return "The engines are too worn to land on Pell."
	phase = "descent"
	t = 0.0
	_from_m = alt_km * 1000.0
	return "Descending to %s." % WORLDS[at]["name"]


## the station: a docking approach (only the station has a port)
func dock() -> String:
	if phase != "approach":
		return "No port in reach."
	var col: DockingCollar = main.systems.collar
	var wobble := (1.0 - _eff_engines()) * 3.0 + 0.1          # worn engines drift
	var ok := col.try_dock(wobble * 0.5, wobble * 0.4, wobble * 6.0)
	if not ok:
		return col.why
	phase = "docked"
	return "Docked at Corrie Station. Equalising pressure."


func undock() -> String:
	if phase != "docked":
		return "Not docked."
	var col: DockingCollar = main.systems.collar
	if not col.release():
		return "The collar is not latched."
	phase = "orbit"
	at = "station"
	return "Collar released. Clear of the station."


# ------------------------------------------------------------------ the clock of it
func _process(dt: float) -> void:
	match phase:
		"ascent":
			t += dt
			alt_km = lerpf(_from_m, ORBIT_KM * 1000.0, smoothstep(0.0, 1.0, t / ASCENT_T)) / 1000.0
			if t >= ASCENT_T:
				alt_km = ORBIT_KM
				phase = "orbit"
				at = "tessaly"
				main.systems.wear.bump("engines", 0.01)
				_say("In orbit over Tessaly.")
		"transit":
			t += dt
			var want := minf(transit_hours, t / TRANSIT_PER_HOUR)
			var step := want - _hours_done
			if step > 0.0:
				_hours_done = want
				main.systems.clock.advance_hours(step)
				main.systems.wear.bump("coils", step * 0.003)
			if _hours_done >= transit_hours:
				at = dest
				visits[dest] = int(visits.get(dest, 0)) + 1
				phase = "approach" if dest == "station" else "orbit"
				_say("Arrived at %s." % WORLDS[dest]["name"])
		"descent":
			t += dt
			alt_km = lerpf(_from_m, LOW_ALT, smoothstep(0.0, 1.0, t / DESCENT_T)) / 1000.0
			if t >= DESCENT_T:
				alt_km = 0.0
				_land()
		"orbit", "approach", "docked":
			alt_km = ORBIT_KM
		_:
			alt_km = 0.0
	_hold_ship()
	if main.get("_env") != null and main._env and phase in ["ascent", "descent", "orbit", "transit", "approach", "docked"]:
		main._env.background_color = main._env.background_color.lerp(Color(0.02, 0.02, 0.05), sky_k())


## on a voyage leg the ship's height follows the leg, and she holds still over the ground (no drift, no re-anchor)
func _hold_ship() -> void:
	if phase in ["ground", "air"] or ship == null or not is_instance_valid(ship) or ship.get("core") == null:
		return
	var fc: FlightCore = ship.core
	fc.y = main.ground_height(fc.pos.x, fc.pos.y) + alt_km * 1000.0
	fc.vy = 0.0
	fc.vel = Vector2.ZERO


func _land() -> void:
	var w: Dictionary = WORLDS[at]
	if at == "tessaly" and ship != null and is_instance_valid(ship) and ship.get("core") != null and (ship.get("flying") == true or ship == main.get("flight")):
		# back in the low air: the stick is his again where the descent ended
		phase = "air"
		alt_km = 0.0
		ship.core.hold_y = ship.core.y
		main.systems.wear.bump("hull", 0.02)
		main.systems.wear.bump("engines", 0.015)
		visits[at] = int(visits.get(at, 0)) + 1
		_say("Back in the low air over Tessaly. She is yours.")
		return
	phase = "ground"
	var wear: ShipWear = main.systems.wear
	wear.bump("hull", 0.02 if w["air"] else 0.01)
	wear.bump("engines", 0.015)
	if main.fx and main.fx.has_method("set_world"):
		main.fx.set_world(&"pell" if at == "pell" else &"tessaly")
	main.set_env("ground" if w["air"] else "space")
	if main.get("t20") != null:
		var t20: T20Ship = main.t20
		if t20.flying:
			t20.core.y = main.ground_height(t20.pos.x, t20.pos.y) + 30.0
	visits[at] = int(visits.get(at, 0)) + 1
	_say("Landed on %s. %s" % [w["name"], "Gravity %.1f m/s2." % float(w["gravity"]) if float(w["gravity"]) < 9.0 else "Familiar ground."])


func _say(s: String) -> void:
	last_said = s
	if main.get("ui") != null:
		main.ui.toast(s)


func status_line() -> String:
	match phase:
		"ground":
			return "On the ground at %s." % WORLDS[at]["name"]
		"air":
			return "Flying low."
		"ascent":
			return "Climbing: %.0f km, %s." % [alt_km, band()]
		"orbit":
			return "In orbit over %s." % WORLDS[at]["name"]
		"transit":
			return "Cruising to %s: %d%% there." % [WORLDS[dest]["name"], int(100.0 * _hours_done / maxf(transit_hours, 0.01))]
		"approach":
			return "At Corrie Station. Ready to dock."
		"docked":
			return "Docked at Corrie Station."
		"descent":
			return "Descending: %.0f km, %s." % [alt_km, band()]
	return ""
