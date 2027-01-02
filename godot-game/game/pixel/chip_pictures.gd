class_name ChipPictures
extends RefCounted
## Are the pictures on the graphics chip what their files say? For the app with Metal only.
## The engine gives up waiting for Apple's chip after a second and then uses the same memory for the next picture it sends
## over, so pictures loaded meanwhile can arrive damaged: a rock's shadow became a whole dark square, two people of Halden
## were gone (seen on the cloud Macs, 01-02; never yet on a phone). Each shadow picture is read back once, soon after it was
## loaded, and sent again if it is wrong; only where one was, all the others (people, buildings, land) are looked at too.
## The count stands on "How the app runs", in the notes' facts, and goes into a bug report when it is not 0.

const SLICE := 12                       # ms in one go: the game goes on meanwhile

static var looked := 0
static var mended := 0


static func says() -> String:
	return "%d of %d pictures arrived damaged%s" % [mended, looked, ", put right" if mended > 0 else ""]


static func watch(main: Node) -> void:
	if not MetalLook.on():
		return
	looked = 0
	mended = 0
	_done = {}
	var round_ := 0
	while round_ < 3 or mended > 0:            # (a phone that never damages one is left alone after the first half minute)
		if round_ > 0:
			await main.get_tree().create_timer([0.0, 4.0, 12.0, 15.0][mini(round_, 3)]).timeout
			if not is_instance_valid(main):
				return
		round_ += 1
		var had := mended
		for all in [false, true]:
			if all and mended == 0:
				break
			var t0 := Time.get_ticks_msec()
			for t in _pictures(main, all):
				_look(t)
				if Time.get_ticks_msec() - t0 > SLICE:
					await main.get_tree().process_frame
					if not is_instance_valid(main):
						return
					t0 = Time.get_ticks_msec()
		if mended > had:
			main.hf.mark_added()               # the still shadows once more, with the right shapes
			BugReports.tell("pictures", says())


## everything in one go (the Macs' test pictures)
static func now(main: Node) -> void:
	if MetalLook.on():
		for t in _pictures(main, true):
			_look(t)


static var _done := {}


## the pictures in use that were not looked at before: the shadow cards' or all of them
static func _pictures(main: Node, all: bool) -> Array[Texture2D]:
	var list: Array[Texture2D] = []
	var seen := {}
	var todo: Array = [main if all else main.pieces]
	while not todo.is_empty():
		var n: Node = todo.pop_back()
		todo.append_array(n.get_children())
		var ms := []
		if n is GeometryInstance3D:
			ms = [n.material_override, n.material_overlay]
			if all and n is MeshInstance3D and n.mesh != null:
				for i in n.mesh.get_surface_count():
					ms.append(n.get_active_material(i))
		elif all and n is CanvasItem:
			ms = [n.material]
		for m in ms:
			if not (m is ShaderMaterial) or m.shader == null or seen.has(m) or not (all or m.shader == PixelPieces.SHIP_HEIGHT):
				continue
			seen[m] = true
			for u in (m.shader.get_shader_uniform_list() if all else [{"name": "hb"}]):
				var t = m.get_shader_parameter(u["name"])
				if t is CompressedTexture2D and not _done.has(t.get_rid()):
					_done[t.get_rid()] = true
					list.append(t)
	return list


static func _look(t: Texture2D) -> void:
	var file := MetalLook.picture(t.resource_path)
	var chip := RenderingServer.texture_2d_get(t.get_rid())
	if file == null or chip == null or chip.get_size() != file.get_size() or chip.is_compressed():
		return
	looked += 1
	if file.get_format() != chip.get_format():
		file.convert(chip.get_format())
	var n := file.get_data().size()
	if file.get_data() == (chip.get_data().slice(0, n) if chip.has_mipmaps() else chip.get_data()):
		return
	mended += 1
	if chip.has_mipmaps():
		file.generate_mipmaps()
	RenderingServer.texture_2d_update(t.get_rid(), file, 0)
