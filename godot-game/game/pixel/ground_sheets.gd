class_name GroundSheets
extends RefCounted
## The painted ground covers' pictures (GroundKits says what they are). They ride behind the planet's sights in one array of
## pictures, because the ground may read 16 pictures at most: PlanetSights asks for layers() whenever it builds that array.

const FILE := "res://pixel/ground/sheets.bin"       # a webp picture
const HERE := "res://pixel/ground/here.tres"
const PACK := "ground"
const N := 256
const DOTS := 4                        # sizes of dot, one layer each

static var _ims: Array[Image] = []


static func count() -> int:
	return GroundKits.SHEETS.size() * DOTS


## appends them to an array's pictures and tells the shader where they begin; nothing while they are still on their way
static func lay(ims: Array[Image]) -> void:
	if _ims.is_empty() and OutfitPack.fetch(PACK, HERE):
		var all := Image.new()
		if all.load_webp_from_buffer(FileAccess.get_file_as_bytes(FILE)) == OK:
			all.convert(Image.FORMAT_RGBA8)
			for s in GroundKits.SHEETS.size():
				for d in DOTS:
					_ims.append(all.get_region(Rect2i(d * N, s * N, N, N)))
	RenderingServer.global_shader_parameter_set("gs_first", float(ims.size()) if not _ims.is_empty() else -1.0)
	ims.append_array(_ims)


static func here() -> bool:
	return not _ims.is_empty()


## true once, when they have come after the array was built without them
static func came() -> bool:
	return _ims.is_empty() and OutfitPack.fetch(PACK, HERE)
