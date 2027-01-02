class_name AppNotes
extends CanvasLayer
## Quick notes in the iPhone app (1-1, Grigor: "There doesn't seem to be a way similar to within Claude for me to report, to
## make notes in the app version ... So it's quickly making notes for you. Maybe it compiles them and then I send them to you").
## NOTE (the same small button as in Game in Claude, under the wrist device) holds the game still and takes the picture; he
## types or speaks (the microphone on the phone's keyboard) and SAVE puts him back where he was. The notes wait on the phone,
## user://notes. SEND puts all that were not sent yet into one PDF, a page for each, and opens the iPhone's own share
## sheet (app/share/notes_share.mm), from where it goes into the chat. Nothing is sent by itself.
## Only in the app: Game in Claude has its own button in the page (tools/web_feedback.html).

const DIR := "user://notes"
const OUT := "user://outbox"
const KEEP_SENT := 30

var fb: FeedbackHook
var notes: Array = []              # {id, text, facts, sent}, oldest first
var _mode := ""                    # "" the game | shot | write | list
var _now := {}                     # the note being written
var _from_list := false
var _page: Control
var _box: TextEdit
var _pill: Control
var _pill_r := Rect2()
var _finger := -99
var _was_paused := false
var _said: Label
var _said_t := 0.0
var _sending := 0.0                # s the share sheet has been asked for
var _asked: Array = []


func setup(f: FeedbackHook) -> void:
	fb = f
	layer = 118
	process_mode = Node.PROCESS_MODE_ALWAYS
	DirAccess.make_dir_recursive_absolute(DIR)
	DirAccess.make_dir_recursive_absolute(OUT)
	for n in DirAccess.get_files_at(DIR):
		if n.ends_with(".json"):
			var d = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(n)))
			if d is Dictionary and d.has("id"):
				notes.append(d)
	notes.sort_custom(func(a, b): return String(a["id"]) < String(b["id"]))
	_pill = Control.new()
	_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill.draw.connect(_draw_pill)
	add_child(_pill)


func waiting() -> int:
	return notes.filter(func(n): return not n.get("sent", false)).size()


func count_line() -> String:
	return "None yet" if notes.is_empty() else "%d to send" % waiting() if waiting() > 0 else "All sent"


# ------------------------------------------------------------------ the button in the game
func _pill_shown() -> bool:
	if _mode != "" or fb.main == null:
		return false
	var w = fb.main.get("welcome")
	var hud = fb.main.get("hud")
	return hud != null and hud.get("dial") != null and hud.visible and hud.hidden_t <= 0.0 and not (w != null and w.covers())


func _place_pill() -> void:
	var hud = fb.main.hud
	var pt := V3Style.unit
	var y: float = hud.safe_top + pt * 54
	if hud.dial_open and not hud.dial.wide:
		y = hud.dial.panel.end.y + pt * 6
	var r := Rect2(Vector2(hud.side + pt * 10, y), Vector2(pt * 40, pt * 20))
	if r != _pill_r:
		_pill_r = r
		_pill.queue_redraw()


func _draw_pill() -> void:
	var r := _pill_r
	V3Style.panel(_pill, r, V3Style.a(V3Style.SMOKE, 0.5), V3Style.a(V3Style.HAIRLINE, 0.7), 20.0)
	var f := roundi(V3Style.pt(V3Style.size_of(10)))
	V3Style.caps(_pill, Vector2(r.position.x, r.get_center().y + f * 0.36), "Note", 10, V3Style.a(V3Style.TEXT, 0.85), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 600)


func _process(delta: float) -> void:
	_pill.visible = _pill_shown()
	if _pill.visible:
		_place_pill()
	if _said_t > 0.0:
		_said_t -= delta
		if _said_t <= 0.0:
			_hush()
	if _sending > 0.0:
		_wait_share(delta)


func _input(e: InputEvent) -> void:
	if not _pill.visible:
		return
	var down := false
	var id := -2
	if e is InputEventScreenTouch:
		down = e.pressed
		id = e.index
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		down = e.pressed
	else:
		return
	if down and _finger == -99 and V3Style.touch(_pill_r).has_point(e.position) and not _device_under(e.position):
		_finger = id
		get_viewport().set_input_as_handled()
	elif not down and id == _finger:
		_finger = -99
		get_viewport().set_input_as_handled()
		if V3Style.touch(_pill_r).grow(V3Style.pt(12)).has_point(e.position):
			start()


## the wide touch area must not take the lower edge of the wrist device's button
func _device_under(p: Vector2) -> bool:
	return p.y < _pill_r.position.y - V3Style.pt(6)


## the picture first, then the page: the game stands still meanwhile
func start() -> void:
	if _mode != "":
		return
	_mode = "shot"
	_pill.visible = false
	_was_paused = get_tree().paused
	get_tree().paused = true
	var img: Image = null
	for i in 5:
		await RenderingServer.frame_post_draw
		if i == 0:
			continue                   # (this one may still hold the button)
		img = get_viewport().get_texture().get_image()
		if img != null and not img.is_empty():
			break
	_now = {"id": Time.get_datetime_string_from_system(false).replace(":", "").replace("T", "_") + "_%03d" % (Time.get_ticks_msec() % 1000),
		"when": Time.get_datetime_string_from_system(false, true).left(16), "text": "", "facts": fb.report_facts(), "sent": false}
	if img != null and not img.is_empty():
		img.convert(Image.FORMAT_RGB8)
		img.save_jpg(_pic(_now), 0.88)
		_now["w"] = img.get_width()
		_now["h"] = img.get_height()
	_from_list = false
	_write_page()


func open_list() -> void:
	if _mode == "":
		_was_paused = get_tree().paused
		get_tree().paused = true
	_list_page()


func _back() -> void:
	_clear()
	_mode = ""
	_now = {}
	fb._back = 5.0                     # (the time spent writing is no freeze)
	get_tree().paused = _was_paused


# ------------------------------------------------------------------ kept on the phone
func _pic(n: Dictionary) -> String:
	return DIR.path_join("%s.jpg" % n["id"])


func _store(n: Dictionary) -> bool:
	var f := FileAccess.open(DIR.path_join("%s.json" % n["id"]), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(n))
	return true


func _drop(n: Dictionary) -> void:
	notes.erase(n)
	DirAccess.remove_absolute(_pic(n))
	DirAccess.remove_absolute(DIR.path_join("%s.json" % n["id"]))


func _save_now() -> bool:
	if _now.is_empty():
		return false
	if _box != null and _now["text"] != _box.text.strip_edges():
		_now["text"] = _box.text.strip_edges()
		_now["sent"] = false
	if not _store(_now):
		return false
	if not notes.has(_now):
		notes.append(_now)
	return true


func _notification(what: int) -> void:
	# (he leaves the app in the middle of a note: his words are not lost)
	if what == NOTIFICATION_APPLICATION_PAUSED and _mode == "write" and _box != null and _box.text.strip_edges() != "":
		_save_now()


# ------------------------------------------------------------------ the pages
func _clear() -> void:
	_box = null
	if _page != null:
		DisplayServer.virtual_keyboard_hide()
		_page.queue_free()
		_page = null


## a smoke page over everything; gives back the free room inside the phone's edges
func _new_page() -> Rect2:
	_clear()
	_hush()
	var vs := get_viewport().get_visible_rect().size
	var e := AppBuild.edges(Vector2(get_viewport().get_window().size)) / maxf(V3Style.phys, 0.001)
	_page = ColorRect.new()
	_page.color = V3Style.a(V3Style.SMOKE, V3Style.GLASS_SHEET)
	_page.size = vs
	_page.gui_input.connect(func(ev):
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed and _box != null:
			_box.release_focus())
	add_child(_page)
	var m := V3Style.pt(14)
	return Rect2(maxf(e.x, m), maxf(e.y, m) + V3Style.pt(4), vs.x - maxf(e.x, m) - maxf(e.z, m), vs.y - maxf(e.y, m) - maxf(e.w, m) - V3Style.pt(4))


func _label(r: Rect2, s: String, size := 12.0, col := V3Style.TEXT, wt := 400, lines := 0) -> Label:
	var t := Label.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_font_override("font", V3Style.font(wt))
	t.add_theme_font_size_override("font_size", roundi(V3Style.pt(V3Style.size_of(size))))
	t.add_theme_color_override("font_color", col)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if lines > 0:
		t.max_lines_visible = lines
		t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	t.text = s
	t.position = r.position
	t.size = r.size
	return t


func _button(r: Rect2, s: String, go: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = s.to_upper()
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", V3Style.font(600, 112.0, V3Style.pt(1.2)))
	b.add_theme_font_size_override("font_size", roundi(V3Style.pt(V3Style.size_of(12))))
	var fill := V3Style.AMBER if main else V3Style.a(V3Style.GLASS, 0.7)
	var down := V3Style.AMBER_DOWN if main else V3Style.HAIRLINE
	for k in ["normal", "hover", "pressed", "disabled", "focus"]:
		b.add_theme_stylebox_override(k, V3Style.box(down if k == "pressed" else V3Style.a(fill, 0.35) if k == "disabled" else fill,
			Color(0, 0, 0, 0) if main else V3Style.a(V3Style.HAIRLINE, 0.9), 20.0))
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, V3Style.SMOKE if main else V3Style.TEXT)
	b.clip_text = true
	b.position = r.position
	b.ready.connect(func(): b.size = r.size)       # (before that it would grow to the engine's own letters)
	b.pressed.connect(go)
	return b


func _photo(r: Rect2, n: Dictionary) -> Rect2:
	var img := Image.load_from_file(_pic(n)) if FileAccess.file_exists(_pic(n)) else null
	if img == null or img.is_empty():
		return Rect2(r.position, Vector2.ZERO)
	var k := minf(r.size.x / img.get_width(), r.size.y / img.get_height())
	var t := TextureRect.new()
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = Vector2(img.get_size()) * k
	var px := Vector2i(t.size * maxf(V3Style.phys, 1.0))
	if px.x < img.get_width() and px.x > 0:
		img.resize(px.x, px.y, Image.INTERPOLATE_BILINEAR)
	t.texture = ImageTexture.create_from_image(img)
	t.position = r.position
	_page.add_child(t)
	return Rect2(t.position, t.size)


## everything he needs stands in the upper part: the keyboard covers the rest
func _write_page() -> void:
	_mode = "write"
	var r := _new_page()
	var pt := V3Style.unit
	var wide := r.size.x > r.size.y
	var facts: Dictionary = _now.get("facts", {})
	var where := "%s\n%s" % [facts.get("place", ""), facts.get("doing", "")]
	var others := waiting() - (1 if notes.has(_now) and not _now.get("sent", false) else 0)
	var bw := pt * 96
	var bh := pt * 44
	var pic: Rect2
	var box: Rect2
	var x := r.position.x
	if wide:
		pic = _photo(Rect2(r.position, Vector2(r.size.x * 0.28, pt * 150)), _now)
		x = pic.end.x + pt * 12 if pic.size.x > 0.0 else r.position.x
		box = Rect2(x, r.position.y, r.end.x - x - bw - pt * 10, pt * 104)
		_page.add_child(_label(Rect2(x, box.end.y + pt * 6, box.size.x, pt * 30), where.replace("\n", " · "), 10, V3Style.DIM_TEXT, 400, 2))
		var bx := r.end.x - bw
		_page.add_child(_button(Rect2(bx, r.position.y, bw, bh), "Save", _on_save, true))
		_page.add_child(_button(Rect2(bx, r.position.y + bh + pt * 8, bw, bh), "Delete" if notes.has(_now) else "Cancel", _on_cancel))
		if not _from_list and others > 0:
			_page.add_child(_button(Rect2(bx, r.position.y + (bh + pt * 8) * 2, bw, bh), "List (%d)" % others, _on_list))
	else:
		pic = _photo(Rect2(r.position, Vector2(r.size.x * 0.5, pt * 150)), _now)
		x = pic.end.x + pt * 12 if pic.size.x > 0.0 else r.position.x
		_page.add_child(_label(Rect2(x, r.position.y, r.end.x - x, pt * 24), "Note", 20, V3Style.TEXT, 600))
		_page.add_child(_label(Rect2(x, r.position.y + pt * 30, r.end.x - x, pt * 70), where, 12, V3Style.DIM_TEXT, 400, 4))
		if not _from_list and others > 0:
			_page.add_child(_button(Rect2(x, r.position.y + pt * 106, minf(r.end.x - x, pt * 130), bh), "My notes (%d)" % others, _on_list))
		box = Rect2(r.position.x, r.position.y + pt * 160, r.size.x, pt * 120)
		var by := box.end.y + pt * 10
		_page.add_child(_button(Rect2(r.position.x, by, (r.size.x - pt * 10) * 0.4, bh), "Delete" if notes.has(_now) else "Cancel", _on_cancel))
		_page.add_child(_button(Rect2(r.position.x + (r.size.x - pt * 10) * 0.4 + pt * 10, by, (r.size.x - pt * 10) * 0.6, bh), "Save", _on_save, true))
	_box = TextEdit.new()
	_box.position = box.position
	_box.size = box.size
	_box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_box.placeholder_text = "Type, or tap the microphone on the keyboard and talk"
	_box.add_theme_font_override("font", V3Style.font(400))
	_box.add_theme_font_size_override("font_size", roundi(pt * 16))
	_box.add_theme_color_override("font_color", V3Style.TEXT)
	_box.add_theme_color_override("font_placeholder_color", V3Style.DIM_TEXT)
	_box.add_theme_color_override("caret_color", V3Style.AMBER)
	for k in ["normal", "focus"]:
		var sb: StyleBoxFlat = V3Style.box(V3Style.a(V3Style.GLASS, 0.6), V3Style.HAIRLINE, 6.0).duplicate()
		sb.set_content_margin_all(pt * 9)
		_box.add_theme_stylebox_override(k, sb)
	_box.text = _now.get("text", "")
	_page.add_child(_box)
	_box.grab_focus()
	_box.set_caret_line(_box.get_line_count() - 1)
	_box.set_caret_column(_box.get_line(_box.get_line_count() - 1).length())


func _on_save() -> void:
	if not _save_now():
		_say("The phone could not store this note. Is it full?")
		return
	if _from_list:
		_list_page()
		return
	_back()
	_say("Saved. %d to send." % waiting())


func _on_cancel() -> void:
	_drop(_now)
	if _from_list:
		_list_page()
	else:
		_back()


## to the list from a new note: with words it is saved, an empty one is let go
func _on_list() -> void:
	if _box != null and _box.text.strip_edges() != "":
		_save_now()
	else:
		_drop(_now)
	_list_page()


func _list_page() -> void:
	_mode = "list"
	_now = {}
	var r := _new_page()
	var pt := V3Style.unit
	var bh := pt * 44
	_page.add_child(_label(Rect2(r.position, Vector2(r.size.x * 0.6, pt * 28)), "My notes", 20, V3Style.TEXT, 600))
	_page.add_child(_button(Rect2(r.end.x - pt * 96, r.position.y - pt * 4, pt * 96, bh), "Close", _back))
	var n := waiting()
	var say := "Send puts them all in one file. In the sheet that opens, pick Claude, or Save to Files and attach it in the chat."
	if notes.is_empty():
		say = "No notes yet. Tap NOTE while you play."
	elif n == 0:
		say = "All sent. Tap a note to change it and send it again."
	_page.add_child(_label(Rect2(r.position.x, r.position.y + pt * 46, r.size.x, pt * 48), say, 12, V3Style.DIM_TEXT))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.position = Vector2(r.position.x, r.position.y + pt * 98)
	sc.size = Vector2(r.size.x, r.end.y - sc.position.y - bh - pt * 10)
	_page.add_child(sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", roundi(pt * 6))
	sc.add_child(col)
	for i in range(notes.size() - 1, -1, -1):
		col.add_child(_row(notes[i], r.size.x))
	if n > 0:
		_page.add_child(_button(Rect2(r.position.x, r.end.y - bh, r.size.x, bh), "Send %d %s" % [n, "note" if n == 1 else "notes"], send, true))


func _row(n: Dictionary, w: float) -> Control:
	var pt := V3Style.unit
	var b := _button(Rect2(0, 0, w, pt * 56), "", func():
		_now = n
		_from_list = true
		_write_page())
	b.custom_minimum_size = Vector2(w, pt * 56)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, V3Style.box(V3Style.a(V3Style.GLASS, 0.9 if k == "pressed" else 0.5), V3Style.a(V3Style.HAIRLINE, 0.8), 6.0))
	var sent: bool = n.get("sent", false)
	b.add_child(_label(Rect2(pt * 10, pt * 6, w - pt * 20, pt * 24), n["text"].replace("\n", " ") if n["text"] != "" else "Only a picture", 14, V3Style.DIM_TEXT if sent else V3Style.TEXT, 500, 1))
	b.add_child(_label(Rect2(pt * 10, pt * 31, w - pt * 20, pt * 18), "%s%s · %s" % ["Sent · " if sent else "", n.get("when", ""), n.get("facts", {}).get("place", "")], 10, V3Style.DIM_TEXT, 400, 1))
	return b


func _hush() -> void:
	_said_t = 0.0
	if _said != null:
		_said.queue_free()
		_said = null


func _say(s: String) -> void:
	_hush()
	var vs := get_viewport().get_visible_rect().size
	var pt := V3Style.unit
	_said = _label(Rect2(vs.x * 0.5 - pt * 150, vs.y * 0.5 - pt * 20, pt * 300, pt * 40), s, 14, V3Style.TEXT, 500)
	_said.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var sb: StyleBoxFlat = V3Style.box(V3Style.a(V3Style.SMOKE, V3Style.GLASS_OVER), V3Style.a(V3Style.HAIRLINE, 0.9), 14.0).duplicate()
	sb.set_content_margin_all(pt * 8)
	_said.add_theme_stylebox_override("normal", sb)
	add_child(_said)
	_said_t = 3.5


# ------------------------------------------------------------------ one file for all, and the iPhone's share sheet
func send() -> void:
	if _sending > 0.0:
		return
	_asked = notes.filter(func(n): return not n.get("sent", false))
	if _asked.is_empty():
		return
	for f in DirAccess.get_files_at(OUT):
		DirAccess.remove_absolute(OUT.path_join(f))
	var path := OUT.path_join("Game notes %s.pdf" % Time.get_datetime_string_from_system(false, true).left(16).replace(":", "."))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_say("The phone could not store the file. Is it full?")
		return
	f.store_buffer(NotesPdf.make(_asked, _pic))
	f.close()
	# the app's own small part (app/share/notes_share.mm) watches this folder: written beside and renamed, so it is never half there
	f = FileAccess.open(OUT.path_join("ask.part"), FileAccess.WRITE)
	f.store_string(ProjectSettings.globalize_path(path))
	f.close()
	DirAccess.rename_absolute(OUT.path_join("ask.part"), OUT.path_join("ask.txt"))
	_sending = 0.001


func _wait_share(delta: float) -> void:
	_sending += delta
	var a := OUT.path_join("answer.txt")
	if FileAccess.file_exists(a):
		var s := FileAccess.get_file_as_string(a).strip_edges()
		if s == "open":
			_sending = 0.001               # the sheet is up: he takes as long as he likes
			return
		DirAccess.remove_absolute(a)
		_sending = 0.0
		if s == "sent":
			for n in _asked:
				n["sent"] = true
				_store(n)
			var old := notes.filter(func(n): return n.get("sent", false))
			for i in maxi(old.size() - KEEP_SENT, 0):
				_drop(old[i])
			if _mode == "list":
				_list_page()
			_say("Done. They stay in this list.")
	elif _sending > 5.0:
		_sending = 0.0
		_say("The share sheet did not open. Your notes are still here.")
