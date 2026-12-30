class_name V3ShipMarks
extends RefCounted
## The marks on her systems (Grigor 12-29: "I do want the buttons to be visible clearly where I'm supposed to tap, what
## I'm supposed to tap for the systems"): a dark disc with a solid rim in the system's state colour, its icon, and its
## short name on a plate below. Beside it the disc is bigger and the plate says what state it is in. Red ones beat.
## 12-30 (Grigor: "a little too big"): drawn at about 70%; the area that takes the tap stays as it was (v3_hud).
## v3_hud._draw_marks draws every marker that carries a "tone" with this, one or folded.

static func col(tone: String) -> Color:
	match tone:
		"bad": return V3Style.DANGER
		"worn": return V3Style.AMBER
		"fine": return V3Style.TEAL.lightened(0.15)
	return V3Style.TEXT


static func radius(near: bool) -> float:
	return V3Style.pt(10.5 if near else 8.5)


static func draw(c, m: Dictionary, sp: Vector2, near: bool) -> void:
	var tone := String(m.get("tone", "use"))
	var k := col(tone)
	var r := radius(near)
	var t := Time.get_ticks_msec() / 1000.0
	var one := maxf(1.0, V3Style.pt(1))
	if bool(m.get("small", false)):
		var q := V3Style.pt(3.0 if tone == "use" or tone == "fine" else 4.0)
		c.draw_circle(sp, q + one * 1.8, V3Style.a(V3Style.SMOKE, 0.9))
		c.draw_circle(sp, q, V3Style.a(k, 1.0))
		return
	if tone == "bad" or bool(m.get("beat", false)):
		var b := fmod(t, 1.2) / 1.2
		c.draw_arc(sp, r + V3Style.pt(1) + V3Style.pt(7) * b, 0, TAU, 36, V3Style.a(k, 0.75 * (1.0 - b)), V3Style.pt(1.6), true)
	c.draw_circle(sp, r + one * 1.6, V3Style.a(V3Style.SMOKE, 0.9))
	c.draw_circle(sp, r, V3Style.a(k, 1.0))
	c.draw_circle(sp, r - V3Style.pt(1.3), V3Style.a(V3Style.SMOKE, 1.0))
	V3Style.icon(c, String(m.get("icon", "more")), sp, 11 if near else 9, V3Style.a(k if tone != "fine" else V3Style.TEXT, 1.0))
	var ring := float(m.get("ring", 0.0))
	if ring > 0.001:
		c.draw_arc(sp, r + V3Style.pt(3), -PI * 0.5, -PI * 0.5 + TAU * clampf(ring, 0.0, 1.0), 40, V3Style.AMBER, V3Style.pt(2.4), true)
	var tag := String(m.get("tag", ""))
	if tag == "":
		return
	var pr := plate(tag, sp, near)
	name_plate(c, tag, pr)


## the name on its plate. The type stays at the smallest size the game uses (it must read on a phone); the letters are
## narrow and close, which is what makes the plate small
static func name_plate(c, tag: String, pr: Rect2) -> void:
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.78), Color(0, 0, 0, 0), 3), pr)
	var fs := int(round(V3Style.pt(V3Style.size_of(9.0))))
	c.draw_string(V3Style.font(600, 78.0, 0.0), Vector2(pr.position.x, pr.end.y - V3Style.pt(2.3)), tag.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, fs, V3Style.TEXT)


static func plate(tag: String, sp: Vector2, near: bool) -> Rect2:
	var fs := int(round(V3Style.pt(V3Style.size_of(9.0))))
	var w: float = V3Style.font(600, 78.0, 0.0).get_string_size(tag.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + V3Style.pt(6)
	return Rect2(sp.x - w * 0.5, sp.y + radius(near) + V3Style.pt(2), w, V3Style.pt(11))
