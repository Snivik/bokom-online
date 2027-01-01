extends Check
## Powder thrown up by the car in front: who gets it, how much, and how the
## wipers deal with it.
##   godot --headless --path game -s res://tests/wake_test.gd

const F := 1.0 / 60.0
const GRIPPING := 0.03 # rear_slip of a racer on the straight, and in a slide
const SLIDING := 0.55
const RACE := 22.0 # metres per second


## You behind one car, both at a steady speed, on a straight or a bend.
class Chase:
	var lead: Variant
	var wake := Wake.new()
	var powder := GlassPowder.new()
	var blades := Wipers.new()
	var clock := 10.0
	var gap := 8.0
	var aside := 0.0
	var bend := 0.0 # one over the radius
	var gone := 0.0
	var worst := 0.0 # thickest the view has been
	var sum := 0.0
	var blind := 0.0 # longest time without a view, in seconds
	var _blind := 0.0

	func _init(speed: float, slip: float, wipers: int, ordinary := false) -> void:
		blades.mode = wipers
		if ordinary:
			lead = Traffic.Car.new()
			lead.speed = speed
		else:
			lead = FreeCar.new(null)
			lead.model.speed = speed
			lead.model.wheel_speed = speed
			lead.model.rear_slip = slip
			lead.races = true

	func spot(u: float, d: float) -> Vector2:
		if bend == 0.0:
			return Vector2(d, -u)
		return Vector2(1.0 / bend, 0.0) - Vector2.from_angle(u * bend) * (1.0 / bend - d)

	func drive(seconds: float) -> Chase:
		worst = 0.0
		sum = 0.0
		blind = 0.0
		_blind = 0.0
		var speed: float = lead.model.speed if lead is FreeCar else lead.speed
		for i in int(seconds / F):
			clock += F
			gone += speed * F
			var at := spot(gone, 0.0)
			if lead is FreeCar:
				lead.model.x = at.x
				lead.model.z = at.y
				lead.model.yaw = gone * bend
			else:
				lead.where = at
				lead.yaw = gone * bend
			var mine := spot(gone - gap, aside)
			var me := Transform3D(Basis(Vector3.UP, -(gone - gap) * bend), Vector3(mine.x, 0.0, mine.y))
			blades.tick(F, clock)
			wake.tick(F, [[null, lead]], me, speed)
			powder.tick(F, clock, blades, wake.arriving, wake.side, speed, 0.8)
			var view := powder.in_view()
			worst = maxf(worst, view)
			sum += view * F / seconds
			_blind = _blind + F if view > 0.55 else 0.0
			blind = maxf(blind, _blind)
		return self


func _init() -> void:
	_where()
	_how_much()
	_wipers()
	_holds()
	await _in_the_game()
	done()


func lands(gap: float, aside := 0.0, speed := RACE, slip := GRIPPING, ordinary := false, bend := 0.0) -> float:
	var chase := Chase.new(speed, slip, Wipers.OFF, ordinary)
	chase.gap = gap
	chase.aside = aside
	chase.bend = bend
	return chase.drive(8.0).powder.edge


func _where() -> void:
	var close := lands(8.0)
	check(close > 0.40, "eight metres behind a racer the glass is covered (%.2f)" % close)
	check(lands(8.0, 0.6) > close * 0.6, "half a metre out of line hardly helps")
	var next_to := lands(8.0, 2.4)
	check(next_to < close * 0.25 and lands(8.0, 4.3) < 0.01, "beside the plume little lands (%.2f), a car length away nothing" % next_to)
	var far := [lands(6.0), lands(12.0), lands(20.0), lands(30.0)]
	check(far[0] > far[1] and far[1] > far[2] and far[2] > far[3] and far[3] < 0.05, "less and less from further back: %.2f, %.2f, %.2f and %.2f at 6, 12, 20 and 30 m" % far)
	var turning := lands(12.0, 0.0, RACE, GRIPPING, false, 1.0 / 50.0)
	check(absf(turning - far[1]) < far[1] * 0.15, "the trail follows the road round a bend (%.2f)" % turning)
	var left := Chase.new(RACE, SLIDING, Wipers.OFF)
	left.aside = 1.0
	left.drive(4.0)
	check(left.powder.sides[0] > left.powder.sides[1] * 1.3 and left.powder.sides[0] < left.powder.edge * 0.75, "side windows get less, more on the side of the plume (%.2f and %.2f)" % left.powder.sides)


func _how_much() -> void:
	var close := lands(8.0)
	var slower := lands(8.0, 0.0, 14.0)
	check(close > slower * 1.15 and lands(8.0, 0.0, 2.0) < 0.02, "a faster car throws more (%.2f against %.2f), a crawling one nothing" % [close, slower])
	var straight := Chase.new(RACE, GRIPPING, Wipers.OFF).drive(1.5).powder.edge
	var slide := Chase.new(RACE, SLIDING, Wipers.OFF).drive(1.5).powder.edge
	check(slide > straight * 1.25 and lands(8.0, 0.0, RACE, SLIDING) > close, "a sliding car covers it much faster (%.2f against %.2f)" % [slide, straight])
	var ordinary := lands(8.0, 0.0, RACE, 0.0, true)
	check(ordinary > 0.10 and ordinary < close * 0.8, "ordinary traffic does the same, weaker (%.2f)" % ordinary)


func _wipers() -> void:
	var chase := Chase.new(RACE, GRIPPING, Wipers.SLOW).drive(20.0)
	check(chase.sum < 0.45 and chase.blind < 0.8, "at normal wiper speed there is just about a view: %.2f on average, %.2f at worst, blind for %.1f s" % [chase.sum, chase.worst, chase.blind])
	chase = Chase.new(RACE, SLIDING, Wipers.SLOW).drive(20.0)
	check(chase.sum > 0.45 and chase.blind > 0.4 and chase.blind < 1.5, "behind a slide that is not enough: blind for %.1f s at a time" % chase.blind)
	var fast := Chase.new(RACE, SLIDING, Wipers.FAST).drive(20.0)
	check(fast.worst < 0.60 and fast.powder.edge > fast.worst, "fast wipers beat even a slide (%.2f at worst), only the edges stay white" % fast.worst)
	var pass_over := Chase.new(RACE, SLIDING, Wipers.OFF).drive(8.0)
	var before := pass_over.powder.in_view()
	pass_over.gap = 60.0
	pass_over.blades.mode = Wipers.SLOW
	pass_over.drive(1.6)
	check(before > 0.5 and pass_over.powder.in_view() < before * 0.2, "one stroke takes it off, from %.2f to %.2f" % [before, pass_over.powder.in_view()])
	var back := Chase.new(RACE, SLIDING, Wipers.OFF).drive(8.0)
	back.gap = 30.0
	back.drive(9.0)
	check(back.powder.in_view() < 0.1, "dropping back 30 m clears the glass in 9 s even without wipers (%.2f)" % back.powder.in_view())


## Flat out behind a racer that drives steadily, from 25 m back: the closest one gets, and seconds until one is past it.
func _flat_out(aside: float, races := true) -> Vector2:
	const KMH := 100.0
	var me := OpenField.car_on("packed snow", KMH)
	var chase := Chase.new(KMH / 3.6, 0.05, Wipers.OFF)
	var lead: FreeCar = chase.lead
	lead.races = races
	lead.tread.mix = Vector4(0, 0, 1, 0)
	lead.model.yaw = me.model.yaw
	var at := me.at() + me.forward() * 25.0 - me.right() * aside
	var forward := me.forward()
	var closest := INF
	me.gas = 1.0
	for i in 120 * 12:
		at += forward * lead.model.speed * Sim.TICK
		lead.model.x = at.x
		lead.model.z = at.y
		if i % 2 == 0:
			chase.wake.tick(Sim.TICK * 2.0, [[null, lead]], me.pose(1.0), me.model.speed)
			me.through = chase.wake.holds
		me.tick(Sim.TICK)
		closest = minf(closest, (at - me.at()).dot(forward))
		if closest < 0.0:
			return Vector2(closest, i * Sim.TICK)
	return Vector2(closest, INF)


## A racer's snow holds back whoever sits in it, so that passing takes another lane.
func _holds() -> void:
	var same := _flat_out(0.0)
	var next := _flat_out(3.2)
	check(same.x > 6.0 and same.x < 16.0, "flat out in the snow of a racer at 100 km/h one gets no nearer than %.0f m" % same.x)
	check(next.y < 8.0, "in the next lane one is past it after %.1f s" % next.y)
	var usual := _flat_out(0.0, false)
	check(usual.x < 0.0, "ordinary cars hold nobody back")


## The same in the real game: a race, with you put behind the last car.
func _in_the_game() -> void:
	var game := await open_game()
	game.set_process(false)
	gather(game, "ring")
	for i in int((Race.WAITS + 2.0) / F): # until they drive
		game._step(F, game.NOTHING)
	var lead: FreeCar = (game.online.friends.values()[-1] as Friend).car
	game.player.towed = true
	var got := {}
	for aside: float in [4.5, 0.0]:
		for i in 60 * (7 if got.is_empty() else 3):
			var f := lead.forward()
			game.player.tow(lead.at() - f * 8.0 + lead.right() * aside, f, lead.model.speed, F)
			game._step(F, game.NOTHING)
		got[aside] = game.cabin.powder.edge
	check(got[0.0] > 0.15 and got[0.0] > got[4.5] * 2.0, "in a real race it lands behind a rival (%.2f), not beside one (%.2f)" % [got[0.0], got[4.5]])
	check(is_equal_approx(game.spray.plumes[game.looks[lead]].amount_ratio, Wake.thrown(lead) / Wake.MOST), "and the plume you see is as strong as what lands")
	var weather: GlassWeather = game.cabin.weather
	weather.set_state("clear")
	var before := weather.ice_edge
	var slide := Chase.new(RACE, SLIDING, Wipers.SLOW).drive(2.0)
	for i in int(60.0 / F):
		game.cabin.dust(F, game.clock, slide.wake, RACE)
	var more := weather.ice_edge - before
	check(more > 0.02 and more < 0.20 and weather.ice_wiped == 0.0, "a minute of it adds %.2f ice at the edges and none under the blades" % more)
	await close_game(game)
