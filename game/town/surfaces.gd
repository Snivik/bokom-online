class_name Surfaces
## THE table of what the ground does to a car, by what lies on it. Tune the driving here.
##
## Every row holds four numbers, one for each surface, in this order:
##   x: bare asphalt   y: loose snow   z: packed snow   w: ice
## A wheel stands on a mixture of the four (see `mix_of`), and gets that mixture of each row.

#                      asphalt loose  packed ice
const GRIP := Vector4(1.02, 0.76, 0.87, 0.56) # of a tyre; Bokom's snowy roads had 0.76 to 0.83
const STEERS := Vector4(1.00, 0.88, 0.99, 0.94) # share of it left to the front wheels: less makes the nose swing wide
const DRAG := Vector4(0.0, 480.0, 25.0, 0.0) # newtons that each wheel is held back with at 12 m/s, more when faster
const FLOAT := Vector4(0.0, 1.0, 0.12, 0.0) # how much the car wanders by itself
const SPRAY := Vector4(0.35, 2.2, 0.85, 0.15) # snow in the air behind the wheels, about 1 on a usual packed road

# What one hears of the tyres, see CabinSound.
const RUMBLE := Vector4(1.0, 0.45, 0.80, 0.15) # the road itself
const SWISH := Vector4(1.0, 0.0, 0.12, 0.03) # water under the tyres
const CRUNCH := Vector4(0.0, 1.0, 0.40, 0.03) # rolling through snow
const SCRUB := Vector4(0.15, 1.0, 0.85, 0.12) # sliding over it
const SQUEAL := Vector4(1.0, 0.0, 0.0, 0.0) # sliding on asphalt

# Tracks pressed into snow. Heights are metres at full depth.
const LOOSE_DEEP := 0.20
const PACKED_DEEP := 0.04
const RUT := 7500.0 # newtons to the side for each wheel on a slope of 1 beside a track: how firmly it guides
const KICK := 26.0 # newton seconds for each centimetre a wheel climbs out of a track, to the side
const WANDER := 330.0 # newtons


## How much of each surface a wheel stands on, where `snow` is loose, packed and ice, each 0 to 1.
static func mix_of(snow: Vector3) -> Vector4:
	var ice := snow.z
	var loose := (1.0 - ice) * smoothstep(0.06, 0.42, snow.x)
	var packed := (1.0 - ice - loose) * smoothstep(0.04, 0.34, snow.y)
	return Vector4(1.0 - ice - loose - packed, loose, packed, ice)


## How high the snow lies under a wheel, metres: loose snow gives way to more than half.
static func height_of(snow: Vector3) -> float:
	return snow.x * LOOSE_DEEP * 0.4 + snow.y * PACKED_DEEP
