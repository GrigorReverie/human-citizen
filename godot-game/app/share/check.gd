extends Node
## The app's note pages on a simulated iPhone without the game behind them (the full game never gets past its start there):
## writing with the real keyboard, the list, then the real share sheet with a real file. share/check.sh starts it.
func _ready() -> void:
	RenderingServer.set_default_clear_color(Color(0.72, 0.52, 0.33))
	await get_tree().create_timer(2.0).timeout
	var win := Vector2(get_window().size)
	V3Style.phys = win.x / get_viewport().get_visible_rect().size.x
	V3Style.unit = AppBuild.dpr() / V3Style.phys
	print("window ", win, " dpr ", AppBuild.dpr(), " edges ", AppBuild.edges(win), " out ", ProjectSettings.globalize_path("user://"))
	var n := AppNotes.new()
	n.setup(FeedbackHook.new())
	add_child(n)
	await n.start()
	await get_tree().create_timer(20.0).timeout
	print("keyboard ", DisplayServer.virtual_keyboard_get_height(), " focus ", n._box.has_focus())
	n._box.text = "A note from the simulated iPhone: it\u2019s here."
	n._on_save()
	print("kept ", n.notes.size())
	await get_tree().create_timer(3.0).timeout
	n.open_list()
	await get_tree().create_timer(15.0).timeout
	n.send()
	for i in 30:
		await get_tree().create_timer(1.0).timeout
		print("sending ", n._sending, " answer ", FileAccess.get_file_as_string("user://outbox/answer.txt") if FileAccess.file_exists("user://outbox/answer.txt") else "none")
