extends RefCounted
class_name Cover
## How well someone is hidden, from the things actually in the world (no zones painted on the map):
##  - stance: standing 1.8 m, kneeling 1.1 m, crawling 0.45 m; lower is harder to see
##  - a bush you are IN hides the share of you it is tall enough to cover, times how dense its leaves are
##  - a bush or rock BETWEEN you and the watcher does the same, a little weaker
##  - weather shortens sight (rain, fog, dust); wind and rain mask sound
##  - moving through a bush makes it rustle, which gives you away, unless the wind is already shaking everything
## Returns numbers the game uses (watchers) and words the test panel shows.

const STANCE_H := [1.8, 1.1, 0.45]
const STANCE_SEEN := [1.0, 0.62, 0.36]
const STANCE_NOISE := [1.0, 0.45, 0.2]
const STANCE_NAME := ["STAND", "KNEEL", "CRAWL"]

var foliage: Foliage
var weather: Weather
var water_fn := Callable()      # (feet position) -> metres of him under water (pond round 1); empty = no water


## how sheltered a spot is from all sides at once (0 open .. 1 deep in a tall bush), for a body sh metres tall.
## Sneak routes (tap to move round 3) prefer cells with more of it: inside a bush counts fully, hugging a bush
## or a rock counts part, as either hides you from the side it is on.
func shelter(pos: Vector3, sh := 1.1) -> float:
	var best := 0.0
	for bi in foliage.bushes_near(pos, 1.2):
		var b: Dictionary = foliage.bushes[bi]
		var d := Vector2(b["pos"].x - pos.x, b["pos"].z - pos.z).length()
		var cov: float = clampf(b["h"] / sh, 0.0, 1.0) * b["dens"]
		var c: float = cov * (1.0 - 0.3 * d / b["r"]) if d < b["r"] else cov * 0.55 * (1.0 - (d - b["r"]) / 1.2)
		best = maxf(best, c)
	for r in foliage.blockers:
		var d2: float = Vector2(r["pos"].x - pos.x, r["pos"].z - pos.z).length() - r["r"]
		if d2 < 1.6:
			best = maxf(best, clampf(r["h"] / sh, 0.0, 1.0) * 0.7 * (1.0 - maxf(d2, 0.0) / 1.6))
	return best


func evaluate(pos: Vector3, stance: int, speed: float, observer = null) -> Dictionary:
	var sh: float = STANCE_H[stance]
	var c_in := 0.0
	var c_behind := 0.0
	var in_name := ""
	var behind_name := ""
	var to_obs := Vector2.ZERO
	if observer != null:
		to_obs = Vector2(observer.x - pos.x, observer.z - pos.z).normalized()
	for bi in foliage.bushes_near(pos, 3.5):
		var b: Dictionary = foliage.bushes[bi]
		var rel := Vector2(b["pos"].x - pos.x, b["pos"].z - pos.z)
		var d := rel.length()
		var cov: float = clampf(b["h"] / sh, 0.0, 1.0) * b["dens"]
		if d < b["r"]:
			var c: float = cov * (1.0 - 0.3 * d / b["r"])
			if c > c_in:
				c_in = c
				in_name = b["name"]
		elif observer != null:
			var along := rel.dot(to_obs)
			var side := absf(rel.x * to_obs.y - rel.y * to_obs.x)
			if along > 0.0 and along < 3.2 and side < b["r"]:
				var c2: float = cov * 0.85 * (1.0 - 0.4 * side / b["r"])
				if c2 > c_behind:
					c_behind = c2
					behind_name = b["name"]
	if observer != null:
		for r in foliage.blockers + CoverProps.all_near(pos, 8.0):
			var rel := Vector2(r["pos"].x - pos.x, r["pos"].z - pos.z)
			var along := rel.dot(to_obs)
			if along <= 0.0 or along > r["r"] + 4.0:
				continue
			var side := absf(rel.x * to_obs.y - rel.y * to_obs.x)
			if side < r["r"]:
				var c3: float = clampf(r["h"] / sh, 0.0, 1.0) * 0.97
				if c3 > c_behind:
					c_behind = c3
					behind_name = "rock"
	var hide := 1.0 - (1.0 - c_in) * (1.0 - c_behind)
	var sight := weather.sight_factor(pos) if weather else 1.0
	var wind := weather.wind01() if weather else 0.0
	var rustle := foliage.rustle_level(pos) * (1.0 - clampf(wind * 1.3, 0.0, 0.9))
	var seen: float = STANCE_SEEN[stance] * (1.0 - hide) * sight
	# in water only what is above the surface shows (a swimmer is a head and shoulders), but wading splashes
	var sub: float = water_fn.call(pos) if water_fn.is_valid() else 0.0
	seen *= clampf((sh - sub) / sh, 0.25, 1.0)
	seen = clampf(seen + 0.35 * rustle * hide, 0.03, 1.0)
	var mask := weather.sound_mask() if weather else 1.0
	var noise: float = clampf(speed / 4.2, 0.0, 1.0) * STANCE_NOISE[stance] * (1.5 if c_in > 0.0 and speed > 0.2 else 1.0) * mask
	if sub > 0.05 and sub < 1.2:
		noise = maxf(noise, clampf(speed / 1.2, 0.0, 1.0) * 0.6 * mask)      # wading is loud even when slow
	return {"seen": seen, "hide": hide, "in": c_in, "behind": c_behind, "in_name": in_name, "behind_name": behind_name,
		"rustle": rustle, "noise": clampf(noise, 0.0, 1.0), "sight": sight}


static func describe(c: Dictionary, stance: int) -> String:
	var parts := [STANCE_NAME[stance].capitalize()]
	if c["in"] > 0.0:
		parts.append("in %s (covers %d%%)" % [c["in_name"], roundi(c["in"] * 100.0)])
	if c["behind"] > 0.0:
		parts.append("behind %s (%d%%)" % [c["behind_name"], roundi(c["behind"] * 100.0)])
	if c["in"] <= 0.0 and c["behind"] <= 0.0:
		parts.append("in the open")
	if c["rustle"] > 0.15:
		parts.append("the bush is rustling")
	if c["sight"] < 0.9:
		parts.append("weather cuts sight to %d%%" % roundi(c["sight"] * 100.0))
	return ", ".join(parts)
