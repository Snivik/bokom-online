extends SceneTree
## Pretend players for a real server, to see what it can take and how it plays:
##   godot --headless --path game -s res://tests/bots.gd -- --to=127.0.0.1:24640 --bots=8 --seconds=60 --map=cats
## Reports what each of them saw: delay, how old the news is, and how unevenly others move.

const FRAME := 1.0 / 60.0


func _init() -> void:
	var to := ["127.0.0.1", Wire.PORT]
	var many := 8
	var seconds := 30.0
	var map := "cats"
	var way := "UDP"
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--to": to = Lobby.typed(value)
			"--bots": many = int(value)
			"--seconds": seconds = float(value)
			"--map": map = value
			"--way": way = value
	var plan := TownPlan.of(map)
	var start := GameMap.spot(plan.map.data.start.at)
	var bots: Array[Bot] = []
	for i in many:
		var bot := Bot.new(plan, "Bot %d" % (i + 1), start, i * 3 + 1)
		bot.link.call_up(to[0], to[1], way)
		bots.append(bot)
	var at := Time.get_ticks_usec()
	var began := at
	var ages: Array[float] = []
	var warm := false
	while (at - began) / 1e6 < seconds:
		await process_frame
		OS.delay_usec(maxi(int(FRAME * 1e6) - (Time.get_ticks_usec() - at), 0))
		var gone := minf((Time.get_ticks_usec() - at) / 1e6, 0.1)
		at = Time.get_ticks_usec()
		if not warm and (at - began) / 1e6 > 6.0: # count from here on
			warm = true
			for bot in bots:
				bot.steps.clear()
				bot.link.received = 0
				bot.link.sent = 0
		for bot in bots:
			bot.tick(gone)
			if warm:
				for other: Friend in bot.others.values():
					ages.append(other.guess.silent(bot.time.now()))
	var steps: Array[float] = []
	var delay := 0.0
	var inside := 0
	var received := 0.0
	var sent := 0.0
	for bot in bots:
		steps.append_array(bot.steps)
		inside += int(bot.id > 0)
		delay += bot.time.delay / many
		received += bot.link.received / 1024.0 / (seconds - 6.0) / many
		sent += bot.link.sent / 1024.0 / (seconds - 6.0) / many
	steps.sort()
	ages.sort()
	print("BOTS  %d of %d inside by %s, %.0f ms there and back, %.1f KB/s in and %.1f KB/s out each" % [inside, many, bots[0].link.way, delay * 1000.0, received, sent])
	if steps and ages:
		print("BOTS  news of others: usually %.0f ms old, 1 in 100 over %.0f ms" % [ages[ages.size() / 2] * 1000.0, ages[ages.size() * 99 / 100] * 1000.0])
		print("BOTS  others move unevenly by %.3f m a frame usually, 1 in 100 by %.2f m, 1 in 1000 by %.2f m, at worst %.2f m" % [steps[steps.size() / 2], steps[steps.size() * 99 / 100], steps[steps.size() * 999 / 1000], steps[-1]])
	for bot in bots:
		bot.leave()
	quit(0 if inside == many else 1)
