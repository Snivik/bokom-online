class_name OldText
## Words from stations and music files, which do not say how they are written. Russian ones use
## UTF-8 or the older Windows-1251, and what is no UTF-8 is read as that.

const MOST := 200 # letters
const UPPER := "ЂЃ‚ѓ„…†‡€‰Љ‹ЊЌЋЏђ‘’“”•–—\u00a0™љ›њќћџ\u00a0ЎўЈ¤Ґ¦§Ё©Є«¬\u00a0®Ї°±Ііґµ¶·ё№є»јЅѕї" # 0x80 to 0xbf


static func read(bytes: PackedByteArray) -> String:
	bytes = bytes.duplicate()
	for i in bytes.size():
		if bytes[i] == 0: # Godot has no such letter
			bytes[i] = 32
	if not _is_utf8(bytes):
		return clean(_windows(bytes))
	var text := bytes.get_string_from_utf8()
	# Some stations write UTF-8 or Windows-1251 as if it were Latin letters, and then again as UTF-8.
	var strange := 0
	var once := PackedByteArray()
	for letter in text:
		var number := letter.unicode_at(0)
		if number > 255:
			return clean(text)
		strange += int(number >= 0x80)
		once.append(number)
	if strange > 3 and strange * 2 > text.replace(" ", "").length():
		text = once.get_string_from_utf8() if _is_utf8(once) else _windows(once)
	return clean(text)


## One line without signs that cannot be seen or that turn the direction of writing.
static func clean(text: String, most := MOST) -> String:
	var out := ""
	for letter in text.left(most * 4):
		var number := letter.unicode_at(0)
		if number < 32 or number in range(0x7f, 0xa1):
			out += " "
		elif not (number == 0xad or number in range(0x200b, 0x2010) or number in range(0x2028, 0x202f) or number in range(0x2060, 0x2070) or number in range(0xd800, 0xf900) or number in [0xfeff, 0xfffd]):
			out += letter
	while "  " in out:
		out = out.replace("  ", " ")
	return out.strip_edges().left(most)


static func _windows(bytes: PackedByteArray) -> String:
	var text := ""
	for one in bytes:
		text += char(one) if one < 0x80 else UPPER[one - 0x80] if one < 0xc0 else char(0x0410 + one - 0xc0)
	return text


static func _is_utf8(bytes: PackedByteArray) -> bool:
	var i := 0
	while i < bytes.size():
		var one := bytes[i]
		var more := 0 if one < 0x80 else 1 if one >= 0xc2 and one < 0xe0 else 2 if one >= 0xe0 and one < 0xf0 else 3 if one >= 0xf0 and one < 0xf5 else -1
		if more < 0 or i + more >= bytes.size() + int(more == 0):
			return false
		for k in more:
			if bytes[i + k + 1] & 0xc0 != 0x80:
				return false
		if (one == 0xe0 and bytes[i + 1] < 0xa0) or (one == 0xed and bytes[i + 1] > 0x9f) or (one == 0xf0 and bytes[i + 1] < 0x90) or (one == 0xf4 and bytes[i + 1] > 0x8f):
			return false
		i += more + 1
	return true
