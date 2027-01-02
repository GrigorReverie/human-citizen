class_name NotesPdf
extends RefCounted
## All notes in one PDF, a square page for each: the picture as the phone drew it, his words beside it (an upright
## picture) or under it (sideways), and what the game knew at that moment. Plain PDF 1.4 with the built-in letters.

const P := 1000.0
## the phone's keyboard writes curly quotes and dashes: their places in the PDF's letters
const WIN := {0x2018: 0x91, 0x2019: 0x92, 0x201C: 0x93, 0x201D: 0x94, 0x2022: 0x95, 0x2013: 0x96, 0x2014: 0x97, 0x2026: 0x85, 0x20AC: 0x80}


static func make(notes: Array, pic: Callable) -> PackedByteArray:
	var o: Array[PackedByteArray] = []          # object bodies, 1-based in the file
	var kids := PackedStringArray()
	o.append("<< /Type /Catalog /Pages 2 0 R >>".to_ascii_buffer())
	o.append(PackedByteArray())
	o.append("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>".to_ascii_buffer())
	o.append("<< /Type /Font /Subtype /Type1 /BaseFont /Courier /Encoding /WinAnsiEncoding >>".to_ascii_buffer())
	for i in notes.size():
		var n: Dictionary = notes[i]
		var jpg := FileAccess.get_file_as_bytes(pic.call(n)) if FileAccess.file_exists(pic.call(n)) else PackedByteArray()
		var c := PackedByteArray()
		var at := Vector2(20, 20)
		var room := Vector2(P - 40, P - 40)
		if not jpg.is_empty():
			var w := float(n.get("w", 1))
			var h := float(n.get("h", 1))
			var k := minf(P / h, 620.0 / w) if h > w else minf(P / w, 560.0 / h)
			c.append_array(("q %.2f 0 0 %.2f 0 %.2f cm /I Do Q\n" % [w * k, h * k, P - h * k]).to_ascii_buffer())
			if h > w:
				at.x = w * k + 20
				room.x = P - at.x - 16
			else:
				at.y = h * k + 16
				room.y = P - at.y - 16
		var y := at.y
		y = _write(c, "F2", 15, at.x, y, room.x, ["NOTE %d OF %d   %s" % [i + 1, notes.size(), n.get("when", "")]]) + 12
		var words := String(n.get("text", ""))
		var fl := PackedStringArray()
		var facts: Dictionary = n.get("facts", {})
		for key in facts:
			fl.append("%s: %s" % [key, str(facts[key]).replace("\n", " / ")])
		if at.x < 30.0:
			fl = PackedStringArray(["   ".join(fl)])          # (sideways: little height, much width)
		# his words in the biggest letters that leave room, the facts under them
		var left := at.y + room.y - y
		for s in [26, 20, 15, 11, 8]:
			if _lines(words, s * 0.53, room.x).size() * s * 1.25 < left * 0.62 or s == 8:
				y = _write(c, "F1", s, at.x, y, room.x, [words if words != "" else "(only a picture)"]) + 14
				break
		left = at.y + room.y - y
		for s in [12, 10, 8, 6]:
			var m := 0
			for l in fl:
				m += _lines(l, s * 0.6, room.x).size()
			if m * s * 1.25 < left or s == 6:
				_write(c, "F2", s, at.x, y, room.x, fl)
				break
		var page := o.size() + 1
		kids.append("%d 0 R" % page)
		o.append(("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 %d %d] /Contents %d 0 R /Resources << /Font << /F1 3 0 R /F2 4 0 R >>%s >> >>"
			% [P, P, page + 1, "" if jpg.is_empty() else " /XObject << /I %d 0 R >>" % (page + 2)]).to_ascii_buffer())
		o.append(_stream("", c))
		if not jpg.is_empty():
			o.append(_stream("/Type /XObject /Subtype /Image /Width %d /Height %d /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode " % [n["w"], n["h"]], jpg))
	o[1] = ("<< /Type /Pages /Kids [%s] /Count %d >>" % [" ".join(kids), kids.size()]).to_ascii_buffer()
	var out := "%PDF-1.4\n".to_ascii_buffer()
	var where := PackedInt64Array()
	for i in o.size():
		where.append(out.size())
		out.append_array(("%d 0 obj\n" % (i + 1)).to_ascii_buffer())
		out.append_array(o[i])
		out.append_array("\nendobj\n".to_ascii_buffer())
	var x := out.size()
	var t := "xref\n0 %d\n0000000000 65535 f \n" % (o.size() + 1)
	for w in where:
		t += "%010d 00000 n \n" % w
	t += "trailer\n<< /Size %d /Root 1 0 R >>\nstartxref\n%d\n%%%%EOF\n" % [o.size() + 1, x]
	out.append_array(t.to_ascii_buffer())
	return out


static func _stream(head: String, body: PackedByteArray) -> PackedByteArray:
	var s := ("<< %s/Length %d >>\nstream\n" % [head, body.size()]).to_ascii_buffer()
	s.append_array(body)
	s.append_array("\nendstream".to_ascii_buffer())
	return s


static func _lines(s: String, ch: float, width: float) -> PackedStringArray:
	var most := maxi(int(width / ch), 8)
	var out := PackedStringArray()
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" "):
			while word.length() > most:
				if line != "":
					out.append(line)
					line = ""
				out.append(word.left(most))
				word = word.substr(most)
			if line != "" and line.length() + 1 + word.length() > most:
				out.append(line)
				line = word
			else:
				line = word if line == "" else line + " " + word
		out.append(line)
	return out


## lines from the top down; gives back where the next may start
static func _write(c: PackedByteArray, font: String, size: float, x: float, y: float, width: float, paras: Array) -> float:
	for p in paras:
		for l in _lines(p, size * (0.6 if font == "F2" else 0.53), width):
			y += size * 1.25
			c.append_array(("BT /%s %d Tf %.1f %.1f Td <" % [font, size, x, P - y]).to_ascii_buffer())
			var hex := ""
			for ch in l:
				var u: int = ch.unicode_at(0)
				if WIN.has(u):
					u = WIN[u]
				elif u < 32 or u > 255 or (u > 126 and u < 160):
					u = 63
				hex += "%02x" % u
			c.append_array((hex + "> Tj ET\n").to_ascii_buffer())
	return y
