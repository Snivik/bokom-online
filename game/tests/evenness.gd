extends Check
## How evenly does the real game run? Lets a computer driver take the wheel on the same stretch every
## time, records it (see night_drive/recorder.gd) and says what came of it. Run it alone:
##   godot --fullscreen --path game --audio-driver Dummy -s res://tests/evenness.gd -- --map=rublevka --from=600 --seconds=30
## --from      metres along the tour of the map
## --join=127.0.0.1   on a server, which must have the same map
## --size=3024x1898   of the window, without a frame round it. Compare only runs whose last line names the same size.
## --rush      a motorcade comes at once, if the map has any
## --free      without v-sync, to see what the computer could do
## --to=file.csv      where the table goes
## --pictures=folder  what it looked like right after the picture blinked, six at most

const WARM := 6.0 # seconds before it counts


## The game takes its own keys for the wheel in every picture, so this puts back what the driver holds.
class Hands:
	extends Rival
	var _holds := [0.0, 0.0, 0.0, false]

	func think(dt: float, others: Array[FreeCar]) -> void:
		car.steer = _holds[0]
		car.gas = _holds[1]
		car.brakes = _holds[2]
		car.handbrake = _holds[3]
		car.analog = true
		super(dt, others)
		_holds = [car.steer, car.gas, car.brakes, car.handbrake]


## Runs the game as if its window were in front, because behind others it does not care how fast it is.
class InFront:
	extends Node
	var game: Node3D

	func _process(delta: float) -> void:
		game._show_music()
		game._keep_up(true)
		game._step(minf(delta, 0.05))


func _init() -> void:
	var map := "rublevka"
	var from := 600.0
	var seconds := 30.0
	var server := ""
	var rush := false
	var free := false
	var to := ""
	var size := Vector2i.ZERO
	var folder := ""
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--map": map = value
			"--from": from = float(value)
			"--seconds": seconds = float(value)
			"--join": server = value
			"--rush": rush = true
			"--free": free = true
			"--size": size = Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1)))
			"--to": to = value
			"--pictures": folder = value
	var game := await open_game(map)
	if size:
		root.mode = Window.MODE_WINDOWED # the project starts in fullscreen, --windowed or not, and there a size does not hold
		await create_timer(1.5).timeout # that takes the system a moment
		root.borderless = true
		root.size = size
		root.position = Vector2i.ZERO
	if free:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if server:
		var where := Lobby.typed(server)
		game.go_online(where[0], where[1])
		for i in 2000:
			if game.online and game.online.inside:
				break
			await process_frame
		check(game.online and game.online.inside, "joined %s" % server)
	else:
		game.play("roam")
	var stops: Array = game.plan.map.data.get("tour", [])
	var route: Track = game.plan.route(stops.map(GameMap.spot), true) if stops else game.plan.route(Capture.TOUR, true, ["Северная улица"])
	game.player.place(route.beside(from, 2.05), route.heading(from), 14.0, route.level(from))
	game.last_position = game.player.pose(1.0).origin
	game.sim.drivers.append(Hands.new(game.player, Rival.plan_line(game.plan, route), 0.8))
	await create_timer(WARM * 0.5).timeout
	if rush:
		for one: Convoy in game.traffic.convoys:
			if not one is Ploughs and not one.running:
				one._wait = 0.0
	await create_timer(WARM * 0.5).timeout
	game.set_process(false)
	var runner := InFront.new()
	runner.game = game
	game.add_child(runner)
	var recorder := Recorder.new(game)
	game.add_child(recorder)
	var until := Time.get_ticks_msec() + minf(seconds, Recorder.KEPT) * 1000.0
	var seen := 0
	while Time.get_ticks_msec() < until:
		await process_frame
		for one in recorder.pictures.slice(-4) if folder and seen < 6 else []:
			if absf(one.blink) > 10.0 and not one.has("shown"):
				one.shown = true
				seen += 1
				root.get_texture().get_image().save_png("%s/blink_%d_%+.0f.png" % [folder, one.at * 1000.0, one.blink])
	var at: Vector2 = game.player.at()
	print("EVEN  %s from %.0f to %.0f m, window %s, %s: %s" % [map, from, route.locate(at).x, DisplayServer.window_get_size(), "with others" if server else "alone", Recorder.in_words(recorder.summary())])
	if to:
		recorder.save(to)
	game.leave_online()
	quit()
