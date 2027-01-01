class_name BugReports
extends Node
## Bugs report themselves (1-1, Grigor: "find ways for the app itself to report bugs on its own, or for you to catch them
## when they happen"). One short report for each thing that goes wrong; the same one goes once a session, with how often it
## has happened by then. Nobody is named: a random number tells one phone from another. Reports only wait to be read: they
## start nothing and cost nobody anything (Grigor: "Nothing costs me because of them").
##   the iPhone app   a Google form of Grigor's (res://pixel/report_to.txt: the form's id, then the field's), written in by
##                    the app's build; no file = they are kept on the phone and go once a build has it
##   Game in Claude   the page's own store (window.hcFb.report, tools/web_feedback.html)
## Anything in the game may tell of a thing that went wrong without stopping it: BugReports.tell("stuck", "...").

const FILE := "user://bug_reports.json"
const TO := "res://pixel/report_to.txt"
const MOST := 20                   # a session
const KEPT := 40                   # waiting on the phone
const WAIT := 15.0                 # s between two sendings, so that a repeated bug comes with its count

static var me: BugReports
var facts: Callable                # where, what he is doing, speed and memory (FeedbackHook)
var who := ""
var waiting: Array = []
var made := 0
var _seen := {}                    # kind + text -> the report
var _t := 0.0
var _net: HTTPRequest
var _form := PackedStringArray()
var _out := {}
var _page: JavaScriptObject


static func tell(kind: String, text: String, more := {}) -> void:
	if me != null:
		me.add(kind, text, more)


func setup(f: Callable) -> void:
	facts = f
	me = self
	if AppBuild.on():
		var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
		if d is Dictionary:
			who = str(d.get("who", ""))
			waiting = d.get("waiting", []) if d.get("waiting") is Array else []
		if FileAccess.file_exists(TO):
			_form = FileAccess.get_file_as_string(TO).strip_edges().split(" ", false)
		if _form.size() == 2:
			_net = HTTPRequest.new()
			_net.timeout = 20.0
			add_child(_net)
			_net.request_completed.connect(_sent)
	elif OS.has_feature("web"):
		_page = JavaScriptBridge.get_interface("window")
	if who == "":
		who = "%08x" % (randi() & 0x7fffffff)
		_keep()


func _exit_tree() -> void:
	if me == self:
		me = null


func add(kind: String, text: String, more := {}) -> void:
	text = text.left(900)
	if kind == "error" and (text.contains("No loader found") or text.contains("Cannot open file") or text.contains("Failed loading") or text.contains("does not exist")):
		kind = "missing file"
	var k := kind + text.left(200)
	if _seen.has(k):
		_seen[k]["times"] += 1
		return
	if made >= MOST:
		return
	made += 1
	var r := {"kind": kind, "text": text, "times": 1, "sig": sig(kind, text), "v": 1, "phone": who, "when": Time.get_datetime_string_from_system(true)}
	if facts.is_valid():
		r.merge(facts.call())
	r.merge(more, true)
	_seen[k] = r
	waiting.append(r)
	while waiting.size() > KEPT:
		waiting.pop_front()
	_t = 0.0
	_keep()


## the same bug from two phones has the same mark: numbers that differ from run to run are left out of it
static func sig(kind: String, text: String) -> String:
	var rx := RegEx.create_from_string("(?<!:)\\b\\d[\\d.]*\\b")
	return (kind + "|" + rx.sub(text.left(200), "#", true)).md5_text().left(10)


func _process(delta: float) -> void:
	_t += delta
	if _t < WAIT or waiting.is_empty():
		return
	_t = 0.0
	if _page != null:
		JavaScriptBridge.eval("window.hcFb && window.hcFb.report && window.hcFb.report(%s)" % JSON.stringify(JSON.stringify(waiting.pop_front())), true)
	elif _net != null and _out.is_empty():
		_out = waiting[0]
		var body := "%s=%s" % [_form[1], JSON.stringify(_out).uri_encode()]
		if _net.request("https://docs.google.com/forms/d/e/%s/formResponse" % _form[0], ["Content-Type: application/x-www-form-urlencoded"], HTTPClient.METHOD_POST, body) != OK:
			_out = {}


## gone = taken off the phone; no network or refused = it stays and is tried again at the next start
func _sent(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		waiting.erase(_out)
		_keep()
	else:
		_t = -300.0
	_out = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and me == self:
		_keep()


func _keep() -> void:
	if not AppBuild.on():
		return
	var f := FileAccess.open(FILE, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"who": who, "waiting": waiting}))
