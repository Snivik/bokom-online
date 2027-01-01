class_name Meet
extends RefCounted
## Lads at the roadside who gather a race. Whoever comes near first leads; others drive up and honk to be in. The leader
## says when it starts, how many laps it has and how many cars. Bots fill the places that nobody takes.
##
## What belongs to a place comes from maps/<id>/meets.json, see docs/map-format.md.

const COMES := 26.0 # metres from the lads: that is near
const GOES := 75.0 # further away than this one is not waiting any more
const LEAST := 4 # cars in a race
const MOST := 8 # cars when the leader wants them; more only if more people come
const LAPS := 5
const APART := 9.0 # metres from car to car where they stand one behind another
const ASIDE := 2.4 # metres from the middle of the road where there is room for two
const RUN_UP := 90.0 # metres before the line of a race from one place to another
const ENDS := 14.0 # metres from the end of its way where such a race ends, so that nobody drives into the snow there

static var _ways := {} # working one out takes a moment, so they are kept

var number := 0 # of the map's list
var about := {} # from that list
var route: Track
var line: Rival.Line # for the bots, once it is worked out
var people: Array = [] # of Room.Player, in the order in which they came: the first one leads
var laps := 1
var cars := LEAST
var goes := false # the leader has said so, but the line for the bots is not there yet
var _maker: LineMaker


func _init(plan: TownPlan, which: int) -> void:
	number = which
	about = plan.map.meets[which]
	route = way_of(plan, about)
	laps = usual_laps()


func usual_laps() -> int:
	return clampi(int(about.get("laps", 1)), 1, LAPS) if route.closed else 1


static func way_of(plan: TownPlan, from: Dictionary) -> Track:
	var key := hash([plan.map.id, from.stops, from.get("start", 0.0), from.get("shut", []), from.get("closed", false)])
	if not _ways.has(key):
		_ways[key] = TownEvent.route_of(plan, from)
	return _ways[key]


## Where the lads stand.
func at() -> Vector2:
	return GameMap.spot(about.at)


## Metres along the way where the line is that everybody starts from.
static func line_at(way: Track) -> float:
	return way.length if way.closed else RUN_UP


## How far one has to drive once across that line.
static func far(way: Track, rounds: int) -> float:
	return way.length * rounds if way.closed else way.length - RUN_UP - ENDS


## Where car number `i` stands at the start, the first one in front: metres along the way, and off its middle.
static func place(way: Track, i: int, in_file: bool) -> Vector2:
	return Vector2(line_at(way) - 9.0 - (APART if in_file else 5.0) * i, 0.0 if in_file else -ASIDE if i % 2 == 0 else ASIDE)


func is_ready() -> bool:
	return line != null


## How much somebody wants the line, see Meets.WORK.
func hurry() -> int:
	return 0 if people.is_empty() else 2 if goes else 1


## Works on the line for the bots, a little at a time.
func prepare(plan: TownPlan, ground: Snow, work: int) -> void:
	if not _maker:
		_maker = LineMaker.new(plan, route)
		_maker.ground = ground
	elif _maker.work(work):
		line = _maker.made
		_maker = null


## For everybody on the map.
func told(races: bool) -> Dictionary:
	return {"i": number, "in": people.map(func(one: Room.Player) -> int: return one.id), "laps": laps, "cars": cars, "goes": goes, "runs": races}


func has(player: Room.Player) -> bool:
	return player in people


func remove(player: Room.Player) -> void:
	people.erase(player)
	if people.is_empty():
		tidy()


## As it is when nobody is there.
func tidy() -> void:
	people.clear()
	laps = usual_laps()
	cars = LEAST
	goes = false
