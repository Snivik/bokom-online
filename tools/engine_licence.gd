extends SceneTree
## Writes the licence of Godot and everything inside it, which must go with every build.

func _init() -> void:
	var file := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	file.store_string("This game is made with Godot Engine (https://godotengine.org).\n\n" + Engine.get_license_text() + "\n\nGodot contains work by others:\n")
	for part: Dictionary in Engine.get_copyright_info():
		file.store_string("\n%s\n" % part.name)
		for piece: Dictionary in part.parts:
			file.store_string("  (c) %s\n  Licence: %s\n" % ["\n  (c) ".join(piece.copyright), piece.license])
	var texts := Engine.get_license_info()
	for title: String in texts:
		file.store_string("\n--- %s ---\n\n%s\n" % [title, texts[title]])
	quit()
