extends StillPicture
## Eight Russian number plates, drawn once and used as a texture.

const SIZE := Vector2i(512, 896)
const TEXTS := [["К 107 ОТ", "77"], ["М 624 ЕХ", "97"], ["А 318 УР", "177"], ["Т 950 КС", "50"], ["Н 471 ВМ", "99"], ["О 263 СА", "150"], ["Е 836 НК", "90"], ["Х 509 РТ", "199"]]


var face := SystemFont.new()


func _init() -> void:
	face.font_names = PackedStringArray(["Arial Narrow", "Arial", "Noto Sans", "DejaVu Sans"])
	face.font_weight = 700


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color(0.86, 0.86, 0.84))
	for i in TEXTS.size():
		var y := i * 112.0
		var ink := Color(0.02, 0.02, 0.02)
		draw_rect(Rect2(5, y + 5, 502, 102), ink, false, 4.0)
		draw_line(Vector2(386, y + 5), Vector2(386, y + 107), ink, 4.0)
		draw_string(face, Vector2(20, y + 88), TEXTS[i][0], HORIZONTAL_ALIGNMENT_CENTER, 358, 88, ink)
		draw_string(face, Vector2(390, y + 64), TEXTS[i][1], HORIZONTAL_ALIGNMENT_CENTER, 114, 58, ink)
		draw_string(face, Vector2(396, y + 98), "RUS", HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)
		for k in 3:
			draw_rect(Rect2(460, y + 78 + k * 7, 36, 7), [Color.WHITE, Color(0.05, 0.15, 0.6), Color(0.75, 0.05, 0.05)][k])
