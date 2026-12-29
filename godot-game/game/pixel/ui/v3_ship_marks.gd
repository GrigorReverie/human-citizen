class_name V3ShipMarks
extends RefCounted
## The marks on her systems (Grigor 12-29: "I do want the buttons to be visible clearly where I'm supposed to tap, what
## I'm supposed to tap for the systems"): a dark disc with a solid rim in the system's state colour, its icon, and its
## short name on a plate below. Beside it the disc is bigger and the plate says what state it is in. Red ones beat.
## v3_hud._draw_marks draws every marker that carries a "tone" with this, one or folded.

static func col(tone: String) -> Color:
	match tone:
		"bad": return V3Style.DANGER
		"worn": return V3Style.AMBER
		"fine": return V3Style.TEAL.lightened(0.15)
	return V3Style.TEXT


static func radius(near: bool) -> float:
	return V3Style.pt(15.0 if near else 12.0)


static func draw(c, m: Dictionary, sp: Vector2, near: bool) -> void:
	var tone := String(m.get("tone", "use"))
	var k := col(tone)
	var r := radius(near)
	var t := Time.get_ticks_msec() / 1000.0
	var one := maxf(1.0, V3Style.pt(1))
	if bool(m.get("small", false)):
		var q := V3Style.pt(4.2 if tone == "use" or tone == "fine" else 5.5)
		c.draw_circle(sp, q + one * 1.8, V3Style.a(V3Style.SMOKE, 0.9))
		c.draw_circle(sp, q, V3Style.a(k, 1.0))
		return
	if tone == "bad" or bool(m.get("beat", false)):
		var b := fmod(t, 1.2) / 1.2
		c.draw_arc(sp, r + V3Style.pt(1) + V3Style.pt(9) * b, 0, TAU, 36, V3Style.a(k, 0.75 * (1.0 - b)), V3Style.pt(1.6), true)
	c.draw_circle(sp, r + one * 1.6, V3Style.a(V3Style.SMOKE, 0.9))
	c.draw_circle(sp, r, V3Style.a(k, 1.0))
	c.draw_circle(sp, r - V3Style.pt(1.8), V3Style.a(V3Style.SMOKE, 1.0))
	V3Style.icon(c, String(m.get("icon", "more")), sp, 13, V3Style.a(k if tone != "fine" else V3Style.TEXT, 1.0))
	var ring := float(m.get("ring", 0.0))
	if ring > 0.001:
		c.draw_arc(sp, r + V3Style.pt(4), -PI * 0.5, -PI * 0.5 + TAU * clampf(ring, 0.0, 1.0), 40, V3Style.AMBER, V3Style.pt(3), true)
	var tag := String(m.get("tag", ""))
	if tag == "":
		return
	var pr := plate(tag, sp, near)
	c.draw_style_box(V3Style.box(V3Style.a(V3Style.SMOKE, 0.82), Color(0, 0, 0, 0), 3), pr)
	V3Style.caps(c, Vector2(pr.position.x, pr.end.y - V3Style.pt(3.2)), tag, 10, V3Style.a(V3Style.TEXT, 1.0), HORIZONTAL_ALIGNMENT_CENTER, pr.size.x, 650)


static func plate(tag: String, sp: Vector2, near: bool) -> Rect2:
	var w := V3Style.caps_width(tag, 10, 650) + V3Style.pt(8)
	return Rect2(sp.x - w * 0.5, sp.y + radius(near) + V3Style.pt(2.5), w, V3Style.pt(13.5))
