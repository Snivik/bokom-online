class_name OpenField
## Four kilometres of empty ground with one surface everywhere, to try a car on: no ruts, no hills,
## and the snowbanks far away. For tests and for tuning.

const ONES := {"asphalt": Vector3(0, 0, 0), "packed snow": Vector3(0.05, 0.75, 0.05), "loose snow": Vector3(0.8, 0.1, 0), "ice": Vector3(0, 0.1, 1.0)} # loose, packed and ice, as in Snow

static var numbers := {} # of the car to try, see CarKit.numbers
static var _plan: TownPlan


static func plan() -> TownPlan:
	if not _plan:
		var map := GameMap.new()
		map.id = "field"
		map.data = {"size": [4096, 640], "roads": [], "lots": [{"at": [0, 0], "half": [2010, 290], "round": 8}]}
		_plan = TownPlan.new(map)
	return _plan


## A car that stands or rolls on one of ONES, heading for the far end.
static func car_on(surface: String, kmh := 0.0, from := Vector2(-1950, 0)) -> FreeCar:
	var car := FreeCar.new(plan())
	car.becomes(numbers)
	car.place(from, Vector2.RIGHT, kmh / 3.6)
	car.tread.under.fill(ONES[surface])
	car.tread._weigh()
	return car
