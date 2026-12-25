extends Control
## Old car stereo with a green fluorescent display.

const GLOW := Color(0.25, 1.0, 0.72)
var clock := 0.0
var face := SystemFont.new()
var title := "НОЧНОЕ РАДИО  104.2 FM   ·   ЗА ОКНОМ −14°   ·   "


func _init() -> void:
	face.font_names = PackedStringArray(["Menlo", "Consolas", "DejaVu Sans Mono", "Courier New"])
	face.font_weight = 700


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.004, 0.008, 0.007))
	var shift := int(clock * 2.5) % title.length()
	var text := (title.substr(shift) + title).substr(0, 15)
	draw_string(face, Vector2(22, 84), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 50, GLOW)
	for i in 26:
		var level := absf(sin(clock * (2.1 + i * 0.37) + i * 1.9) * sin(clock * 1.3 + i * 0.7))
		for k in int(1 + level * 5.0):
			draw_rect(Rect2(24 + i * 18, 172 - k * 11, 13, 7), GLOW * Color(1, 1, 1, 0.85))
