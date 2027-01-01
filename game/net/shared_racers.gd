class_name SharedRacers
extends RefCounted
## The street racers in a game with others. The server drives them, so everybody chases the same ones; here
## each is like the car of a friend: carried on between two messages, and to be bumped into.

const FIRST := 200 # their numbers on the wire begin here; players have those below
const BOTS := 210 # and from here on are those who only drive in a race, see Meets. For everybody else they are like friends
const GONE := 1.5 # seconds without a word about one

var out := {} # number in the cast -> Friend
var plan: TownPlan
var sim: Sim


func _init(on: Sim) -> void:
	sim = on
	plan = sim.plan


static func is_one(id: int) -> bool:
	return id >= FIRST and id < FIRST + Racer.CAST.size()


func news(s: Wire.State, now: float) -> void:
	var who := s.id - FIRST
	if not out.has(who):
		var one := Friend.new(plan, s.id)
		one.car.races = true
		out[who] = one
		sim.friends.append(one)
		sim.cars.append(one.car)
	out[who].news(s, now)


func hit(id: int, impulse: Vector2, spin: float, me: FreeCar) -> void:
	if out.has(id - FIRST):
		out[id - FIRST].hit_me(impulse, spin, me)


func sweep(now: float) -> void:
	for who: int in out.keys():
		if out[who].guess.silent(now) > GONE:
			_remove(who)


func leave() -> void:
	for who: int in out.keys():
		_remove(who)


func _remove(who: int) -> void:
	sim.friends.erase(out[who])
	sim.cars.erase(out[who].car)
	out.erase(who)
