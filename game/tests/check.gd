class_name Check
extends SceneTree
## Shared by the tests: counts failures and ends with the right exit code.

var failed := 0


func check(ok: bool, what: String) -> void:
	failed += int(not ok)
	print("%s  %s" % ["PASS" if ok else "FAIL", what])


func done() -> void:
	print("%d failed" % failed)
	quit(1 if failed else 0)


## The real game without a window, built and waiting at the menu.
func open_game(on := GameMap.DEFAULT) -> Node3D:
	var game: Node3D = (load("res://night_drive/night_drive.tscn") as PackedScene).instantiate()
	game.records = Records.new("user://records_test.cfg") # never touch the player's own
	game.map_id = on
	root.add_child(game)
	for i in 2000:
		if game.ready_to_play:
			break
		await process_frame
	return game


func close_game(game: Node3D) -> void:
	game.queue_free()
	await process_frame
	await process_frame
