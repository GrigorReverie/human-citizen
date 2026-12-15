class_name SoundMix
extends RefCounted
## Game sound mixes with music playing on the phone instead of cutting it off (the old game's pSM patch: iOS
## audio session type "ambient"). Only does anything in the web build on a browser that has the audioSession API.

static func apply() -> bool:
	if not OS.has_feature("web"):
		return false
	var r = JavaScriptBridge.eval("(function(){try{if(navigator.audioSession){navigator.audioSession.type='ambient';return true}}catch(e){}return false})()", true)
	return bool(r)
