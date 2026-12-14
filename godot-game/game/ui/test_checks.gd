class_name TestChecks
extends RefCounted
## The shared test-feedback panel (MENU > TESTS), for every test link (UI thread, 2026-12-14).
## Each place gives its own list: main.test_checks() -> {"key": "halden-ui2", "title": "...", "items": [[text, go], ...]}
## where go is a name main.test_go(go) understands ("" = no Go there button). Each check is answered OK / PROBLEM /
## DIDN'T TRY (Pip: a plain tick can't tell a skipped check from a passed one), and has its own note box (Grigor
## 2026-12-14: "the comment box should be for each test"); one more box at the end for anything else, then SUBMIT.
## On the web every note box is a real page text box laid over the game, so the phone keyboard's mic dictation
## works in it; submits are saved to the test link's own database (feedback/<id>) for the thread to read:
## {id, key, title, at, answers: [{check, answer, note}], comment}.
## Answers and the comment are kept on the phone between visits until submitted.

const ANSWERS := [["ok", "OK"], ["problem", "PROBLEM"], ["skip", "DIDN'T TRY"]]
const SAVE := "user://test_checks_%s.json"

var main: Node3D
var ui: Node
var spec := {}
var answers := {}                 # item index (as String) -> "ok" | "problem" | "skip"
var notes := {}                   # item index (as String) -> the note typed under that check
var comment := ""                 # the last box: anything else
var sent_at := ""
var _web := false
var _boxes := {}                  # box id ("0".."n-1", "all") -> the Control the web text box follows
var _edits := {}                  # desktop / tests: box id -> Godot's own TextEdit
var _shown := {}                  # box id -> the rect it was last shown at (web)
var _status: Label
var _rows: Array = []             # [[chips]] per item
var _waiting := 0.0               # seconds since SUBMIT while the page saves
var _seen_web := {}               # box ids the page already holds text for (sent once, then the page keeps it)
var _was_on := false


func _init(m: Node3D, u: Node) -> void:
	main = m
	ui = u
	_web = OS.has_feature("web")
	spec = main.call("test_checks") if main.has_method("test_checks") else {"key": "test", "title": "Tests", "items": []}
	_load()
	if _web:
		_install_js()


func _load() -> void:
	var p := SAVE % spec.get("key", "test")
	if not FileAccess.file_exists(p):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if d is Dictionary:
		answers = d.get("answers", {})
		notes = d.get("notes", {})
		comment = d.get("comment", "")
		sent_at = d.get("sent", "")


func _save() -> void:
	var f := FileAccess.open(SAVE % spec.get("key", "test"), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"answers": answers, "notes": notes, "comment": comment, "sent": sent_at}))


## fill the MENU's TESTS tab
func build(body: VBoxContainer) -> void:
	_rows.clear()
	if _web and not _shown.is_empty():
		JavaScriptBridge.eval("if (window.hcNote) {" + ";".join(_shown.keys().map(func(k): return "window.hcNote.hide(%s)" % JSON.stringify(k))) + "}", true)
	_boxes.clear()
	_edits.clear()
	_shown.clear()
	body.add_child(ui._label(String(spec.get("title", "TESTS")).to_upper(), 12, ui.AMBER))
	var intro: Label = ui._label("Try each one, mark it and say what you saw in its note. Tap a note, then the mic on your keyboard to talk instead of typing. SUBMIT at the end.", 12, Color(ui.CREAM.r, ui.CREAM.g, ui.CREAM.b, 0.7))
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(intro)
	var items: Array = spec.get("items", [])
	for i in items.size():
		var it: Array = items[i]
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", ui._box(Color(0.1, 0.1, 0.11, 0.5), Color(ui.CREAM.r, ui.CREAM.g, ui.CREAM.b, 0.22), 1, 6))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		card.add_child(v)
		var t: Label = ui._label("%d  %s" % [i + 1, it[0]], 14)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(t)
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 6)
		row.add_theme_constant_override("v_separation", 6)
		v.add_child(row)
		var chips := []
		for a in ANSWERS:
			var key: String = a[0]
			var on: bool = answers.get(str(i), "") == key
			var b: Button = ui._button(a[1], false, on, Color("c8553d") if key == "problem" and on else Color(0, 0, 0, 0))
			b.custom_minimum_size = Vector2(0, 40)
			b.set_meta("key", key)
			var k := i
			b.pressed.connect(func(): _answer(k, key))
			row.add_child(b)
			chips.append(b)
		if String(it[1]) != "" and main.has_method("test_go"):
			var g: Button = ui._button("GO THERE", true)
			g.custom_minimum_size = Vector2(0, 40)
			var go: String = it[1]
			g.pressed.connect(func():
				main.test_go(go)
				ui.show_panel(false))
			row.add_child(g)
		_rows.append(chips)
		v.add_child(_note_box(str(i), 64, "What did you see? (optional)"))
		body.add_child(card)
	body.add_child(ui._label("ANYTHING ELSE", 12, ui.AMBER))
	body.add_child(_note_box("all", 110, "What felt wrong, what you liked, what to try next ..."))
	var sub: Button = ui._button("SUBMIT", true)
	sub.custom_minimum_size = Vector2(0, 44)
	sub.pressed.connect(submit)
	body.add_child(sub)
	_status = ui._label(_sent_text(), 12, Color(ui.CREAM.r, ui.CREAM.g, ui.CREAM.b, 0.7))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_status)


## a note box: on the web a page text box follows it (dictation); elsewhere Godot's own TextEdit
func _note_box(id: String, h: float, hint: String) -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(0, h)
	box.add_theme_stylebox_override("panel", ui._box(Color(0.06, 0.06, 0.07, 0.75), Color(ui.CREAM.r, ui.CREAM.g, ui.CREAM.b, 0.4), 1, 6))
	_boxes[id] = box
	if not _web:
		var e := TextEdit.new()
		e.text = _note(id)
		e.placeholder_text = hint
		e.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		e.add_theme_font_size_override("font_size", 15)
		e.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		e.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		e.text_changed.connect(func():
			_set_note(id, e.text)
			_save())
		box.add_child(e)
		_edits[id] = e
	else:
		box.set_meta("hint", hint)
	return box


func _note(id: String) -> String:
	return comment if id == "all" else String(notes.get(id, ""))


func _set_note(id: String, text: String) -> void:
	if id == "all":
		comment = text
	elif text.strip_edges() == "":
		notes.erase(id)
	else:
		notes[id] = text


## web: pull every page box's text back in
func _read_web() -> void:
	if not _web:
		return
	var all = JSON.parse_string(str(JavaScriptBridge.eval("window.hcNote ? JSON.stringify(window.hcNote.all()) : '{}'", true)))
	if all is Dictionary:
		for id in all:
			_set_note(String(id), String(all[id]))


func _sent_text() -> String:
	var n := answers.size()
	var total: int = spec.get("items", []).size()
	var s := "%d of %d answered." % [n, total]
	if sent_at != "":
		s += " Last sent %s." % sent_at
	return s


func _answer(i: int, key: String) -> void:
	if answers.get(str(i), "") == key:
		answers.erase(str(i))          # tap the lit one again to clear it
	else:
		answers[str(i)] = key
	_save()
	if i < _rows.size():
		for b in _rows[i]:
			var on: bool = answers.get(str(i), "") == b.get_meta("key")
			var nb: Button = ui._button(b.text, false, on, Color("c8553d") if b.get_meta("key") == "problem" and on else Color(0, 0, 0, 0))
			for st in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
				b.add_theme_stylebox_override(st, nb.get_theme_stylebox(st))
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
				b.add_theme_color_override(c, nb.get_theme_color(c))
			nb.free()
	if _status:
		_status.text = _sent_text()


## the record that is sent: answers by check text, so a list that changes later still reads right
func record() -> Dictionary:
	var items: Array = spec.get("items", [])
	var rows := []
	for i in items.size():
		rows.append({"check": items[i][0], "answer": answers.get(str(i), ""), "note": String(notes.get(str(i), ""))})
	var now := Time.get_datetime_dict_from_system(true)
	var id := "%04d%02d%02d-%02d%02d%02d-%d" % [now.year, now.month, now.day, now.hour, now.minute, now.second, randi() % 1000]
	return {"id": id, "key": spec.get("key", "test"), "title": spec.get("title", ""), "at": Time.get_datetime_string_from_system(true) + "Z",
			"answers": rows, "comment": comment}


func submit() -> void:
	_read_web()
	_save()
	var rec := record()
	if _web:
		JavaScriptBridge.eval("window.hcSubmit(%s)" % JSON.stringify(JSON.stringify(rec)), true)
		_waiting = 0.001
		if _status:
			_status.text = "Sending ..."
	else:
		# desktop / tests: written next to the save, so a test can read it
		var f := FileAccess.open("user://test_checks_sent.json", FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(rec))
		_sent(rec)


func _sent(rec: Dictionary) -> void:
	var now := Time.get_time_dict_from_system()
	sent_at = "%02d:%02d" % [now.hour, now.minute]
	_save()
	if _status:
		_status.text = "Sent. The team reads it from the test link. " + _sent_text()
	ui.toast("Thanks: your test notes are in.")
	var _r := rec


## per frame while the TESTS tab is up (web): keep the page text box over its slot, clipped to the list's view
func sync(clip: Rect2, on: bool) -> void:
	if _waiting > 0.0:
		_waiting += 1.0 / maxf(Engine.get_frames_per_second(), 1.0)
		var st := str(JavaScriptBridge.eval("window.hcSubmitState || ''", true)) if _web else "saved"
		if st == "saved":
			_waiting = 0.0
			_sent({})
		elif st.begins_with("offline") or st.begins_with("error") or _waiting > 20.0:
			_waiting = 0.0
			if _status:
				_status.text = "Couldn't send from here (%s). Your notes stay on this phone; open the link inside Claude and SUBMIT again." % (st if st != "" else "no answer")
	if not _web:
		return
	var vs: Vector2 = main.get_viewport().get_visible_rect().size
	var cmds := []
	var pad := 5.0
	for id in _boxes:
		var b: Control = _boxes[id]
		var r := Rect2()
		var vis: bool = on and is_instance_valid(b) and b.is_visible_in_tree()
		if vis:
			r = b.get_global_rect().intersection(clip)
			vis = r.size.y > 22.0
		if not vis:
			if _shown.has(id):
				_shown.erase(id)
				cmds.append("window.hcNote.hide(%s)" % JSON.stringify(id))
			continue
		if _shown.has(id) and r.is_equal_approx(_shown[id]):
			continue
		_shown[id] = r
		cmds.append("window.hcNote.show(%s,%s,%f,%f,%f,%f)" % [JSON.stringify(id), JSON.stringify(_note(id) if not _seen_web.has(id) else null), (r.position.x + pad) / vs.x, (r.position.y + pad) / vs.y, (r.size.x - pad * 2.0) / vs.x, (r.size.y - pad * 2.0) / vs.y])
		_seen_web[id] = true
		if b.has_meta("hint"):
			cmds.append("window.hcNote.hint(%s,%s)" % [JSON.stringify(id), JSON.stringify(b.get_meta("hint"))])
	if not on and _was_on:
		_read_web()
		_save()
	_was_on = on
	if not cmds.is_empty():
		JavaScriptBridge.eval("if (window.hcNote) {" + ";".join(cmds) + "}", true)


## close: hide the page box and keep what was typed
func hide() -> void:
	sync(Rect2(), false)


## the page side, put in once: a text box laid over the game canvas, and the save to the artifact's database
func _install_js() -> void:
	var key: String = "hc-notes-" + String(spec.get("key", "test"))
	var js := """
(function(){
  if (window.hcNote) return;
  var KEY = %s;
  var store = {}; try { store = JSON.parse(localStorage.getItem(KEY) || '{}') || {}; } catch (e) {}
  var boxes = {};
  var cv = document.querySelector('canvas');
  function keep(){ try { localStorage.setItem(KEY, JSON.stringify(store)); } catch (e) {} }
  function make(id){
    var ta = document.createElement('textarea');
    ta.setAttribute('aria-label', 'Test note');
    ta.style.cssText = 'position:fixed;display:none;z-index:20;box-sizing:border-box;margin:0;padding:5px 8px;border:0;outline:none;resize:none;background:transparent;color:#efe6d4;font:16px/1.3 system-ui,-apple-system,sans-serif;caret-color:#e0a43a;';
    ['keydown','keyup','keypress','input','paste'].forEach(function(t){ ta.addEventListener(t, function(e){ e.stopPropagation(); }); });
    ta.addEventListener('input', function(){ store[id] = ta.value; keep(); });
    document.body.appendChild(ta);
    boxes[id] = ta;
    return ta;
  }
  if (cv) cv.addEventListener('pointerdown', function(){ var a = document.activeElement; if (a && a.tagName === 'TEXTAREA') a.blur(); }, true);
  window.hcNote = {
    show: function(id, start, x, y, w, h){
      var ta = boxes[id] || make(id);
      if (store[id] === undefined && start !== null && start !== undefined) store[id] = start;
      if (ta.value !== (store[id] || '') && document.activeElement !== ta) ta.value = store[id] || '';
      var c = (cv || document.body).getBoundingClientRect();
      ta.style.left = (c.left + x * c.width) + 'px'; ta.style.top = (c.top + y * c.height) + 'px';
      ta.style.width = (w * c.width) + 'px'; ta.style.height = (h * c.height) + 'px';
      ta.style.display = 'block';
    },
    hint: function(id, t){ if (boxes[id]) boxes[id].setAttribute('placeholder', t); },
    hide: function(id){ var ta = boxes[id]; if (ta) { if (document.activeElement === ta) ta.blur(); ta.style.display = 'none'; } },
    all: function(){ return store; },
    get: function(id){ return store[id] || ''; }
  };
  window.hcSubmitState = '';
  window.hcSubmit = function(s){
    window.hcSubmitState = 'saving';
    var done = false;
    setTimeout(function(){ if (!done) window.hcSubmitState = 'offline (no answer)'; }, 15000);
    (async function(){
      try {
        var db = (window.claude && window.claude.use) ? await window.claude.use('db') : null;
        if (!db) { done = true; window.hcSubmitState = 'offline'; return; }
        var o = JSON.parse(s);
        await db.doc('feedback/' + o.id).set(o);
        done = true; window.hcSubmitState = 'saved';
      } catch (e) { done = true; window.hcSubmitState = 'error ' + ((e && e.message) || e); }
    })();
  };
})();
""" % JSON.stringify(key)
	JavaScriptBridge.eval(js, true)
