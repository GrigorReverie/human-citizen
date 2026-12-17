class_name Marks
extends RefCounted
## One shared mark store (cave gear plan): chalk marks, small beacons, big beacons and scanner marks, each with a
## source, a place and a time. Chalk and scanner marks fade after about one in-game day unless he has visited them
## again; beacons stay. The map and the scanner read this (batch 7). Times are in in-game hours.

const FADE_HOURS := 24.0
const KINDS := {"chalk": [true, "Chalk mark"], "beacon_s": [false, "Small beacon"], "beacon_b": [false, "Big beacon"], "ping": [true, "Scan mark"]}

var _uid := 0
var marks: Array = []                   # {kind, pos: Vector2, t, seen_t, src, note, mode}


func add(kind: String, pos: Vector2, now: float, src := "captain", note := "", mode := "world") -> Dictionary:
	_uid += 1
	var m := {"uid": _uid, "kind": kind, "pos": pos, "t": now, "seen_t": now, "src": src, "note": note, "mode": mode}
	marks.append(m)
	return m


func alive(m: Dictionary, now: float) -> bool:
	if not KINDS[m["kind"]][0]:
		return true
	return now - float(m["seen_t"]) < FADE_HOURS


func visit(pos: Vector2, r: float, now: float) -> int:
	var n := 0
	for m in marks:
		if (m["pos"] as Vector2).distance_to(pos) < r:
			m["seen_t"] = now
			n += 1
	return n


func live(now: float, mode := "world") -> Array:
	var out := []
	for m in marks:
		if m["mode"] == mode and alive(m, now):
			out.append(m)
	return out


func prune(now: float) -> int:
	var before := marks.size()
	marks = marks.filter(func(m): return alive(m, now))
	return before - marks.size()


func near(pos: Vector2, r: float, now: float) -> Array:
	return live(now).filter(func(m): return (m["pos"] as Vector2).distance_to(pos) < r)


func remove(m: Dictionary) -> void:
	marks.erase(m)
