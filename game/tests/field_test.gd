extends Check
## Does a race stay a race in the traffic? One person who is driven by a script, and bots, on the route of a gathering,
## with the same server code, streets and cars as in the game. Says how each bot did, and why it stood.
##   godot --headless --path game -s res://tests/field_test.gd -- cats ring [weak|average|good|ace] [cars=4] [dice=1] [busy=1.0] [json] [tell]

const FRAME := 1.0 / 60.0
const STANDS := 1.0 # metres per second: slower than this is standing
const LONG := 5.0 # seconds of it that count as stuck
const GETS_STUCK := 1.5 # seconds: who stands for longer has to get out of something
const COMPANY := 100.0 # metres ahead or behind along the way in which somebody is company
const CLOSE := 5.0 # seconds ahead or behind in which it is a fight
const KNOCK := 3.0 # metres per second
const ASTRAY := 20.0 # seconds without getting any further
const MARKS := 5.0 # metres of the way for which everybody's time is kept

class Silent extends Link:
	func tell(_who: int, _packet: PackedByteArray, _sure := false) -> void:
		pass


## How one car of the race is doing.
class Tally:
	var entry: Race.Entry
	var stood := 0.0
	var why := {} # what it stood for -> seconds
	var stuck := 0 # times that it stood for LONG
	var longest := 0.0
	var knocks := 0
	var put := 0 # times set down somewhere else, and how often near the person
	var put_seen := 0
	var snow := 0.0
	var parts := {} # what those stops were made of -> seconds
	var _parts := {} # of this one
	var frees := [] # seconds from each stop of more than GETS_STUCK to driving on
	var ploughs := 0 # knocks with one
	var passed := PackedFloat32Array() # when it came by each mark
	var _far := 0.0 # the most that it had driven, and when
	var _far_at := 0.0
	var _stops := -1.0 # when it came to a stop, and where
	var _stops_at := 0.0
	var _off := false
	var long := PackedStringArray() # of this stop
	var trace := PackedStringArray() # of the last seconds
	var _now := 0.0
	var _calm := 9.0
	var _was := Vector2.INF


var room: Room
var me: Room.Player
var who: RacingPerson
var named := "average"
var now := 1.0
var tells := false
var _ticks := 0


func _init() -> void:
	var wanted := Array(OS.get_cmdline_user_args())
	var said := {"cars": 4.0, "dice": 1.0, "busy": 1.0}
	for one: String in wanted:
		if "=" in one:
			said[one.get_slice("=", 0)] = float(one.get_slice("=", 1))
	named = wanted[2] if wanted.size() > 2 and RacingPerson.DRIVERS.has(wanted[2]) else "average"
	tells = "tell" in wanted
	_run(wanted[0], wanted[1], said, "json" in wanted)
	done()


func _run(map: String, which: String, said: Dictionary, json: bool) -> void:
	seed(int(said.dice))
	var plan := TownPlan.of(map)
	plan.map.data.busy = roundi(plan.map.busy() * said.busy)
	if said.has("more"):
		plan.map.data.busy_highways = roundi(plan.map.busy() * said.more)
	room = Room.new(plan, Silent.new(), 1, int(said.dice)) # one person needs the streets of one
	root.add_child(room)
	var i := plan.map.meets.find_custom(func(one: Dictionary) -> bool: return one.id == which)
	var meet := room.meets.all[i]
	_enter(meet)
	_tick(1.0)
	meet.cars = int(said.cars)
	meet.goes = true
	while room.meets.races.is_empty():
		_tick(FRAME)
	var race := room.meets.races[0]
	var maker := LineMaker.new(plan, meet.route, 0.1) # people keep to their side
	maker.ground = room.sim.snow
	while not maker.work(1000000):
		pass
	while not race._placed:
		_tick(FRAME)
	var mine: Race.Entry = race.drivers.filter(func(one: Race.Entry) -> bool: return one.player != null)[0]
	var slot := race.drivers.find(mine)
	var spot := Meet.place(meet.route, slot, meet.about.get("file", false))
	me.friend.car.place(meet.route.beside(spot.x, spot.y), meet.route.heading(spot.x), 0.0, meet.route.level(spot.x))
	me.friend.car.held = true
	who = RacingPerson.new(me.friend.car, room.sim, room.traffic, maker.made, named, int(said.dice))
	while now < race.starts:
		_tick(FRAME)
	me.friend.car.held = false
	var all: Array[Tally] = []
	for one in race.drivers:
		var t := Tally.new()
		t.entry = one
		all.append(t)
	var company := 0.0
	var alone := 0.0
	var fight := 0.0
	var leads := 0.0
	var spread := [] # metres between the first and the last of all, every ten seconds
	var nearest_sum := 0.0
	var due := 0.0
	var think := 0
	var steps := 0
	var limit := Meet.far(meet.route, race.laps) / 5.0 + 120.0
	while not race.over and now - race.starts < limit:
		var from := Time.get_ticks_usec()
		_tick(FRAME)
		think += Time.get_ticks_usec() - from
		steps += 1
		var clock := now - race.starts
		for t in all:
			_look(t, clock)
		if clock > 20.0 and mine.took == INF:
			var near := INF
			for one in race.drivers:
				if one != mine and one.took == INF:
					near = minf(near, absf(one.progress.distance() - mine.progress.distance()))
			if near < COMPANY:
				company += FRAME
			else:
				alone += FRAME
			fight += FRAME * float(all.any(func(t: Tally) -> bool: return t.entry != mine and t.entry.took == INF and _gap(t, all[slot], clock) < CLOSE))
			leads += FRAME * float(race.order()[0] == mine)
			nearest_sum += minf(near, 1000.0) * FRAME
			due -= FRAME
			if due < 0.0:
				due = 10.0
				var far := race.drivers.filter(func(one: Race.Entry) -> bool: return one.took == INF).map(func(one: Race.Entry) -> float: return one.progress.distance())
				if far:
					spread.append(far.max() - far.min())
	var long := Meet.far(meet.route, race.laps)
	var bots := all.filter(func(t: Tally) -> bool: return t.entry.rival != null)
	var rows := []
	for t: Tally in all:
		rows.append({"bot": t.entry.rival != null, "skill": t.entry.rival.skill if t.entry.rival else 0.0, "took": t.entry.took if t.entry.took < INF else -1.0, "left": maxf(long - race.driven(t.entry), 0.0), "stood": t.stood, "why": t.why, "stuck": t.stuck, "longest": t.longest, "knocks": t.knocks, "put": t.put, "put_seen": t.put_seen, "snow": t.snow, "parts": t.parts, "off": t.entry.progress.off, "frees": t.frees + ([now - race.starts - t._stops] if t._stops >= 0.0 and now - race.starts - t._stops > GETS_STUCK and t.entry.took == INF else []), "ploughs": t.ploughs})
	var found := {"map": map, "meet": which, "how": named, "dice": int(said.dice), "busy": said.busy, "km": long / 1000.0, "took": mine.took if mine.took < INF else -1.0, "lost": who.hands.lost, "place": race.order().find(mine) + 1, "fight": fight / maxf(company + alone, 0.1), "leads": leads / maxf(company + alone, 0.1), "company": company / maxf(company + alone, 0.1), "nearest": nearest_sum / maxf(company + alone, 0.1), "spread": spread, "us": think / maxi(steps, 1), "rows": rows}
	if json:
		print("JSON ", JSON.stringify(found))
	for row: Dictionary in rows:
		print("  %s took %4.0f  %5.0f m to go  stood %3.0f s (%d x, longest %.0f) %s  %d knocks  put back %d, %d in sight  %.0f s in snow" % ["bot %.2f" % row.skill if row.bot else "person  ", row.took, row.left, row.stood, row.stuck, row.longest, row.why, row.knocks, row.put, row.put_seen, row.snow])
	if tells:
		print("  person: ", who.lost)
	var ended := bots.filter(func(t: Tally) -> bool: return t.entry.took < INF or long - race.driven(t.entry) < long * 0.1).size()
	check(ended * 4 >= bots.size() * 3, "%s %s, %s: %d of %d bots finish" % [map, which, named, ended, bots.size()])
	var stood: float = bots.reduce(func(sum: float, t: Tally) -> float: return sum + t.stood, 0.0) / maxf(bots.size(), 1.0)
	check(stood < 0.12 * (now - race.starts), "a bot stands for %.0f of %.0f s" % [stood, now - race.starts])
	check(found.fight > 0.5, "the person has somebody within %.0f s for %.0f%% of the way, and comes in as number %d" % [CLOSE, found.fight * 100.0, found.place])
	room.queue_free()


## Seconds between two of them: how long ago one was where the other is now.
func _gap(a: Tally, b: Tally, clock: float) -> float:
	var behind := a if a.entry.progress.distance() < b.entry.progress.distance() else b
	var ahead := b if behind == a else a
	var mark := behind.passed.size() - 1
	return clock - ahead.passed[mark] if mark >= 0 and mark < ahead.passed.size() else 0.0


func _enter(meet: Meet) -> void:
	me = Room.Player.new()
	me.id = 1
	me.line = 101
	me.name = "Person"
	me.friend = Friend.new(room.plan, 1)
	room.enter(me, {})
	room.sim.friends.clear() # drives right here, with everybody else: no line in between
	var car := me.friend.car
	car.mirrored = false
	car.becomes(CarKit.numbers("ore"))
	car.place(meet.at() + Vector2(6, 0), Vector2.UP)
	me.friend.guess.last = Friend.state_of(car, now) # is here
	room.traffic.watchers = [[car.at(), car.forward()]]
	room.traffic.arrive(car.at())


func _tick(seconds: float) -> void:
	for i in roundi(seconds / FRAME):
		now += FRAME
		_ticks += 1
		if who and not me.friend.car.held:
			who.drive()
		room.tick(FRAME, now)


func _look(t: Tally, clock: float) -> void:
	var car := t.entry.car
	var at := car.at()
	if t._was != Vector2.INF and at.distance_to(t._was) > 3.0:
		t.put += 1
		t.put_seen += int(room.traffic._is_seen_by_any(at, me.friend.car.at()) or room.traffic._is_seen_by_any(t._was, me.friend.car.at()))
	t._was = at
	t._calm += FRAME
	if car.hit > KNOCK:
		if t._calm > 2.0:
			t.knocks += 1
			if tells and t.entry.rival:
				_tell_knock(t, clock, car.hit)
			t.ploughs += int(room.traffic.near(at, 9.0).any(func(other: Traffic.Car) -> bool: return other.blade > 0.0))
		t._calm = 0.0
	if tells and t.entry.rival and t.entry.progress.off != t._off:
		t._off = t.entry.progress.off
		print("%.0f s: %s is %s the way at %.0f m, %s, line at %.0f, edge %.1f" % [clock, t.entry.name, "off" if t._off else "back on", t.entry.progress.distance(), at.round(), t.entry.rival.u, car.edge])
	if tells and t.entry.rival and _ticks % 15 == 0:
		_note(t, clock)
	car.hit = 0.0
	if t.entry.took < INF or clock < 5.0:
		return
	var far := t.entry.progress.distance()
	if far > t._far + 15.0:
		t._far = far
		t._far_at = clock
	elif tells and t.entry.rival and clock - t._far_at > ASTRAY and fmod(clock - t._far_at, 5.0) < FRAME:
		print("%.0f s: %s gets nowhere for %.0f s: %.0f m driven, line at %.0f, %s off the way %s, at %s, across %.1f aside %.1f wants %s, %.0f m/s, lost %.1f, laps %d" % [clock, t.entry.name, clock - t._far_at, far, t.entry.rival.u, "is" if t.entry.progress.off else "not", t.entry.progress.u, at.round(), t.entry.rival._across, t.entry.rival.aside, t.entry.rival._seen, car.model.speed, t.entry.rival.lost_for, t.entry.rival.laps])
	while t.passed.size() * MARKS <= far:
		t.passed.append(clock)
	if t._stops < 0.0 and car.model.speed < STANDS:
		t._stops = clock
		t._stops_at = far
		t._parts = {}
	elif t._stops >= 0.0 and car.model.speed > 4.0 and (far > t._stops_at + 8.0 or clock - t._stops < GETS_STUCK):
		if clock - t._stops > GETS_STUCK:
			t.frees.append(snappedf(clock - t._stops, 0.1))
			for part: String in t._parts:
				t.parts[part] = snappedf(t.parts.get(part, 0.0) + t._parts[part], 0.01)
			if tells and clock - t._stops > 9.0 and t.entry.rival:
				print("%.0f s: FREE %s after %.0f s at %s" % [clock, t.entry.name, clock - t._stops, at.round()])
				print("\n".join(t.long))
		t._stops = -1.0
	t.snow += FRAME * float(car.bank.held)
	if t._stops >= 0.0 and t.entry.rival:
		var part := _part(t)
		t._parts[part] = t._parts.get(part, 0.0) + FRAME
	if car.model.speed > STANDS:
		t._now = 0.0
		return
	t._now += FRAME
	t.stood += FRAME
	t.longest = maxf(t.longest, t._now)
	if t._now >= LONG and t._now - FRAME < LONG:
		t.stuck += 1
		if tells:
			_tell(t, clock)
	var cause := _cause(t)
	t.why[cause] = snappedf(t.why.get(cause, 0.0) + FRAME, 0.01)


## What it is doing about it.
func _part(t: Tally) -> String:
	var car := t.entry.car
	var exit: WayOut = (t.entry.rival as RaceBot).exit
	if car.bank.held:
		return "rocks"
	if car.wait > 0.0:
		return "set down"
	if exit.busy:
		return "backs" if exit._back > 0.0 else "shut in" if exit._shut else "drives out"
	if car.model.speed > 1.5:
		return "drives"
	return "waits for " + _cause(t) if exit.tries == 0 else "between tries"


func _cause(t: Tally) -> String:
	var car := t.entry.car
	if car.bank.held:
		return "snow"
	if car.wait > 0.0:
		return "set down"
	var found := "nothing"
	var least := 9.0
	for other in room.traffic.near(car.at(), 14.0):
		var away := car.at().distance_to(other.where) - other.half.x
		if (other.where - car.at()).dot(car.forward()) > -1.0 and away < least:
			least = away
			found = "knocked" if other.loose else "facing" if other.forward().dot(car.forward()) < -0.5 else "across" if other.forward().dot(car.forward()) < 0.5 else "queue" if other.speed < 1.0 else "slow"
	for other in room.sim.cars:
		var away := car.at().distance_to(other.at()) - 2.1
		if other != car and (other.at() - car.at()).dot(car.forward()) > -1.0 and away < least:
			least = away
			found = "person" if other == me.friend.car else "bot"
	return found


func _tell(t: Tally, clock: float) -> void:
	var car := t.entry.car
	var r: Rival = t.entry.rival
	print("%.0f s: %s stands at %.0f m (%s) for %s, edge %.1f, %.0f m from the person" % [clock, t.entry.name, t.entry.progress.distance(), car.at().round(), _cause(t), car.edge, car.at().distance_to(me.friend.car.at())])
	if r:
		print("    aside %.1f across %.1f wants %s heart %.1f tries %d since %.1f%s lost %.1f" % [r.aside, r._across, r._seen, r.heart, r.exit.tries, r.exit.since, " busy" if r.exit.busy else "", r.lost_for])
	for other in room.traffic.near(car.at(), 22.0):
		var to := other.where - car.at()
		print("    %s %.1f ahead %.1f right, turned %.0f, %.1f m/s%s, waited %.0f" % [other.kind, to.dot(car.forward()), to.dot(car.right()), rad_to_deg(car.forward().angle_to(other.forward())), other.speed, " loose" if other.loose else "", other.waited])
	for other in room.sim.cars:
		var to := other.at() - car.at()
		if other != car and to.length() < 22.0:
			print("    %s %.1f ahead %.1f right, turned %.0f, %.1f m/s" % ["PERSON" if other == me.friend.car else "racer", to.dot(car.forward()), to.dot(car.right()), rad_to_deg(car.forward().angle_to(other.forward())), other.model.speed])


func _note(t: Tally, clock: float) -> void:
	var car := t.entry.car
	var r: RaceBot = t.entry.rival
	var said := "      %.2f: %.0f m/s aside %.1f across %.1f seen (%.1f, %.0f) gas %.1f brakes %.1f%s" % [clock, car.model.speed, r.aside, r._across, r._seen.x, r._seen.y, car.gas, car.brakes, " out" if r.exit.busy else ""]
	var near := room.traffic.near(car.at(), 70.0)
	near.sort_custom(func(a: Traffic.Car, b: Traffic.Car) -> bool: return a.where.distance_squared_to(car.at()) < b.where.distance_squared_to(car.at()))
	for other in near.slice(0, 5):
		var spot := r.line.line.locate(other.where, r.u + (other.where - car.at()).dot(car.forward()), 40.0)
		said += " | %s%s %.0f/%.1f %.0f" % [other.kind, "!" if other.loose else "", r._on(spot.x), spot.y, other.velocity.dot(r.line.line.heading(spot.x))]
	t.trace.append(said)
	if _ticks % 60 == 0:
		if t._stops < 0.0:
			t.long.clear()
		t.long.append(said + " yaw off %.0f edge %.1f%s%s tries %d since %.1f" % [rad_to_deg(car.forward().angle_to(r.line.line.heading(r.u))), car.edge, " HELD" if car.bank.held else "", " wait" if car.wait > 0.0 else "", r.exit.tries, r.exit.since])
	if t.trace.size() > 14:
		t.trace.remove_at(0)


## What it knocked into, and how.
func _tell_knock(t: Tally, clock: float, hard: float) -> void:
	var car := t.entry.car
	var least := INF
	var said := "snow or a wall"
	for other in room.traffic.near(car.at(), 12.0):
		var far := other.where.distance_to(car.at()) - other.half.x
		if far < least and far < 5.0:
			least = far
			said = "%s%s turned %.0f at %.0f m/s, %.1f ahead %.1f right" % [other.kind, " loose" if other.loose else "", rad_to_deg(car.forward().angle_to(other.forward())), other.velocity.length(), (other.where - car.at()).dot(car.forward()), (other.where - car.at()).dot(car.right())]
	for other in room.sim.cars:
		if other != car and other.at().distance_to(car.at()) - 2.1 < least and other.at().distance_to(car.at()) < 5.0:
			least = other.at().distance_to(car.at()) - 2.1
			said = "%s at %.0f m/s, %.1f ahead %.1f right" % ["PERSON" if other == me.friend.car else "racer", other.model.speed, (other.at() - car.at()).dot(car.forward()), (other.at() - car.at()).dot(car.right())]
	var r: RaceBot = t.entry.rival
	print("%.0f s:%s KNOCK %.0f m/s for %s at %.0f m/s with %s; aside %.1f across %.1f seen %s heart %.1f edge %.1f" % [clock, " PLOUGHS" if room.traffic.near(car.at(), 9.0).any(func(other: Traffic.Car) -> bool: return other.blade > 0.0) else "", hard, t.entry.name, car.model.speed, said, r.aside, r._across, r._seen, r.heart, car.edge])
	if hard > 7.0:
		print("\n".join(t.trace))
