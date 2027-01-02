class_name SharedTraffic
extends RefCounted
## The cars of the traffic in a game with others. The server drives them, so everybody
## meets the same ones; here they are only carried on between two messages. Hit one, and
## it slides away at once here, and a moment later on the server too.

var traffic: Traffic
var sim: Sim
var _guesses := {} # place in traffic.cars -> Guess
var _ids := {} # place in traffic.cars -> the server's number for the car
var _left := {} # place -> [where, velocity, spin] after the last step


func _init(of: Traffic, on: Sim) -> void:
	traffic = of
	sim = on
	traffic.clear()
	traffic.awake = traffic.cars.size()
	traffic.shared = self


func leave() -> void:
	traffic.shared = null
	traffic.clear()


## All cars around me, as the server has them.
func news(cars: Array[Wire.State], now: float) -> void:
	var here := {}
	for s in cars:
		var place := s.id % traffic.cars.size()
		here[place] = true
		if _ids.get(place, -1) != s.id:
			_ids[place] = s.id
			_guesses[place] = Guess.new()
		else:
			_notice_knocks(place)
		var guess: Guess = _guesses[place]
		guess.news(s, now)
		var car := traffic.cars[place]
		car.loose = s.loose
		car.braking = s.braking
		car.honks = 0.2 if s.signals & FreeCar.HORN else 0.0
		car.mood = s.signals >> 1
		if guess.jumped:
			car.out = true
			car.level = clampi(s.level, 0, traffic.plan.lower.size())
			car.high = traffic.plan.height(s.at, car.level)
			car.ahead = 0.0
			_take(place)
	for place: int in _guesses.keys():
		if not here.has(place):
			_guesses.erase(place)
			_ids.erase(place)
			traffic._send_away(traffic.cars[place])


func _take(place: int) -> void:
	var car := traffic.cars[place]
	var guess: Guess = _guesses[place]
	car.where = guess.at
	car.yaw = guess.yaw
	car.velocity = guess.velocity
	car.yaw_rate = guess.turning
	car.speed = guess.velocity.length()
	_left[place] = [car.where, car.velocity, car.yaw_rate]


func _notice_knocks(place: int) -> void:
	var car := traffic.cars[place]
	var was: Array = _left[place]
	if car.where != was[0] or car.velocity != was[1] or car.yaw_rate != was[2]:
		(_guesses[place] as Guess).knocked(car.where - (was[0] as Vector2), car.velocity, car.yaw_rate)


func step(dt: float, others: Array) -> void:
	for place: int in _guesses:
		_notice_knocks(place)
		var guess: Guess = _guesses[place]
		guess.jumped = false
		guess.step(dt, sim.shared)
		_take(place)
		var car := traffic.cars[place]
		car.rolled += car.speed * dt
		car.blink += dt
		traffic.splash(car)
		traffic._climb(car)
		if traffic.snow:
			traffic.mark(car)
		for other: FreeCar in others:
			if not other.mirrored and car.where.distance_squared_to(other.at()) < 100.0 and absf(car.high - other.high) < 2.5:
				Bump.touch(car, other)
