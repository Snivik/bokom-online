class_name RoadKind
extends RefCounted
## What a road looks like across: how wide it is, where its lanes run, how
## slippery and how busy it is. Maps pick from these by name, or bring their own.

const MOST := 16 # the ground shader has the same number

## half: metres from the middle to the snowbank. lanes: metres to the right of the middle, for
## each way; one_way roads list all their lanes once, from left to right.
## bank: height of the snowbanks; spread: how wide they lie, 1 is three metres.
## lamps: metres between lamp posts, 0 for none. town: houses, stops and shops along it.
const STANDARD := {
	"avenue": {"half": 8.6, "lanes": [2.1, 5.8], "grip": 0.82, "wear": 1.15, "bank": 1.0, "pace": 1.25, "lamps": 38.0, "both_sides": true, "town": true},
	"street": {"half": 4.85, "lanes": [2.05], "grip": 0.80, "wear": 1.0, "bank": 1.0, "pace": 1.0, "lamps": 40.0, "town": true},
	"lane": {"half": 3.4, "lanes": [1.5], "grip": 0.77, "wear": 0.72, "bank": 0.75, "pace": 0.8, "lamps": 58.0, "wooden": true, "traffic": false},
	"forest": {"half": 4.4, "lanes": [1.95], "grip": 0.77, "wear": 0.62, "bank": 1.15, "pace": 1.2, "lamps": 0.0},
	"alley": {"half": 3.7, "lanes": [1.7], "grip": 0.76, "wear": 0.70, "bank": 0.45, "pace": 0.6, "lamps": 64.0, "wooden": true, "traffic": false},
	# Of a real city, by lanes. One-way halves of a wide road have a bank of snow between them.
	"boulevard": {"half": 10.4, "lanes": [1.7, 5.0, 8.3], "grip": 0.83, "wear": 1.2, "bank": 1.0, "pace": 1.3, "lamps": 36.0, "both_sides": true, "town": true},
	"main": {"half": 7.4, "lanes": [1.7, 5.0], "grip": 0.82, "wear": 1.12, "bank": 1.0, "pace": 1.15, "lamps": 36.0, "both_sides": true, "town": true},
	"one_way_5": {"half": 8.9, "one_way": true, "lanes": [-6.5, -3.25, 0.0, 3.25, 6.5], "grip": 0.83, "wear": 1.2, "bank": 0.9, "pace": 1.35, "lamps": 36.0, "both_sides": true, "town": true},
	"one_way_4": {"half": 7.3, "one_way": true, "lanes": [-4.9, -1.65, 1.65, 4.9], "grip": 0.83, "wear": 1.2, "bank": 0.9, "pace": 1.3, "lamps": 36.0, "town": true},
	"one_way_3": {"half": 5.7, "one_way": true, "lanes": [-3.25, 0.0, 3.25], "grip": 0.82, "wear": 1.12, "bank": 1.0, "pace": 1.2, "lamps": 36.0, "town": true},
	"one_way_2": {"half": 4.3, "one_way": true, "lanes": [-1.65, 1.65], "grip": 0.81, "wear": 1.05, "bank": 1.0, "pace": 1.05, "lamps": 38.0, "town": true},
	"one_way_1": {"half": 2.9, "one_way": true, "lanes": [0.0], "grip": 0.79, "wear": 0.9, "bank": 0.9, "pace": 0.85, "lamps": 44.0, "town": true},
	"narrow": {"half": 3.4, "lanes": [1.6], "grip": 0.79, "wear": 1.0, "bank": 0.55, "spread": 0.45, "pace": 0.85, "lamps": 38.0, "town": true},
	"yard": {"half": 3.1, "lanes": [1.35], "grip": 0.77, "wear": 0.7, "bank": 0.7, "pace": 0.6, "lamps": 60.0, "traffic": false},
	"court": {"half": 2.7, "lanes": [0.0], "grip": 0.77, "wear": 0.8, "bank": 0.35, "spread": 0.4, "pace": 0.45, "lamps": 0.0, "traffic": false}}

var name: String
var index: int # its place in the map's list, which the ground shader knows it by
var half: float
var lanes: Array # as written above
var ways: Array # metres to the right of the middle: [along the road, against it], from the left lane to the right one
var one_way: bool
var grip: float
var wear: float
var bank: float
var spread: float
var pace: float
var lamps: float
var both_sides: bool
var wooden: bool
var town: bool
var traffic: bool


func _init(called: String, at: int, own := {}) -> void:
	var data: Dictionary = STANDARD.get(called, STANDARD.street).merged(own, true)
	name = called
	index = at
	half = data.half
	lanes = data.lanes
	one_way = data.get("one_way", false)
	ways = [lanes, [] if one_way else lanes]
	grip = data.grip
	wear = data.wear
	bank = data.bank
	spread = data.get("spread", 1.0)
	pace = data.pace
	lamps = data.lamps
	both_sides = data.get("both_sides", false)
	wooden = data.get("wooden", false)
	town = data.get("town", false)
	traffic = data.get("traffic", true)


## How far from the middle its lanes run, for the tyre tracks: at most three.
func track_places() -> Vector3:
	var far := []
	for lane: float in lanes:
		if not absf(lane) in far:
			far.append(absf(lane))
	far.sort()
	return Vector3(far[0], far[1] if far.size() > 1 else 99.0, far[2] if far.size() > 2 else 99.0)
