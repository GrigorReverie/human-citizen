class_name AppBuild
extends RefCounted
## The game as an installed iPhone app (12-31, Grigor: "I cannot really see the good quality of the game since we're having
## to limit it all the time"). A browser tab on his phone is shut down somewhere past 256 MB of video memory, so Version 3
## lets go of whatever is not in view. An app may hold far more, so there those rules rest and nothing leaves or comes
## back while he plays. What the phone's heat and battery limit (30 pictures a second, the art pixels) stays as it is.
## app=1 on the command line = the same in tests.

static var _on := -1


static func on() -> bool:
	if _on < 0:
		_on = int(OS.has_feature("ios") or OS.get_cmdline_user_args().has("app=1"))
	return _on == 1


## screen pixels per point (3 on his phone); the browser's devicePixelRatio, asked of the phone itself
static func dpr() -> float:
	return maxf(1.0, DisplayServer.screen_get_scale()) if OS.has_feature("ios") else 1.0


## what the phone keeps for itself at the edges (the camera cut-out, the home bar), in screen pixels: left, top, right, bottom.
## safe=l,t,r,b on the command line = tests
static func edges(win: Vector2) -> Vector4:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("safe="):
			var p := a.substr(5).split_floats(",")
			return Vector4(p[0], p[1], p[2], p[3])
	if not OS.has_feature("ios"):
		return Vector4.ZERO
	var r := Rect2(DisplayServer.get_display_safe_area())
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return Vector4.ZERO
	return Vector4(maxf(r.position.x, 0.0), maxf(r.position.y, 0.0), maxf(win.x - r.end.x, 0.0), maxf(win.y - r.end.y, 0.0))
