class_name Bot
extends RefCounted
## A pretend player for tests: joins like a game does and drives along the streets, without
## any picture. Eight of them show what a server can take:
##   godot --headless --path game -s res://tests/bots.gd -- --to=address --bots=8 --seconds=60

var name := ""
var plan: TownPlan
var link := Link.new()
var sim: Sim
var traffic: Traffic
var car: FreeCar
var others := {} # id -> Friend
var racers: SharedRacers
var id := 0
var refused := ""
var welcome := {}
var rooms := [] # as last told
var time := NetClock.new()
var cars := {} # traffic as last told: id -> State
var steps: Array[float] = [] # how far others moved in the picture in one frame, beyond their speed
var hello := {} # what to say differently, for tests
var skipped := 0 # frames without a car though somebody is there
var _tell := 0.0


func _init(on: TownPlan, called: String, start: Vector2, dice := 1) -> void:
	plan = on
	name = called
	traffic = Traffic.new()
	traffic.setup(plan, 1, start, dice)
	traffic.awake = 0
	sim = Sim.new(plan, traffic)
	racers = SharedRacers.new(sim)
	car = FreeCar.new(plan)
	car.becomes(CarKit.numbers(CarKit.heard({}))) # it says nothing about its car, so this is what the others take it for
	sim.cars.append(car)
	var places := [] # where on the streets a car can begin
	for spots: Array in traffic._spots.values():
		places.append_array(spots)
	places.sort_custom(func(a: Array, b: Array) -> bool: return start.distance_squared_to(a[4]) < start.distance_squared_to(b[4]))
	var lane: Array = places[dice % places.size()] # each bot another one
	var track: Track = plan.edges[lane[0]].lanes[lane[1]][lane[2]]
	car.place(track.at(lane[3]), track.heading(lane[3]), 8.0)
	var pilot := Traffic.Car.new()
	pilot.where = car.at()
	pilot.yaw = car.model.yaw
	pilot.cruise = 11.0 + dice % 5
	traffic.join(pilot, lane)
	pilot.speed = 8.0
	sim.autopilot = pilot
	link.opened.connect(func(_who: int) -> void: link.tell(1, Wire.talk(Wire.HELLO, {"protocol": Wire.PROTOCOL, "name": name, "map": plan.map.id, "chart": Wire.chart_of(plan.map), "key": name}.merged(hello, true)), true))
	link.closed.connect(func(_who: int) -> void: id = 0)
	link.message.connect(_heard)


func _add(one: Dictionary) -> void:
	var friend := Friend.new(plan, int(one.id))
	friend.name = one.name
	friend.kind = CarKit.heard(one)
	friend.toy = Trinkets.known(one.get("toy"))
	others[int(one.id)] = friend
	sim.friends.append(friend)
	sim.cars.append(friend.car)


func _heard(_who: int, packet: PackedByteArray) -> void:
	var said := Wire.heard(packet) if packet[0] in [Wire.WELCOME, Wire.REFUSED, Wire.JOINED, Wire.LEFT, Wire.ROOMS, Wire.TOY, Wire.SEAT] else {}
	match packet[0]:
		Wire.WELCOME:
			welcome = said
			id = int(said.id)
			time.first(said.time)
			for one: Dictionary in said.players:
				_add(one)
		Wire.REFUSED:
			refused = said.why
		Wire.JOINED:
			_add(said)
		Wire.LEFT:
			var gone: Friend = others.get(int(said.id))
			others.erase(int(said.id))
			sim.friends.erase(gone)
			sim.cars.erase(gone.car)
		Wire.ROOMS:
			rooms = said.rooms
		Wire.TOY:
			others[int(said.id)].toy = Trinkets.known(said.toy)
		Wire.SEAT:
			others[int(said.id)].kind = CarKit.heard(said)
		Wire.HIT:
			var hit := Wire.read_hit(packet)
			if hit and others.has(hit[0]):
				others[hit[0]].hit_me(hit[1], hit[2], car)
			elif hit:
				racers.hit(hit[0], hit[1], hit[2], car)
		Wire.PONG:
			time.answer(packet)
		Wire.SNOW:
			SharedSnow.hear(sim.snow, packet)
		Wire.WORLD:
			var found := Wire.read_world(packet)
			for s: Wire.State in found[1]:
				if others.has(s.id):
					others[s.id].news(s, time.now())
				elif SharedRacers.is_one(s.id):
					racers.news(s, time.now())
			if found[2] != null:
				cars.clear()
				for s: Wire.State in found[2]:
					cars[s.id] = s


func tick(delta: float) -> void:
	link.poll(delta)
	var question := time.ask(delta) if link.way else PackedByteArray()
	if question:
		link.tell(1, question)
	sim.shared = time.now() - (sim._left + delta)
	racers.sweep(time.now())
	var before := {}
	for one: Friend in others.values():
		if one.is_here():
			before[one] = one.car.pose(sim.between()).origin
	sim.advance(delta)
	for one: Friend in before:
		var went: Vector3 = one.car.pose(sim.between()).origin - before[one]
		steps.append(absf(Vector2(went.x, went.z).length() - one.car.model.speed * delta))
	_tell -= delta
	if id and _tell <= 0.0:
		_tell = maxf(_tell + 1.0 / Online.STATES, 0.0)
		link.tell(1, Wire.state(Friend.state_of(car, sim.shared)))
		for friend: Friend in others.values():
			var dealt := friend.dealt()
			if dealt:
				link.tell(1, Wire.hit(friend.id, dealt[0], dealt[1]), true)


func leave() -> void:
	link.hang_up()
	traffic.free()
