class_name ToolJobs
extends RefCounted
## Tool jobs (ported from the kit lab): a marker asks for a job (bolt, fuse, seal, pry, cut, lift, scan, mend); the
## tool is drawn from his pack, or if it is only aboard the ship the marker says "needs X, aboard". Hold-to-work:
## work() fills a ring and finishes the job. Repair (ship_wear.gd) and cave work use the same jobs.

## job -> [label, tool item id, seconds to do]
const JOBS := {
	"bolt": ["Tighten bolts", "wrench", 3.0],
	"fuse": ["Swap a fuse", "driver", 2.5],
	"seal": ["Seal a leak", "sealant", 4.0],
	"pry": ["Pry it open", "pry", 3.0],
	"cut": ["Cut it free", "cutter", 3.5],
	"scan": ["Scan it", "scanner", 2.0],
	"mend": ["Mend it", "multitool", 4.0],
	"lift": ["Lift it", "multitool", 3.0],
}
## the multitool does every job with its heads, a little slower
const MULTI_SLOWER := 1.4

var pack: Pack
var ship_stores: Array = []        # stores aboard the ship (tool box, locker, shelf)
var aboard := false                # he stands in the ship: her tools are at hand
var job := ""
var progress := 0.0
var total := 0.0


func _init(p: Pack, stores: Array = []) -> void:
	pack = p
	ship_stores = stores


## {ok, from: "pack"|"multitool"|"ship"|"none", says}
func need(j: String) -> Dictionary:
	if not JOBS.has(j):
		return {"ok": false, "from": "none", "says": "No such job."}
	var tool_id: String = JOBS[j][1]
	if pack.count(tool_id) > 0:
		return {"ok": true, "from": "pack", "says": JOBS[j][0]}
	if pack.count("multitool") > 0:
		return {"ok": true, "from": "multitool", "says": JOBS[j][0]}
	for s in ship_stores:
		if (s as Items.Store).count(tool_id) > 0 or (s as Items.Store).count("multitool") > 0:
			if aboard:
				return {"ok": true, "from": "pack", "says": JOBS[j][0]}
			return {"ok": false, "from": "ship", "says": "Needs %s: it is aboard the ship." % Items.name_of(tool_id)}
	return {"ok": false, "from": "none", "says": "Needs %s." % Items.name_of(tool_id)}


func begin(j: String) -> bool:
	var n := need(j)
	if not n["ok"]:
		return false
	job = j
	progress = 0.0
	total = float(JOBS[j][2]) * (MULTI_SLOWER if n["from"] == "multitool" else 1.0)
	return true


## hold-to-work: returns true on the frame the job finishes
func work(dt: float) -> bool:
	if job == "":
		return false
	progress += dt
	if progress >= total:
		job = ""
		progress = 0.0
		return true
	return false


func ring() -> float:
	return clampf(progress / total, 0.0, 1.0) if job != "" and total > 0.0 else 0.0


func cancel() -> void:
	job = ""
	progress = 0.0
