class_name OutfitPack
extends RefCounted
## The suit sheets (people/captain/<look>/: suit, armour, hazmat and their pieces <suit>_top, <suit>_helm) ride in
## small packs of their own on the phone build, one per look, fetched the first time anyone wears that look: the game
## pack stays under its 30 MB phone budget and nothing is held for looks nobody has on. Desktop / tests read them
## straight from res://.
## Web: the page serves outfit_<look>.b64.txt beside pck0/pck1; the browser fetches and decodes it into the engine's
## files, then it is mounted.

static var _state := {}         # look -> "loading", "ok", "fail" (missing = not asked)
static var _asked_at := {}


static func path_of(o: String) -> String:
	return "/tmp/hc_outfit_%s.pck" % o


static func available(o: String) -> bool:
	return fetch(o, "res://people/captain/%s/idle_8_c.png" % o)


## any small picture pack (a look, or a weapon in someone's hands): true once its pictures (probe = one of them) are here
static func fetch(o: String, probe: String) -> bool:
	if _state.get(o, "") == "here":
		return true
	if ResourceLoader.exists(probe):
		_state[o] = "here"
		return true
	if not OS.has_feature("web"):
		return false
	var st := String(_state.get(o, ""))
	if st == "":
		_start(o)
	elif st == "loading":
		_poll(o)
	return _state.get(o, "") == "ok" and ResourceLoader.exists(probe)


static func busy() -> bool:
	return _state.values().has("loading")


static func state(o: String) -> String:
	return String(_state.get(o, ""))


static func _start(o: String) -> void:
	_state[o] = "loading"
	_asked_at[o] = Time.get_ticks_msec()
	# decoded in the page and written straight into the engine's file system: the pack never passes through a
	# Godot String (4 bytes a character, ~10 MB for a few MB of pictures)
	var key := "hcOutfit_" + o
	JavaScriptBridge.eval("window." + key + " = ''; fetch('outfit_" + o + ".b64.txt').then(function(r){ if (!r.ok) throw 0; return r.text(); })" +
		".then(function(t){ var s = atob(t), a = new Uint8Array(s.length); for (var i = 0; i < s.length; i++) a[i] = s.charCodeAt(i);" +
		" engine.copyToFS('" + path_of(o) + "', a.buffer); window." + key + " = 'ok'; }).catch(function(){ window." + key + " = 'fail'; });", true)


static func _poll(o: String) -> void:
	var r = JavaScriptBridge.eval("window.hcOutfit_" + o, true)
	if r is String and r == "ok":
		_state[o] = "ok" if ProjectSettings.load_resource_pack(path_of(o), false) else "fail"
	elif (r is String and r == "fail") or Time.get_ticks_msec() - int(_asked_at[o]) > 60000:
		_state[o] = "fail"
