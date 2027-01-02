extends "res://tests/phone_speed.gd"
## phone_speed, with the still shadows made once more after everything has loaded, so that two renderers show the same moment
func _process(d):
	if f == 90 or f == 120:
		ChipPictures.now(main)               # (the cloud Macs' chip damages some while loading)
		if f == 90 or ChipPictures.mended > 0:
			print("PICTURES ", ChipPictures.says())
	if f == 90:
		for i in 600:
			main.mood._process(0.05)     # (a land's air comes slowly)
		main.hf.mark_added()
		main.grass.ease_off = 0          # (a Mac slow while loading had thinned it)
		main.grass._slow = -99.0
	return super(d)
