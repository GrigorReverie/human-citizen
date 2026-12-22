class_name OutfitPack
extends RefCounted
## The suit sheets (people/captain/suit|armour|hazmat) ride in their own small pack on the phone build, fetched the
## first time anyone wears a suit: the game pack stays under its 30 MB phone budget and nothing is held in memory
## for suits nobody has on. Desktop / tests read them straight from res://.
## Web: the page serves outfits.b64.txt beside pck0/pck1; the browser fetches and decodes it into the engine's files, then it is mounted.

static var state := ""          # "" not asked, "loading", "ok", "fail"
static var _asked_at := 0
const PATH := "/tmp/hc_outfits.pck"


static func available(o: String) -> bool:
	if ResourceLoader.exists("res://people/captain/%s/idle_8_c.png" % o):
		return true
	if not OS.has_feature("web"):
		return false
	if state == "":
		_start()
	elif state == "loading":
		_poll()
	return state == "ok" and ResourceLoader.exists("res://people/captain/%s/idle_8_c.png" % o)


static func busy() -> bool:
	return state == "loading"


static func _start() -> void:
	state = "loading"
	_asked_at = Time.get_ticks_msec()
	# decoded in the page and written straight into the engine's file system: the pack never passes through a
	# Godot String (4 bytes a character, ~30 MB for a few MB of suits)
	JavaScriptBridge.eval("window.hcOutfits = ''; fetch('outfits.b64.txt').then(function(r){ if (!r.ok) throw 0; return r.text(); })" +
		".then(function(t){ var s = atob(t), a = new Uint8Array(s.length); for (var i = 0; i < s.length; i++) a[i] = s.charCodeAt(i);" +
		" engine.copyToFS('" + PATH + "', a.buffer); window.hcOutfits = 'ok'; }).catch(function(){ window.hcOutfits = 'fail'; });", true)


static func _poll() -> void:
	var r = JavaScriptBridge.eval("window.hcOutfits", true)
	if r is String and r == "ok":
		state = "ok" if ProjectSettings.load_resource_pack(PATH, false) else "fail"
	elif (r is String and r == "fail") or Time.get_ticks_msec() - _asked_at > 60000:
		state = "fail"
