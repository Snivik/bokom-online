class_name KitEscort
extends KitVehicles
## The cars of the government road: the motorcade with its flashing lamps, and the
## expensive ones that stand before the luxury village. Generic shapes without badges.
## Built, painted, parked and driven like KitVehicles, whose code does most of the
## work, so -Z is forward for parked() and moving(). Only put() follows the kits of
## this map and looks along +Z.
##
##   moving(kind, {"flash": true})            a car for the traffic; flashes by itself
##   EscortLook.new(escort, parent, kind, plate, beam_pattern)   the same with its light, a CarLook
##   KitEscort.clock = seconds                once a frame: makes everybody see the same flashes

const MOTORCADE := ["patrol_saloon", "long_saloon", "long_saloon", "box_offroader", "box_offroader", "patrol_suv"]
const FLASHING := ["patrol_saloon", "patrol_suv"] # these flash unless told not to
const BEATS := 2.0 # double flashes a second on each side

## As KitVehicles.SIZES. `height` is without the lamps on the roof, which `flash_top` has.
const CARS := {
	"long_saloon": {"length": 6.62, "width": 2.02, "height": 1.70, "wheelbase": 4.30, "wheel": 0.390, "tyre": 0.26, "front_axle": -2.30, "head": Vector3(0.77, 0.80, -3.26), "tail": Vector3(0.80, 0.90, 3.28)},
	"big_saloon": {"length": 5.30, "width": 1.92, "height": 1.50, "wheelbase": 3.15, "wheel": 0.360, "tyre": 0.25, "front_axle": -1.72, "head": Vector3(0.72, 0.70, -2.50), "tail": Vector3(0.70, 0.88, 2.54)},
	"box_offroader": {"length": 4.80, "width": 1.95, "height": 1.97, "wheelbase": 2.88, "wheel": 0.405, "tyre": 0.28, "front_axle": -1.42, "head": Vector3(0.655, 0.925, -2.26), "tail": Vector3(0.72, 0.66, 2.24)},
	"big_suv": {"length": 5.32, "width": 2.05, "height": 1.90, "wheelbase": 3.06, "wheel": 0.415, "tyre": 0.28, "front_axle": -1.70, "head": Vector3(0.80, 1.00, -2.56), "tail": Vector3(0.88, 1.10, 2.58)},
	"escort_van": {"length": 5.22, "width": 2.00, "height": 2.30, "wheelbase": 3.32, "wheel": 0.360, "tyre": 0.24, "front_axle": -1.70, "head": Vector3(0.76, 0.86, -2.48), "tail": Vector3(0.88, 1.12, 2.58)},
	"patrol_saloon": {"length": 4.84, "width": 1.84, "height": 1.46, "wheelbase": 2.82, "wheel": 0.330, "tyre": 0.21, "front_axle": -1.49, "head": Vector3(0.68, 0.68, -2.31), "tail": Vector3(0.70, 0.86, 2.32)},
	"patrol_suv": {"length": 4.90, "width": 1.96, "height": 1.84, "wheelbase": 2.84, "wheel": 0.385, "tyre": 0.25, "front_axle": -1.50, "head": Vector3(0.74, 0.96, -2.34), "tail": Vector3(0.82, 1.08, 2.36)},
	"low_coupe": {"length": 4.55, "width": 1.97, "height": 1.22, "wheelbase": 2.66, "wheel": 0.350, "tyre": 0.29, "front_axle": -1.36, "head": Vector3(0.70, 0.58, -2.08), "tail": Vector3(0.66, 0.80, 2.20)},
	"estate_dark": {"length": 4.95, "width": 1.90, "height": 1.47, "wheelbase": 2.93, "wheel": 0.350, "tyre": 0.24, "front_axle": -1.55, "head": Vector3(0.70, 0.67, -2.35), "tail": Vector3(0.74, 0.86, 2.40)},
}

const UPRIGHT := [Vector2(0.0, 0.05), Vector2(0.10, 0.012), Vector2(0.30, 0.0), Vector2(0.86, 0.0), Vector2(1.0, 0.045)]

## As KitVehicles.FORMS. `look` says which picture and which parts it gets, `rim` how its
## wheels are drawn, `posts` are the pillars between the panes: z, width, slant.
const LINES := {
	"long_saloon": {
		"plan": [Vector2(-3.27, 0.0), Vector2(-3.267, 0.45), Vector2(-3.255, 0.70), Vector2(-3.215, 0.84), Vector2(-3.12, 0.925), Vector2(-2.94, 0.965), Vector2(-2.30, 0.985), Vector2(-1.0, 0.99), Vector2(1.2, 0.99), Vector2(2.0, 0.985), Vector2(2.75, 0.965), Vector2(3.08, 0.925), Vector2(3.20, 0.86), Vector2(3.27, 0.72), Vector2(3.295, 0.44), Vector2(3.30, 0.0)],
		"belt": [Vector2(-3.27, 0.985), Vector2(-3.0, 1.015), Vector2(-2.3, 1.045), Vector2(-1.2, 1.065), Vector2(0.0, 1.075), Vector2(1.6, 1.085), Vector2(2.6, 1.09), Vector2(3.30, 1.07)],
		"top": [Vector2(-3.27, 0.985), Vector2(-3.20, 1.065), Vector2(-2.9, 1.115), Vector2(-2.2, 1.155), Vector2(-1.32, 1.185), Vector2(-1.32, 1.185), Vector2(-0.94, 1.41), Vector2(-0.52, 1.60), Vector2(-0.52, 1.60), Vector2(-0.2, 1.66), Vector2(0.5, 1.70), Vector2(1.3, 1.695), Vector2(1.98, 1.63), Vector2(1.98, 1.63), Vector2(2.22, 1.47), Vector2(2.46, 1.28), Vector2(2.46, 1.28), Vector2(2.8, 1.265), Vector2(3.18, 1.235), Vector2(3.30, 1.07)],
		"flank": [Vector2(0.0, 0.06), Vector2(0.08, 0.018), Vector2(0.24, 0.012), Vector2(0.50, 0.018), Vector2(0.80, 0.0), Vector2(0.92, 0.004), Vector2(1.0, 0.045)], "rise": [0.0, 0.08, 0.24, 0.50, 0.80, 0.92, 1.0], "rise_far": [0.0, 0.5, 1.0],
		"nose": UPRIGHT, "stern": [Vector2(0.0, 0.07), Vector2(0.12, 0.012), Vector2(0.45, 0.0), Vector2(0.86, 0.02), Vector2(1.0, 0.05)],
		"screens": [-1.32, -0.52, 1.98, 2.46], "glass": [1.90, 1.66], "pillars": [0.06], "posts": [[0.06, 0.13, 0.04], [1.10, 0.07, 0.05]], "sill": 0.21, "arch": 0.445,
		"lean": 0.30, "crown": 0.045, "round": 0.085, "face": "wide", "look": "state", "rim": "chrome", "plate_front": 0.335, "plate_back": 0.62, "mud": 0.62},
	"big_saloon": {
		"plan": [Vector2(-2.65, 0.0), Vector2(-2.642, 0.30), Vector2(-2.605, 0.57), Vector2(-2.515, 0.775), Vector2(-2.36, 0.885), Vector2(-2.14, 0.93), Vector2(-1.65, 0.95), Vector2(-0.6, 0.955), Vector2(0.8, 0.955), Vector2(1.55, 0.945), Vector2(2.10, 0.92), Vector2(2.36, 0.865), Vector2(2.51, 0.77), Vector2(2.60, 0.56), Vector2(2.64, 0.29), Vector2(2.65, 0.0)],
		"belt": [Vector2(-2.65, 0.76), Vector2(-2.4, 0.815), Vector2(-2.0, 0.875), Vector2(-1.4, 0.93), Vector2(-0.9, 0.955), Vector2(0.0, 0.975), Vector2(1.0, 1.0), Vector2(1.8, 1.02), Vector2(2.4, 1.03), Vector2(2.65, 1.015)],
		"top": [Vector2(-2.65, 0.76), Vector2(-2.50, 0.855), Vector2(-2.2, 0.92), Vector2(-1.75, 0.975), Vector2(-1.24, 1.025), Vector2(-1.24, 1.025), Vector2(-0.82, 1.24), Vector2(-0.38, 1.415), Vector2(-0.38, 1.415), Vector2(-0.05, 1.47), Vector2(0.45, 1.50), Vector2(0.95, 1.475), Vector2(1.28, 1.415), Vector2(1.28, 1.415), Vector2(1.68, 1.265), Vector2(2.06, 1.115), Vector2(2.06, 1.115), Vector2(2.25, 1.10), Vector2(2.54, 1.09), Vector2(2.65, 1.015)],
		"rise_far": [0.0, 0.5, 1.0],
		"screens": [-1.24, -0.38, 1.28, 2.06], "glass": [1.92, 1.36], "pillars": [0.10, 1.14], "posts": [[0.10, 0.07, 0.05], [1.16, 0.03, 0.10]], "sill": 0.17, "arch": 0.415,
		"lean": 0.41, "crown": 0.05, "face": "wide", "look": "saloon", "rim": "many", "plate_front": 0.36, "mud": 0.55},
	"box_offroader": {
		"plan": [Vector2(-2.24, 0.0), Vector2(-2.239, 0.45), Vector2(-2.236, 0.74), Vector2(-2.222, 0.81), Vector2(-2.19, 0.85), Vector2(-2.13, 0.868), Vector2(-1.45, 0.874), Vector2(-0.6, 0.876), Vector2(0.8, 0.876), Vector2(1.45, 0.876), Vector2(2.0, 0.873), Vector2(2.07, 0.86), Vector2(2.105, 0.825), Vector2(2.12, 0.74), Vector2(2.124, 0.44), Vector2(2.126, 0.0)],
		"belt": [Vector2(-2.24, 1.09), Vector2(-2.1, 1.12), Vector2(-1.0, 1.145), Vector2(0.0, 1.15), Vector2(2.126, 1.15)],
		"top": [Vector2(-2.24, 1.09), Vector2(-2.19, 1.135), Vector2(-2.05, 1.16), Vector2(-1.5, 1.175), Vector2(-1.02, 1.185), Vector2(-1.02, 1.185), Vector2(-0.90, 1.50), Vector2(-0.77, 1.83), Vector2(-0.77, 1.83), Vector2(-0.67, 1.905), Vector2(-0.4, 1.94), Vector2(0.6, 1.955), Vector2(1.7, 1.945), Vector2(1.98, 1.92), Vector2(1.98, 1.92), Vector2(2.06, 1.86), Vector2(2.105, 1.50), Vector2(2.12, 1.18), Vector2(2.126, 1.15)],
		"flank": [Vector2(0.0, 0.03), Vector2(0.08, 0.0), Vector2(1.0, 0.004)], "nose": [Vector2(0.0, 0.0), Vector2(1.0, 0.004)], "stern": [Vector2(0.0, 0.0), Vector2(1.0, 0.0)], "rise": [0.0, 0.10, 0.45, 0.94, 1.0], "rise_far": [0.0, 1.0],
		"screens": [-1.02, -0.77, 2.0, 2.12], "glass": [1.86, 1.84], "pillars": [0.12, 1.02], "posts": [[0.13, 0.10, 0.0], [1.06, 0.11, 0.0]], "sill": 0.44, "arch": 0.475, "ledge": 0.03,
		"lean": 0.075, "crown": 0.03, "round": 0.05, "face": "tall", "look": "box", "rim": "dark", "plate_front": 0.60, "plate_back": 0.60, "nose_z": -2.41, "tail_z": 2.285, "mud": 0.85},
	"big_suv": {
		"plan": [Vector2(-2.63, 0.0), Vector2(-2.627, 0.44), Vector2(-2.61, 0.72), Vector2(-2.56, 0.87), Vector2(-2.45, 0.955), Vector2(-2.26, 0.99), Vector2(-1.70, 1.005), Vector2(-0.6, 1.01), Vector2(0.9, 1.01), Vector2(1.5, 1.005), Vector2(2.15, 0.99), Vector2(2.42, 0.96), Vector2(2.55, 0.89), Vector2(2.62, 0.72), Vector2(2.645, 0.42), Vector2(2.65, 0.0)],
		"belt": [Vector2(-2.63, 1.09), Vector2(-2.4, 1.14), Vector2(-1.9, 1.175), Vector2(-1.2, 1.195), Vector2(0.0, 1.20), Vector2(1.4, 1.21), Vector2(2.65, 1.21)],
		"top": [Vector2(-2.63, 1.09), Vector2(-2.54, 1.19), Vector2(-2.2, 1.245), Vector2(-1.7, 1.275), Vector2(-1.16, 1.295), Vector2(-1.16, 1.295), Vector2(-0.86, 1.54), Vector2(-0.50, 1.77), Vector2(-0.50, 1.77), Vector2(-0.15, 1.85), Vector2(0.5, 1.885), Vector2(1.6, 1.88), Vector2(2.28, 1.835), Vector2(2.28, 1.835), Vector2(2.40, 1.62), Vector2(2.50, 1.31), Vector2(2.50, 1.31), Vector2(2.58, 1.28), Vector2(2.65, 1.21)],
		"flank": [Vector2(0.0, 0.05), Vector2(0.10, 0.012), Vector2(0.35, 0.010), Vector2(0.60, 0.016), Vector2(0.82, 0.0), Vector2(0.93, 0.004), Vector2(1.0, 0.035)], "nose": UPRIGHT, "rise_far": [0.0, 0.5, 1.0],
		"screens": [-1.16, -0.50, 2.28, 2.50], "glass": [2.26, 2.12], "pillars": [0.10, 1.20], "posts": [[0.10, 0.09, 0.05], [1.24, 0.09, 0.08]], "sill": 0.33, "arch": 0.485,
		"lean": 0.22, "crown": 0.045, "round": 0.08, "face": "tall", "look": "suv", "rim": "chrome", "cladding": 0.03, "plate_front": 0.52, "plate_back": 0.86, "mud": 0.75},
	"escort_van": {
		"plan": [Vector2(-2.60, 0.0), Vector2(-2.592, 0.36), Vector2(-2.555, 0.64), Vector2(-2.46, 0.83), Vector2(-2.30, 0.93), Vector2(-2.08, 0.965), Vector2(-1.6, 0.98), Vector2(-0.6, 0.985), Vector2(1.2, 0.985), Vector2(1.9, 0.98), Vector2(2.35, 0.97), Vector2(2.47, 0.95), Vector2(2.54, 0.90), Vector2(2.585, 0.76), Vector2(2.597, 0.42), Vector2(2.60, 0.0)],
		"belt": [Vector2(-2.60, 0.98), Vector2(-2.35, 1.05), Vector2(-1.9, 1.14), Vector2(-1.4, 1.17), Vector2(2.60, 1.18)],
		"top": [Vector2(-2.60, 0.98), Vector2(-2.47, 1.09), Vector2(-2.2, 1.18), Vector2(-1.88, 1.27), Vector2(-1.88, 1.27), Vector2(-1.44, 1.66), Vector2(-0.98, 2.02), Vector2(-0.98, 2.02), Vector2(-0.65, 2.18), Vector2(-0.2, 2.265), Vector2(0.6, 2.30), Vector2(1.8, 2.29), Vector2(2.40, 2.24), Vector2(2.40, 2.24), Vector2(2.50, 1.80), Vector2(2.585, 1.32), Vector2(2.60, 1.18)],
		"flank": [Vector2(0.0, 0.05), Vector2(0.10, 0.012), Vector2(0.35, 0.0), Vector2(0.60, 0.014), Vector2(0.85, 0.0), Vector2(1.0, 0.012)], "rise_far": [0.0, 0.5, 1.0],
		"screens": [-1.88, -0.98, 2.42, 2.56], "glass": [2.40, 2.32], "pillars": [-0.62], "posts": [[-0.62, 0.10, 0.03], [0.80, 0.07, 0.0], [1.95, 0.05, 0.02]], "sill": 0.24, "arch": 0.43,
		"lean": 0.12, "crown": 0.05, "round": 0.11, "face": "tall", "look": "van", "rim": "many", "plate_front": 0.44, "plate_back": 0.78, "mud": 0.7},
	"patrol_saloon": {"look": "patrol", "posts": [[0.13, 0.085, 0.05], [1.14, 0.03, 0.10]], "rim": "plain", "rise_far": [0.0, 0.5, 1.0], "mud": 0.8},
	"patrol_suv": {"look": "patrol", "posts": [[0.06, 0.085, 0.05], [1.10, 0.05, 0.08]], "rim": "plain", "rise_far": [0.0, 0.5, 1.0], "mud": 0.9},
	"low_coupe": {
		"plan": [Vector2(-2.27, 0.0), Vector2(-2.255, 0.32), Vector2(-2.20, 0.60), Vector2(-2.09, 0.80), Vector2(-1.92, 0.915), Vector2(-1.68, 0.955), Vector2(-1.32, 0.965), Vector2(-0.5, 0.935), Vector2(0.4, 0.95), Vector2(1.28, 0.982), Vector2(1.75, 0.968), Vector2(2.02, 0.92), Vector2(2.15, 0.83), Vector2(2.235, 0.61), Vector2(2.268, 0.32), Vector2(2.275, 0.0)],
		"belt": [Vector2(-2.27, 0.50), Vector2(-2.05, 0.62), Vector2(-1.7, 0.74), Vector2(-1.32, 0.80), Vector2(-0.9, 0.785), Vector2(0.0, 0.79), Vector2(0.8, 0.865), Vector2(1.35, 0.92), Vector2(2.0, 0.90), Vector2(2.275, 0.85)],
		"top": [Vector2(-2.27, 0.50), Vector2(-2.12, 0.61), Vector2(-1.8, 0.70), Vector2(-1.4, 0.765), Vector2(-1.02, 0.835), Vector2(-1.02, 0.835), Vector2(-0.55, 1.03), Vector2(-0.08, 1.17), Vector2(-0.08, 1.17), Vector2(0.15, 1.21), Vector2(0.4, 1.215), Vector2(0.72, 1.185), Vector2(0.72, 1.185), Vector2(1.22, 1.075), Vector2(1.72, 0.945), Vector2(1.72, 0.945), Vector2(1.95, 0.935), Vector2(2.18, 0.935), Vector2(2.275, 0.85)],
		"rise_far": [0.0, 0.5, 1.0],
		"screens": [-1.02, -0.08, 0.72, 1.72], "glass": [1.02, 0.62], "pillars": [0.62], "posts": [], "sill": 0.13, "arch": 0.395,
		"lean": 0.52, "crown": 0.05, "face": "low", "look": "coupe", "rim": "dark", "plate_front": 0.27, "plate_back": 0.42, "mud": 0.45},
	"estate_dark": {
		"plan": [Vector2(-2.475, 0.0), Vector2(-2.467, 0.29), Vector2(-2.43, 0.55), Vector2(-2.345, 0.75), Vector2(-2.20, 0.865), Vector2(-2.0, 0.92), Vector2(-1.55, 0.94), Vector2(-0.6, 0.945), Vector2(0.7, 0.945), Vector2(1.38, 0.94), Vector2(1.98, 0.915), Vector2(2.22, 0.87), Vector2(2.36, 0.775), Vector2(2.435, 0.58), Vector2(2.468, 0.30), Vector2(2.475, 0.0)],
		"belt": [Vector2(-2.475, 0.73), Vector2(-2.2, 0.79), Vector2(-1.8, 0.855), Vector2(-1.3, 0.905), Vector2(-0.9, 0.93), Vector2(0.0, 0.955), Vector2(1.2, 0.98), Vector2(2.0, 1.01), Vector2(2.475, 1.01)],
		"top": [Vector2(-2.475, 0.73), Vector2(-2.31, 0.825), Vector2(-2.0, 0.895), Vector2(-1.6, 0.95), Vector2(-1.10, 1.0), Vector2(-1.10, 1.0), Vector2(-0.68, 1.22), Vector2(-0.24, 1.40), Vector2(-0.24, 1.40), Vector2(0.05, 1.45), Vector2(0.5, 1.47), Vector2(1.3, 1.45), Vector2(1.95, 1.39), Vector2(1.95, 1.39), Vector2(2.14, 1.23), Vector2(2.31, 1.08), Vector2(2.31, 1.08), Vector2(2.42, 1.05), Vector2(2.475, 1.01)],
		"rise_far": [0.0, 0.5, 1.0],
		"screens": [-1.10, -0.24, 1.97, 2.31], "glass": [2.12, 1.86], "pillars": [0.10, 1.14], "posts": [[0.10, 0.07, 0.05], [1.14, 0.06, 0.08]], "sill": 0.17, "arch": 0.405,
		"lean": 0.38, "crown": 0.05, "face": "low", "look": "saloon", "rim": "many", "plate_front": 0.36, "mud": 0.55},
}
const BODY_OF := {"patrol_saloon": "taxi", "patrol_suv": "suv"} # the lines of these are in KitVehicles.FORMS

const BLACK := Color(0.0055, 0.0055, 0.0062)
const GRAPHITE := Color(0.050, 0.053, 0.058)
const PALE := Color(0.60, 0.60, 0.585)
const COLOURS := {
	"long_saloon": [BLACK], "escort_van": [BLACK], "patrol_saloon": [PALE], "patrol_suv": [PALE],
	"big_saloon": [BLACK, BLACK, GRAPHITE, BLACK, PALE], "box_offroader": [BLACK, BLACK, BLACK, GRAPHITE, PALE], "big_suv": [BLACK, BLACK, PALE, GRAPHITE],
	"low_coupe": [Color(0.200, 0.006, 0.010), Color(0.085, 0.089, 0.096), Color(0.68, 0.43, 0.010)],
	"estate_dark": [Color(0.030, 0.033, 0.038), Color(0.008, 0.016, 0.045), Color(0.012, 0.024, 0.018)],
}

const MARK := [Color(0.02, 0.13, 0.66), Color(0, 0.72, 0)] # the police's blue
const BLUE_GLASS := [Color(0.018, 0.045, 0.34), Color(0, 0.88, 0)]
const RED_GLASS := [Color(0.34, 0.012, 0.018), Color(0, 0.88, 0)]
const LED := [Color(0.92, 0.94, 0.96), Color(0, 0.88, 1)]
const SEAM := [Color(1, 1, 1), Color(1, 0.34, 0)] # the rounded lip beside a gap: it catches every lamp
const STUFF := {"dark": DARK, "rubber": RUBBER, "plastic": PLASTIC, "paint": PAINT, "chrome": CHROME, "piano": PIANO, "white": WHITE, "steel": STEEL, "amber": AMBER, "red": RED_BULB,
	"blue_glass": BLUE_GLASS, "red_glass": RED_GLASS, "led": LED, "glass": GLASS}

## Seconds by which all lamps flash. Whoever knows a time that is the same for everybody sets it in every
## frame; as long as nobody does, this computer's own clock serves.
static var clock := -1.0

static var _own_shapes := {} # kind -> Body

var _flash: ShaderMaterial


# --- What the game asks for ---------------------------------------------------------

## Like parked(), but the front looks along the place's +Z, as with the other kits of this map.
func put(kind: String, place: Transform3D, options := {}) -> void:
	parked(kind, place * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), options)


## A standing car. Options as in KitVehicles, and `flash`: its lamps are on. These came an hour ago: little snow.
func parked(kind: String, place: Transform3D, options := {}) -> void:
	var state := _state(kind, options, hash(Vector3i(place.origin * 8.0)), true)
	town.taken.note("car", kind, outline_of(kind, place), 0.0, CARS[kind].height)
	var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / Town.CELL).floor())
	(_waiting.get_or_add(kind, {}) as Dictionary).get_or_add(cell, []).append([place, state[0], state[1]])
	if options.get("flash", false):
		var lamps := flashing(kind, state[1].b)
		lamps.transform = place
		town.home(place.origin).add_child(lamps)


static func outline_of(kind: String, place: Transform3D, grow := Vector2.ZERO) -> PackedVector2Array:
	return Taken.patch(place, Rect2(-CARS[kind].width * 0.5, -CARS[kind].length * 0.5, CARS[kind].width, CARS[kind].length).grow_individual(grow.x, grow.y, grow.x, grow.y))


static func ground(kind: String, _options := {}) -> Vector3:
	return Vector3(CARS[kind].width, CARS[kind].length, CARS[kind].height + (0.16 if kind in FLASHING else 0.0))


## One car that can drive, with the same children as in KitVehicles, and if it flashes one more, "flash".
func moving(kind: String, options := {}) -> Node3D:
	var node := super(kind, options)
	if options.get("flash", kind in FLASHING):
		var dice := RandomNumberGenerator.new()
		dice.seed = options.get("seed", 1)
		node.add_child(flashing(kind, dice.randf()))
	return node


## The lamps of a kind, burning, for a car that stands or drives where this node is put. `offset`
## (0 to 1) keeps one car out of step with the next.
func flashing(kind: String, offset := 0.0) -> Flashes:
	var body: Body = _shape(kind)
	var node := Flashes.new()
	node.name = "flash"
	node.offset = offset
	if not _flash:
		_flash = town.shader("kit_escort_flash")
	node.glass.mesh = body.flash
	node.glass.material_override = _flash
	node.glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.glass.visibility_range_end = town.reach * 1.3
	node.glass.visibility_range_end_margin = 0.01
	node.add_child(node.glass)
	if kind in FLASHING:
		var light := OmniLight3D.new()
		light.omni_range = 22.0
		light.omni_attenuation = 1.35
		light.light_cull_mask = 1
		light.light_volumetric_fog_energy = 1.1
		light.position = Vector3(0, body.size.height + 0.75, 0.1)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 170.0
		light.distance_fade_length = 40.0
		node.light = light
		node.add_child(light)
	return node


## How bright blue (x) and red (y) are at a time: each flashes twice and rests, while the other has its turn.
static func power(seconds: float, offset := 0.0) -> Vector2:
	var beat := fposmod(seconds * BEATS + offset, 1.0)
	return Vector2(_twice(beat), _twice(fposmod(beat + 0.5, 1.0)))


static func _twice(beat: float) -> float:
	var since := fmod(beat, 0.21)
	return 1.0 - since * 3.0 if beat < 0.42 and since < 0.13 else 0.0


static func time() -> float:
	return clock if clock >= 0.0 else Time.get_ticks_msec() * 0.001


class Flashes:
	extends Node3D
	## The burning lamps of one car: their glass and glow, and the light they throw around.

	const THROWN := 34.0

	var offset := 0.0
	var glass := MeshInstance3D.new()
	var light: OmniLight3D
	var _was := Vector2(-1, -1)

	func _process(_delta: float) -> void:
		if is_visible_in_tree():
			show_at(KitEscort.time())

	func show_at(seconds: float) -> void:
		var now := KitEscort.power(seconds, offset)
		if now == _was:
			return
		_was = now
		glass.set_instance_shader_parameter("own_flash", now)
		if light:
			var most := maxf(now.x, now.y)
			light.visible = most > 0.0
			light.light_color = Color(0.06, 0.20, 1.0) if now.x >= now.y else Color(1.0, 0.05, 0.05)
			var eyes := get_viewport().get_camera_3d()
			var away := eyes.global_position.distance_to(light.global_position) if eyes else INF
			# The eye sees the blue less. And beside you it is the only light there is: the whole picture would jump eight times a second.
			light.light_energy = most * THROWN * (1.0 if now.x >= now.y else 0.62) * (0.35 + 0.65 * smoothstep(3.0, 14.0, away))


## Body, wheels and lamps of a driven car: a CarLook whose headlamps are whiter and reach further.
class EscortLook:
	extends CarLook

	func _init(escort: KitEscort, parent: Node3D, kind: String, plate: float, beam_pattern: Texture2D, options := {}) -> void:
		parent.add_child(node)
		var about: Dictionary = CARS[kind]
		var made := escort.moving(kind, {"seed": int(plate * 9000.0)}.merged(options, true))
		node.add_child(made)
		_glasses = [made.get_node("body"), made.get_node("far")]
		for part in made.get_children():
			if part.name.begins_with("wheel"):
				_wheels.append(part)
		_wheel_size = about.wheel
		lamp = about.head
		var front := []
		var back := []
		for side: float in [-1.0, 1.0]:
			front.append(Transform3D(Basis.IDENTITY, lamp * Vector3(side, 1, 1) + Vector3(0, 0, -0.08)))
			back.append(Transform3D(Basis.IDENTITY, (about.tail as Vector3) * Vector3(side, 1, 1) + Vector3(0, 0, 0.06)))
		_tail.position = Vector3(0, about.tail.y, about.tail.z + 0.65)
		_tail.light_color = Color(1.0, 0.05, 0.02)
		_tail.omni_range = 9.0
		_tail.omni_attenuation = 2.0
		_tail.light_cull_mask = 1
		node.add_child(_tail)
		escort.town.halo(back, Color(1.0, 0.05, 0.02), 1.3, 0.8, node)
		escort.town.halo(front, Color(0.72, 0.86, 1.0), 2.2, 1.2, node)
		var beam := SpotLight3D.new()
		beam.light_color = Color(0.86, 0.93, 1.0)
		beam.light_energy = 480.0
		beam.spot_range = 85.0
		beam.spot_angle = 36.0
		beam.spot_attenuation = 1.5
		beam.light_cull_mask = 1
		beam.position = Vector3(0, lamp.y, lamp.z - 0.35)
		beam.rotation.x = deg_to_rad(-1.4)
		beam.light_projector = beam_pattern
		# They come in a row: their fog and their mirror image in the wet road would drown the blue.
		beam.light_volumetric_fog_energy = 0.03
		beam.light_specular = 0.0
		beam.shadow_enabled = true
		beam.distance_fade_enabled = true
		beam.distance_fade_begin = 170.0
		beam.distance_fade_length = 40.0
		beam.distance_fade_shadow = 38.0
		node.add_child(beam)


# --- Where KitVehicles looks things up ------------------------------------------------

func _state(kind: String, options: Dictionary, fallback: int, stands := false) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = options.get("seed", fallback)
	var paint: Color = options.get("paint", COLOURS[kind][dice.randi() % COLOURS[kind].size()])
	paint.a = options.get("dirt", dice.randf_range(0.35, 0.75))
	return [paint, Color(options.get("snow", dice.randf_range(0.06, 0.20) if stands else 0.0), dice.randf(), dice.randf(), options.get("lit", 0.0))]


func _shape(kind: String) -> Shape:
	if not _own_shapes.has(kind):
		_own_shapes[kind] = Body.new(kind)
	return _own_shapes[kind]


func _material(kind: String) -> ShaderMaterial:
	if not _materials.has(kind):
		var shape := _shape(kind)
		var material := town.shader("kit_escort", {"noise": town.noise, "plates": town.plates, "mud": shape.form.get("mud", 0.6), "cowl": shape.form.screens[0]})
		for made: bool in [false, true]:
			var picture := Panels.new()
			picture.shape = shape
			picture.made = made
			var into := "finish" if made else "colour"
			picture.done = func(image: Texture2D) -> void: material.set_shader_parameter(into, image)
			picture.texture(town, shape.pixels)
		_materials[kind] = material
	return _materials[kind]


# --- Meshes -----------------------------------------------------------------------

class Body:
	extends KitVehicles.Shape

	var flash: ArrayMesh # glass and glow of the flashing lamps

	func _init(which: String) -> void: # does not call the one it stands for, which looks in other tables
		kind = which
		size = CARS[kind]
		form = LINES[kind]
		if BODY_OF.has(kind):
			form = KitVehicles.FORMS[BODY_OF[kind]].merged(form, true)
		long = size.length
		_lay_out()
		var skin := _shell(true)
		_trim(skin, true)
		body = skin.mesh()
		var round := _marked(_wheel(18))
		wheel = round.mesh()
		_put_wheels(skin, round)
		whole = skin.mesh()
		var plain := _shell(false)
		_trim(plain, false)
		_put_wheels(plain, _marked(_far_wheel()))
		far = plain.mesh()
		flash = _flash_mesh()

	func swatch(which: String) -> Vector2:
		return (swatch_corner(STUFF.keys().find(which)) + Vector2(12, 12)) / Vector2(pixels)

	func _lay_out() -> void:
		super()
		if form.look == "patrol": # letters: each side has its own picture, and a strip below holds those for bonnet and tail
			corner[LEFT] = Vector2(4, pixels.y + 4)
			pixels.y += ceili((size.height + 0.08) * grain[LEFT] / 8.0 + 1.0) * 8
			corner.letters = Vector2(4, pixels.y + 4)
			pixels.y += 128

	## Tells the shader that this is a wheel, on which the salt of the sills would hide everything.
	static func _marked(round: Hull) -> Hull:
		for i in round.extra.size():
			round.extra[i].y = 6.0
		return round

	## The dark block inside must not look out of a body that is shorter than the car with its bumpers.
	func _shell(fine: bool) -> Hull:
		var known := size
		size = size.merged({"length": form.plan[-1].x * 2.0 - 0.02}, true)
		var skin := super(fine)
		size = known
		return skin

	func _far_wheel() -> Hull:
		var r: float = size.wheel
		var half: float = size.tyre * 0.5
		var points := []
		for i in 9:
			var out := Vector3(0, cos(TAU * i / 8.0), -sin(TAU * i / 8.0)) * r
			points.append(PackedVector3Array([Vector3(-half, 0, 0) + out, Vector3(half, 0, 0) + out * 0.97, Vector3(half * 0.7, 0, 0)]))
		var skin := Hull.new()
		var rubber := swatch("rubber")
		skin.grid(points, func(p: Vector3, _way: Vector3, row: int) -> Vector3:
			if row == 0:
				return Vector3(rubber.x, rubber.y, 0)
			var spot := (wheel_spot + Vector2(p.z, -p.y) / r * wheel_grain * 0.5) / Vector2(pixels)
			return Vector3(spot.x, spot.y, 0))
		return skin

	# Parts

	func _put(skin: Hull, thing: Vector3, at: Vector3, what: String, top := Vector2.ONE, deep := 0.0, turn := Basis.IDENTITY) -> void:
		skin.block(thing, Transform3D(turn, at), swatch(what), top, 0.0, deep)

	## Turned on a lathe round the place's y axis; the profile is (radius, height) and runs with the outside on its right.
	func _turned(skin: Hull, place: Transform3D, profile: Array, what: String, steps := 14) -> void:
		var points := []
		for i in steps + 1:
			var a := TAU * i / steps
			var ring := PackedVector3Array()
			for p: Vector2 in profile:
				ring.append(place * Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
			points.append(ring)
		var spot := swatch(what)
		skin.grid(points, func(_p: Vector3, _way: Vector3, _r: int) -> Vector3: return Vector3(spot.x, spot.y, 0))

	## A wheel arch that stands out from the right side by `out`, `wide` across.
	func _flare(half: Hull, axle: float, out: float, wide: float, what: String, fine: bool) -> void:
		var side: float = curve(form.plan, axle)
		var points := []
		var steps := 12 if fine else 4
		for i in steps + 1:
			var a := lerpf(-0.10, PI + 0.10, float(i) / steps)
			var way := Vector3(0, sin(a), -cos(a))
			var middle := Vector3(0, size.wheel, axle)
			var r: float = form.arch
			points.append(PackedVector3Array([middle + way * (r - 0.012) + Vector3(side - 0.12, 0, 0), middle + way * (r - 0.012) + Vector3(side + out, 0, 0), middle + way * (r + wide * 0.62) + Vector3(side + out * 0.96, 0, 0), middle + way * (r + wide) + Vector3(side - 0.02, 0, 0)]))
		var spot := swatch(what)
		half.grid(points, func(_p: Vector3, _way: Vector3, _r: int) -> Vector3: return Vector3(spot.x, spot.y, 0))

	## Height of the skin at a place on bonnet, roof or boot.
	func _over(x: float, z: float) -> float:
		var over := rib(edge(z))
		for i in range(over.size() - 1, 0, -1):
			if over[i - 1].x >= x:
				return lerpf(over[i].y, over[i - 1].y, clampf((x - over[i].x) / maxf(over[i - 1].x - over[i].x, 0.0001), 0.0, 1.0))
		return over[0].y

	func _trim(skin: Hull, fine: bool) -> void:
		var half := Hull.new() # its right side
		_mirror_on(half, fine)
		match form.look:
			"state": _state_trim(half, fine)
			"box": _box_trim(half, skin, fine)
			"suv": _suv_trim(half, fine)
			"van": _van_parts(half, fine)
			"patrol": _patrol_trim(skin, fine)
			"coupe": _coupe_trim(half, skin, fine)
			_: _saloon_trim(half, fine)
		half.mirror()
		skin.add(half, Transform3D.IDENTITY)
		var whole_plate := Rect2(0, 0, 1, 1)
		var z: float = size.length * 0.5 + 0.012
		skin.board(Vector2(0.52, 0.112), Transform3D(Basis(Vector3.UP, PI), Vector3(0, form.get("plate_front", 0.43), form.get("nose_z", -z))), whole_plate, 1.0)
		skin.board(Vector2(0.52, 0.112), Transform3D(Basis.IDENTITY, Vector3(0, form.get("plate_back", 0.60), form.get("tail_z", z))), whole_plate, 1.0)
		if fine and form.look not in ["box", "patrol", "coupe"]: # an aerial like a fin
			var back: float = form.screens[2] - 0.22
			_put(skin, Vector3(0.045, 0.075, 0.17), Vector3(0, top(back) + 0.03, back), "paint", Vector2(0.3, 0.35))

	func _mirror_on(half: Hull, fine: bool) -> void:
		var root := edge(form.screens[0] + (0.36 if form.look != "van" else 0.55))
		var box: bool = form.look in ["box", "van", "suv"]
		var pod := Vector3(0.115, 0.078, 0.075) if not box else Vector3(0.115, 0.115, 0.085)
		var at := Vector3(root.x + 0.125, root.y + pod.y + 0.015, root.z)
		if fine:
			_shell_of(half, pod, Transform3D(Basis(Vector3.UP, -0.25), at), 6.0 if box else 3.2)
			_put(half, Vector3(0.13, 0.035, 0.05), Vector3(root.x + 0.02, root.y + 0.025, root.z), "piano")
		else:
			_put(half, pod * 1.8, at, "paint", Vector2(0.86, 0.62), 0.05)

	## The housing of a mirror, rounder or squarer, with its glass towards the driver.
	func _shell_of(half: Hull, big: Vector3, place: Transform3D, square: float) -> void:
		var points := []
		var deep := []
		for i in 13:
			var a := TAU * (i + 0.5) / 12.0
			var around := Vector2(cos(a), sin(a))
			around *= pow(pow(absf(around.x), square) + pow(absf(around.y), square), -1.0 / square)
			var line := PackedVector3Array()
			var lift := PackedFloat32Array()
			for ring: Vector2 in [Vector2(0.0, 0.72), Vector2(0.93, 0.80), Vector2(1.0, 0.5), Vector2(0.92, -0.45), Vector2(0.62, -0.88), Vector2(0.0, -1.0)]:
				line.append(place * (Vector3(around.x * ring.x, -around.y * ring.x, ring.y) * big))
				lift.append(0.05 * smoothstep(0.02, 0.06, line[-1].y - place.origin.y))
			points.append(line)
			deep.append(lift)
		var paint := swatch("paint")
		var glass := swatch("glass")
		half.grid(points, func(_p: Vector3, _way: Vector3, r: int) -> Vector3: return Vector3(glass.x, glass.y, 0) if r == 0 else Vector3(paint.x, paint.y, 0), deep)

	# A grille as heavy as a gate: chrome frame, upright bars.
	func _state_trim(half: Hull, fine: bool) -> void:
		var z := -3.285
		var low := 0.435
		var high := 1.015
		_put(half, Vector3(0.56, 0.060, 0.085), Vector3(0.28, high, z), "chrome", Vector2(0.98, 0.55), 0.02)
		_put(half, Vector3(0.56, 0.045, 0.075), Vector3(0.28, low, z), "chrome")
		_put(half, Vector3(0.050, high - low, 0.080), Vector3(0.535, (high + low) * 0.5, z), "chrome")
		if not fine:
			return
		for i in 10:
			_put(half, Vector3(0.018, high - low - 0.05, 0.045), Vector3(0.025 + i * 0.052, (high + low) * 0.5, z), "chrome", Vector2(1, 1))
		_put(half, Vector3(0.82, 0.030, 0.05), Vector3(0.41, 0.255, -3.262), "chrome", Vector2.ONE, 0.0) # lip of the bumper
		# Bright strips on the sills, between the wheels, and along the shoulder of the bumper behind.
		_put(half, Vector3(0.022, 0.028, 3.32), Vector3(0.982, 0.335, -0.15), "chrome")
		_put(half, Vector3(0.72, 0.030, 0.03), Vector3(0.36, 0.455, 3.292), "chrome")
		for at: float in [-0.11, 1.38]: # handles
			_put(half, Vector3(0.030, 0.024, 0.23), Vector3(edge(at).x + 0.045, belt(at) - 0.115, at), "chrome")
		_put(half, Vector3(0.018, 0.022, 0.62), Vector3(0.0, _over(0.0, -2.86) + 0.004, -2.86), "chrome", Vector2.ONE, 0.0, Basis(Vector3.RIGHT, -0.075)) # the bonnet's spine

	func _saloon_trim(half: Hull, fine: bool) -> void:
		if not fine:
			return
		_put(half, Vector3(0.17, 0.050, 0.08), Vector3(size.width * 0.31, form.sill + 0.075, size.length * 0.5 - 0.125), "chrome")
		for at: float in [form.posts[0][0] - 0.17, size.front_axle + size.wheelbase - 0.16]:
			_put(half, Vector3(0.026, 0.020, 0.20), Vector3(edge(at).x + 0.040, belt(at) - 0.110, at), "chrome" if kind == "big_saloon" else "paint")
		if kind == "estate_dark": # rails along the roof
			for i in 6:
				var from := -0.05 + i * 0.32
				var to := from + 0.32
				var a := _rail(from)
				var b := _rail(to)
				_put(half, Vector3(0.026, 0.022, a.distance_to(b) + 0.005), (a + b) * 0.5, "chrome", Vector2.ONE, 0.0, Basis.looking_at(b - a))

	func _rail(z: float) -> Vector3:
		var over := rib(edge(z))
		return over[4] + Vector3(-0.015, 0.050, 0)

	func _suv_trim(half: Hull, fine: bool) -> void:
		var z := -2.640
		_put(half, Vector3(0.58, 0.050, 0.09), Vector3(0.29, 1.085, z), "chrome", Vector2(0.98, 0.6), 0.02)
		_put(half, Vector3(0.055, 0.46, 0.085), Vector3(0.545, 0.86, z), "chrome", Vector2.ONE, 0.0, Basis(Vector3.BACK, 0.10))
		_put(half, Vector3(0.52, 0.035, 0.08), Vector3(0.26, 0.632, z), "chrome")
		if fine:
			for axle: float in _axles():
				_flare(half, axle, 0.020, 0.075, "paint", fine)
			for i in 5:
				_put(half, Vector3(0.53, 0.022, 0.05), Vector3(0.265, 0.705 + i * 0.076, z + 0.010), "chrome")
			for i in 3:
				var from := -0.30 + i * 0.82
				var a := _rail(from)
				var b := _rail(from + 0.82)
				_put(half, Vector3(0.036, 0.026, a.distance_to(b) + 0.005), (a + b) * 0.5, "chrome", Vector2.ONE, 0.0, Basis.looking_at(b - a))
			for at: float in [-0.07, 1.20]:
				_put(half, Vector3(0.030, 0.026, 0.22), Vector3(edge(at).x + 0.036, belt(at) - 0.115, at), "chrome")
			_put(half, Vector3(0.16, 0.05, 1.75), Vector3(0.93, 0.36, -0.16), "plastic", Vector2.ONE, 0.03) # step

	func _van_parts(half: Hull, fine: bool) -> void:
		if fine:
			for i in 3:
				_put(half, Vector3(0.50, 0.026, 0.04), Vector3(0.25, 0.70 + i * 0.070, -2.590 + i * 0.012), "chrome", Vector2(0.98, 1.0))
			for at: float in [-0.78, 0.92]:
				_put(half, Vector3(0.030, 0.030, 0.20), Vector3(edge(at).x + 0.020, belt(at) - 0.13, at), "chrome")
			_put(half, Vector3(0.012, 0.022, 2.60), Vector3(edge(0.6).x + 0.014, 1.165, 0.62), "chrome")

	func _coupe_trim(half: Hull, skin: Hull, fine: bool) -> void:
		# A wing no higher than the roof's end, a diffuser with two pipes, and gills behind the doors.
		_put(skin, Vector3(1.52, 0.022, 0.20), Vector3(0, 1.035, 2.13), "piano", Vector2(0.98, 0.7), 0.05)
		_put(half, Vector3(0.022, 0.12, 0.13), Vector3(0.52, 0.975, 2.11), "piano")
		if not fine:
			return
		_put(half, Vector3(0.025, 0.13, 0.34), Vector3(0.30, 0.20, 2.17), "piano")
		_turned(half, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.46, 0.27, 2.16)), [Vector2(0.050, 0.0), Vector2(0.052, 0.12), Vector2(0.040, 0.12), Vector2(0.038, 0.02)], "chrome", 10)
		_put(half, Vector3(0.10, 0.018, 1.46), Vector3(0.90, 0.125, -0.02), "piano")
		_put(half, Vector3(0.56, 0.020, 0.20), Vector3(0.28, 0.150, -2.10), "piano")

	# Everything stands out from the flat box of an off-roader.
	func _box_trim(half: Hull, skin: Hull, fine: bool) -> void:
		var axles := _axles()
		for axle: float in axles:
			_flare(half, axle, 0.088, 0.10, "paint", fine)
		# Bumpers, and the spare wheel under its cover.
		if not fine:
			_put(half, Vector3(0.90, 0.245, 0.20), Vector3(0.45, 0.585, -2.305), "paint", Vector2(1.0, 0.80), 0.04)
			_put(half, Vector3(0.90, 0.20, 0.18), Vector3(0.45, 0.62, 2.19), "paint", Vector2(1.0, 0.80), 0.04)
			_turned(skin, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.13, 2.13)), [Vector2(0.385, 0.03), Vector2(0.385, 0.20), Vector2(0.0, 0.255)], "paint", 7)
			return
		_put(half, Vector3(0.74, 0.245, 0.20), Vector3(0.37, 0.585, -2.305), "paint", Vector2(1.0, 0.80), 0.04)
		_put(half, Vector3(0.26, 0.245, 0.20), Vector3(0.825, 0.585, -2.235), "paint", Vector2(1.0, 0.80), 0.04, Basis(Vector3.UP, -0.62))
		_put(half, Vector3(0.62, 0.075, 0.10), Vector3(0.31, 0.435, -2.31), "plastic", Vector2(0.96, 1.0))
		_put(half, Vector3(0.80, 0.20, 0.18), Vector3(0.40, 0.62, 2.19), "paint", Vector2(1.0, 0.80), 0.04)
		_put(half, Vector3(0.20, 0.20, 0.18), Vector3(0.86, 0.62, 2.135), "paint", Vector2(1.0, 0.80), 0.04, Basis(Vector3.UP, 0.62))
		var spare := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 1.13, 2.13))
		_turned(skin, spare, [Vector2(0.375, 0.0), Vector2(0.385, 0.03), Vector2(0.385, 0.20), Vector2(0.355, 0.235)], "chrome", 20)
		_turned(skin, spare, [Vector2(0.355, 0.235), Vector2(0.325, 0.252), Vector2(0.0, 0.262)], "paint", 20)
		_put(half, Vector3(0.13, 0.055, 1.46), Vector3(0.905, 0.435, 0.02), "plastic", Vector2(0.96, 1.0), 0.04) # step
		_turned(half, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.80, 0.375, 0.62)), [Vector2(0.036, 0.0), Vector2(0.036, 0.16), Vector2(0.026, 0.16), Vector2(0.025, 0.04)], "chrome", 8) # pipe in front of the rear wheel
		_put(half, Vector3(0.028, 0.055, 1.02), Vector3(0.880, 0.815, -0.35), "plastic") # rubbing strip, in three pieces between the arches
		_put(half, Vector3(0.028, 0.055, 0.16), Vector3(0.880, 0.815, 0.80), "plastic")
		_put(half, Vector3(0.032, 0.014, 1.02), Vector3(0.881, 0.815, -0.35), "chrome")
		# The raised middle of the bonnet, turn lamps on the wings.
		_put(skin, Vector3(1.12, 0.045, 1.02), Vector3(0, 1.187, -1.60), "paint", Vector2(0.95, 0.96), 0.05)
		_put(half, Vector3(0.075, 0.055, 0.17), Vector3(0.775, 1.150, -1.98), "amber", Vector2(0.75, 0.70), 0.02)
		# Hinges, handles, gutter, frame of the screen.
		for z: float in [-0.80, 0.17]:
			for y: float in [0.70, 1.02]:
				_put(half, Vector3(0.028, 0.045, 0.07), Vector3(0.885, y, z), "paint")
		for z: float in [0.00, 0.93]:
			_put(half, Vector3(0.040, 0.030, 0.17), Vector3(0.895, 1.015, z), "piano")
		_put(half, Vector3(0.030, 0.022, 2.70), Vector3(rib(edge(0.6))[4].x + 0.022, 1.885, 0.62), "paint", Vector2(0.6, 1.0), 0.02)
		# Round lamps in flat rings, three bars across the grille, its frame.
		var lamp := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.655, 0.925, -2.235))
		_turned(half, lamp, [Vector2(0.132, 0.0), Vector2(0.132, 0.034), Vector2(0.112, 0.040), Vector2(0.106, 0.012)], "chrome", 18)
		for i in 3:
			_put(half, Vector3(0.46, 0.040, 0.045), Vector3(0.23, 0.855 + i * 0.078, -2.252), "piano" if i != 1 else "chrome")
		_put(half, Vector3(0.50, 0.026, 0.050), Vector3(0.25, 1.055, -2.250), "piano")
		_put(half, Vector3(0.50, 0.026, 0.050), Vector3(0.25, 0.790, -2.250), "piano")
		_put(half, Vector3(0.026, 0.29, 0.050), Vector3(0.487, 0.922, -2.250), "piano")
		_put(half, Vector3(0.18, 0.085, 0.03), Vector3(0.72, 0.66, 2.285), "red") # lamps in the bumper
		_put(half, Vector3(0.065, 0.085, 0.032), Vector3(0.590, 0.66, 2.285), "amber")
		_put(half, Vector3(0.11, 0.022, 0.03), Vector3(0.055, 1.875, 2.075), "red") # third brake lamp

	func _bar_foot() -> Vector3:
		var z := 0.12 if kind == "patrol_saloon" else 0.0
		return Vector3(0, top(z), z)

	func _patrol_trim(skin: Hull, fine: bool) -> void:
		var foot := _bar_foot()
		_put(skin, Vector3(1.26, 0.034, 0.27), foot + Vector3(0, 0.050, 0), "dark")
		for side: float in [-1.0, 1.0]:
			_put(skin, Vector3(0.44, 0.095, 0.27), foot + Vector3(side * 0.405, 0.112, 0), "blue_glass" if side < 0.0 else "red_glass", Vector2(0.95, 0.72), 0.02)
			if fine:
				_put(skin, Vector3(0.07, 0.06, 0.14), foot + Vector3(side * 0.50, 0.012, 0), "dark")
		_put(skin, Vector3(0.36, 0.080, 0.25), foot + Vector3(0, 0.104, 0), "steel", Vector2(0.98, 0.72), 0.02)
		if not fine:
			return
		var part := picture_part(Rect2(corner.letters + Vector2(2, 2), Vector2(300, 116)))
		# On the bonnet, to be read by whoever is in front.
		var from: float = -1.98 if kind == "patrol_saloon" else -2.06
		var points := []
		for i in 9:
			var x := 0.50 - i * 0.125
			var line := PackedVector3Array()
			for k in 5:
				var z := from + k * 0.0965
				line.append(Vector3(x, _over(absf(x), z) + 0.007, z))
			points.append(line)
		skin.grid(points, func(p: Vector3, _way: Vector3, _r: int) -> Vector3: return Vector3(part.position.x + part.size.x * (0.5 - p.x), part.end.y - part.size.y * (p.z - from) / 0.386, 0))
		var back: float = size.length * 0.5
		if kind == "patrol_saloon":
			skin.board(Vector2(0.36, 0.139), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(-0.30, 0.90, back + 0.002)), part)
		else:
			skin.board(Vector2(0.44, 0.170), Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(-0.36, 1.05, back + 0.004)), part)

	# Flashing lamps

	## Middle, size, which (0 blue, 1 red, 2 blue with the beat of the red one) and how wide it glows.
	func _flashers() -> Array:
		if form.look == "patrol":
			var foot := _bar_foot() + Vector3(0, 0.112, 0)
			return [[foot + Vector3(-0.405, 0, 0), Vector3(0.446, 0.10, 0.276), 0, 5.2], [foot + Vector3(0.405, 0, 0), Vector3(0.446, 0.10, 0.276), 1, 5.2]]
		var y: float = {"state": 0.64, "box": 0.925, "suv": 0.80, "van": 0.80}.get(form.look, 0.52)
		var x: float = {"state": 0.30, "box": 0.27, "suv": 0.32}.get(form.look, 0.27)
		var z: float = {"box": -2.262, "suv": -2.655, "state": -3.312, "van": -2.600}.get(form.look, -size.length * 0.5 - 0.004)
		var list := [[Vector3(-x, y, z), Vector3(0.17, 0.045, 0.012), 0, 2.6], [Vector3(x, y, z), Vector3(0.17, 0.045, 0.012), 2, 2.6]]
		if form.look in ["box", "suv", "van"]:
			var at: float = form.screens[1] + 0.34
			list.append([Vector3(-0.42, _over(0.42, at) + 0.055, at), Vector3(0.12, 0.11, 0.12), 0, 3.6])
		return list

	func _flash_mesh() -> ArrayMesh:
		var skin := Hull.new()
		for one: Array in _flashers():
			var first := skin.at.size()
			skin.block(one[1], Transform3D(Basis.IDENTITY, one[0]), Vector2.ZERO, Vector2(0.95, 0.72) if one[1].y > 0.05 else Vector2.ONE)
			for i in range(first, skin.at.size()): # a net of points on every face, 5 cm apart
				var p: Vector3 = (skin.at[i] - one[0]) / 0.047
				var n := skin.normal[i].abs()
				skin.uv[i] = Vector2(p.z if n.x > 0.7 else p.x, p.z if n.y > 0.8 else p.y) + Vector2.ONE * 0.5
				skin.extra[i] = Vector2(0, one[2])
			first = skin.at.size()
			for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				skin.at.append(one[0])
				skin.normal.append(Vector3.UP)
				skin.uv.append(k)
				skin.extra.append(Vector2(one[3], one[2]))
				skin.on_side.append(0)
				skin.cap.append_array([0.0, 1.0, 0.0, 0.0])
			skin.order.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])
		var out := skin.mesh()
		out.custom_aabb = out.get_aabb().grow(3.0)
		return out


# --- Pictures ---------------------------------------------------------------------

class Panels:
	extends KitVehicles.Picture

	func _draw() -> void:
		get_viewport().set("msaa_2d", Viewport.MSAA_4X)
		draw_rect(Rect2(Vector2.ZERO, size), _ink(PAINT))
		var names := STUFF.keys()
		for i in names.size():
			draw_rect(Rect2(shape.swatch_corner(i), Vector2(24, 24)), _ink(STUFF[names[i]]))
		_rim()
		var s: Array = shape.form.screens
		match shape.form.look:
			"box":
				_box_side()
			"van":
				_van_side()
			_:
				_seams()
				_side_panels()
				_panes(shape.form.look in ["state", "suv"] or shape.kind == "big_saloon")
		_screen(s[0] + 0.05, s[1] - 0.03, true)
		_screen(s[2] + 0.03, s[3] - 0.02, false)
		match shape.form.look:
			"state": _state_ends()
			"box": _box_ends()
			"suv": _suv_ends()
			"van": _van_faces()
			"coupe": _coupe_ends()
			"patrol":
				_front()
				_back()
				_patrol()
			_:
				_saloon_front()
				_back()

	func _rim() -> void:
		var c := shape.wheel_spot
		var r := shape.wheel_grain * 0.5
		draw_circle(c, r + 6.0, _ink(RUBBER))
		draw_circle(c, r * 0.90, _ink([Color(0.17, 0.17, 0.175), Color(0, 0.22, 0)]))
		var style: String = shape.form.rim
		var metal := CHROME if style == "chrome" else ([Color(0.40, 0.405, 0.42), Color(0, 0.70, 0)] if style == "dark" else ALLOY)
		draw_circle(c, r * 0.72, _ink(metal))
		draw_circle(c, r * 0.67, _ink(DARK))
		draw_circle(c, r * 0.42, _ink([Color(0.20, 0.19, 0.18), Color(0, 0.4, 0)])) # brake disc
		draw_circle(c, r * 0.24, _ink(DARK))
		var count: int = {"chrome": 10, "many": 14, "dark": 5, "plain": 7}[style]
		for i in count:
			var a := TAU * i / count
			match style:
				"dark":
					for side: float in [-0.15, 0.15]:
						draw_line(c + Vector2.from_angle(a + side * 1.6) * r * 0.10, c + Vector2.from_angle(a + side) * r * 0.68, _ink(metal), r * 0.10)
				"plain":
					draw_colored_polygon([c + Vector2.from_angle(a - 0.30) * r * 0.16, c + Vector2.from_angle(a - 0.13) * r * 0.69, c + Vector2.from_angle(a + 0.13) * r * 0.69, c + Vector2.from_angle(a + 0.30) * r * 0.16], _ink(metal))
				_:
					draw_line(c + Vector2.from_angle(a) * r * 0.10, c + Vector2.from_angle(a) * r * 0.69, _ink(metal), r * (0.105 if style == "chrome" else 0.055))
		draw_circle(c, r * 0.19, _ink(metal))
		draw_circle(c, r * 0.105, _ink(PIANO))

	## Lips along the doors and the bonnet, under the gaps that _side_panels draws.
	func _seams() -> void:
		var form := shape.form
		var foot: float = form.sill + maxf(form.get("cladding", 0.0), 0.035) + 0.05
		var front: float = form.screens[0] + 0.24
		var middle: float = form.pillars[0]
		line(SIDES, [Vector2(front - 0.02, 0.62), Vector2(front, foot + 0.10), Vector2(front + 0.05, foot)], SEAM, 0.030)
		line(SIDES, [Vector2(middle + 0.01, shape.belt(middle)), Vector2(middle - 0.01, foot)], SEAM, 0.030)
		line(SIDES, _along_belt(form.top[0].x + 0.3, form.top[-1].x - 0.3, -0.20), SEAM, 0.012) # a crease through both handles

	## The side windows as one outline, cut off by the rear pillar.
	func _opening() -> PackedVector2Array:
		var form := shape.form
		var low := PackedVector2Array()
		var high := PackedVector2Array()
		var z: float = form.screens[0]
		while z < form.glass[0] + 0.2:
			var over := shape.rib(shape.edge(z))
			if over[3].y > over[0].y + 0.05:
				low.append(Vector2(z, over[0].y + 0.022))
				high.append(Vector2(z, over[3].y - 0.004))
			z += 0.05
		high.reverse()
		low.append_array(high)
		var y0 := shape.belt(form.glass[0])
		var y1 := shape.top(form.glass[1])
		var cut := PackedVector2Array([Vector2(-9, y0 - 0.3), Vector2(form.glass[0], y0 - 0.3), Vector2(form.glass[0], y0 + 0.05), Vector2(form.glass[1], y1), Vector2(-9, y1)])
		var found := Geometry2D.intersect_polygons(low, cut)
		return found[0] if found else PackedVector2Array()

	func _panes(bright: bool) -> void:
		var opening := _opening()
		for rim: PackedVector2Array in Geometry2D.offset_polygon(opening, 0.020, Geometry2D.JOIN_ROUND):
			fill(SIDES, rim, CHROME if bright else PIANO)
		for rim: PackedVector2Array in Geometry2D.offset_polygon(opening, 0.002, Geometry2D.JOIN_ROUND):
			fill(SIDES, rim, PIANO)
		for pane: PackedVector2Array in Geometry2D.offset_polygon(opening, -0.014, Geometry2D.JOIN_ROUND):
			fill(SIDES, pane, GLASS)
		for post: Array in shape.form.posts:
			line(SIDES, [Vector2(post[0], shape.belt(post[0]) + 0.008), Vector2(post[0] + post[2], shape.rib(shape.edge(post[0]))[3].y + 0.004)], PIANO, post[1])

	## Lamp glass on a front: housing, a ring of light and the lenses in it.
	func _lamp(outline: PackedVector2Array, lenses: Array, bright: PackedVector2Array, wide := 0.016) -> void:
		fill(FRONT, Geometry2D.offset_polygon(outline, 0.008)[0], GAP)
		fill(FRONT, outline, HOUSING)
		for lens: Vector3 in lenses:
			disc(FRONT, Vector2(lens.x, lens.y), lens.z * 1.55, CHROME)
			disc(FRONT, Vector2(lens.x, lens.y), lens.z * 1.30, PIANO)
			disc(FRONT, Vector2(lens.x, lens.y), lens.z, LED)
		line(FRONT, bright, LED, wide)

	func _state_ends() -> void:
		var z := -3.27
		# Nose: dark behind the bars, square lamps that turn the corner, a low bumper with slots.
		fill(FRONT, box(-0.05, 0.53, 0.44, 1.00), DARK)
		fill(FRONT, box(-0.05, 0.62, 0.275, 0.395), DARK)
		fill(FRONT, box(0.68, 0.90, 0.30, 0.38), DARK)
		line(FRONT, [Vector2(0.66, 0.40), Vector2(0.93, 0.40)], CHROME, 0.014)
		fill(FRONT, box(-0.05, 1.0, 0.0, 0.245), PLASTIC)
		line(FRONT, [Vector2(-0.05, 0.415), Vector2(1.0, 0.415)], GAP, 0.010)
		_lamp([Vector2(0.595, 0.905), Vector2(1.02, 0.925), Vector2(1.02, 0.725), Vector2(0.595, 0.70)], [Vector3(0.690, 0.800, 0.036), Vector3(0.805, 0.806, 0.036)], [Vector2(0.90, 0.735), Vector2(0.615, 0.722), Vector2(0.615, 0.885), Vector2(0.96, 0.905)], 0.020)
		var side := PackedVector2Array([Vector2(z - 0.1, 0.925), Vector2(z + 0.28, 0.930), Vector2(z + 0.24, 0.745), Vector2(z - 0.1, 0.725)])
		fill(SIDES, Geometry2D.offset_polygon(side, 0.008)[0], GAP)
		fill(SIDES, side, HOUSING)
		line(SIDES, [Vector2(z - 0.1, 0.905), Vector2(z + 0.24, 0.910)], LED, 0.018)
		fill(SIDES, box(z + 0.16, z + 0.235, 0.76, 0.80), AMBER)
		line(TOP, [Vector2(-3.18, 0.56), Vector2(-2.3, 0.66), Vector2(-1.36, 0.74)], GAP, 0.008)
		line(TOP, [Vector2(-3.18, 0.585), Vector2(-2.3, 0.685), Vector2(-1.36, 0.765)], SEAM, 0.030)
		# Tail: upright lamps at the corners, joined by a bright line under the lid.
		var e := 3.30
		var tail := PackedVector2Array([Vector2(0.60, 0.985), Vector2(1.02, 0.985), Vector2(1.02, 0.745), Vector2(0.74, 0.745), Vector2(0.70, 0.86), Vector2(0.60, 0.88)])
		fill(REAR, Geometry2D.offset_polygon(tail, 0.012)[0], CHROME)
		fill(REAR, tail, RED)
		line(REAR, [Vector2(0.625, 0.962), Vector2(0.975, 0.962), Vector2(0.975, 0.77)], RED_BULB, 0.026)
		line(REAR, [Vector2(0.77, 0.90), Vector2(0.90, 0.90), Vector2(0.90, 0.80), Vector2(0.77, 0.80)], RED_BULB, 0.022)
		fill(REAR, box(0.63, 0.70, 0.895, 0.935), HOUSING)
		line(REAR, [Vector2(-0.05, 0.935), Vector2(0.60, 0.935)], CHROME, 0.022)
		var flank := PackedVector2Array([Vector2(e + 0.03, 0.985), Vector2(e - 0.26, 0.985), Vector2(e - 0.22, 0.745), Vector2(e + 0.03, 0.745)])
		fill(SIDES, Geometry2D.offset_polygon(flank, 0.010)[0], CHROME)
		fill(SIDES, flank, RED)
		line(SIDES, [Vector2(e + 0.03, 0.962), Vector2(e - 0.23, 0.962)], RED_BULB, 0.022)
		line(REAR, [Vector2(-0.05, 0.50), Vector2(1.0, 0.50)], GAP, 0.010)
		line(REAR, [Vector2(0.57, 0.50), Vector2(0.57, 1.20)], GAP, 0.008)
		fill(REAR, box(-0.05, 0.31, 0.555, 0.70), SHADE)
		fill(REAR, box(-0.05, 1.0, 0.0, 0.235), PLASTIC)
		fill(REAR, box(0.52, 0.80, 0.245, 0.325), CHROME)
		fill(REAR, box(0.535, 0.785, 0.258, 0.312), DARK)
		line(REAR, [Vector2(0.70, 0.455), Vector2(1.0, 0.455)], CHROME, 0.022)
		line(SIDES, [Vector2(2.52, 0.455), Vector2(3.35, 0.455)], CHROME, 0.022)
		fill(REAR, box(0.80, 0.95, 0.375, 0.400), RED)

	func _saloon_front() -> void:
		var form := shape.form
		var up: float = form.belt[0].y
		var w: float = shape.size.width * 0.5
		var z: float = form.top[0].x
		var grand: bool = shape.kind == "big_saloon"
		line(FRONT, [Vector2(-0.05, up + 0.020), Vector2(w * 0.55, up + 0.028), Vector2(w, up + 0.09)], GAP, 0.009)
		var a := w * (0.47 if grand else 0.44) # half width of the grille at its top
		var grille := PackedVector2Array([Vector2(-0.05, up - 0.012), Vector2(a, up - 0.020), Vector2(a * 0.93, up - 0.20), Vector2(a * 0.72, up - 0.285), Vector2(-0.05, up - 0.285)])
		fill(FRONT, Geometry2D.offset_polygon(grille, 0.016)[0], CHROME)
		fill(FRONT, grille, DARK)
		if grand:
			for i in 9:
				line(FRONT, [Vector2(0.02 + i * 0.047, up - 0.272), Vector2(0.02 + i * 0.051, up - 0.025)], PLASTIC, 0.010)
			for i in 3:
				line(FRONT, [Vector2(-0.05, up - 0.075 - i * 0.070), Vector2(a * (0.965 - 0.05 * i), up - 0.080 - i * 0.070)], CHROME, 0.016)
		else:
			for i in 6:
				line(FRONT, [Vector2(-0.05, up - 0.050 - i * 0.040), Vector2(a * (0.95 - 0.035 * i), up - 0.053 - i * 0.040)], PLASTIC, 0.012)
		var lamp := PackedVector2Array([Vector2(w * 0.54, up - 0.040), Vector2(w * 0.78, up + 0.012), Vector2(w * 1.05, up + 0.055), Vector2(w * 1.05, up - 0.050), Vector2(w * 0.80, up - 0.125), Vector2(w * 0.60, up - 0.120)])
		_lamp(lamp, [Vector3(w * 0.70, up - 0.068, 0.024), Vector3(w * 0.80, up - 0.056, 0.024)], [Vector2(w * 0.60, up - 0.105), Vector2(w * 0.57, up - 0.045), Vector2(w * 0.78, up - 0.006), Vector2(w * 1.0, up + 0.030)], 0.017)
		var side := PackedVector2Array([Vector2(z - 0.1, up + 0.03), Vector2(z + 0.24, up + 0.050), Vector2(z + 0.56, up + 0.082), Vector2(z + 0.46, up + 0.010), Vector2(z + 0.24, up - 0.055), Vector2(z - 0.1, up - 0.10)])
		fill(SIDES, Geometry2D.offset_polygon(side, 0.007)[0], GAP)
		fill(SIDES, side, HOUSING)
		line(SIDES, [Vector2(z + 0.02, up + 0.018), Vector2(z + 0.26, up + 0.035), Vector2(z + 0.48, up + 0.062)], LED, 0.013)
		# Lower lip: one wide slot and an opening at each corner under a bright strip.
		var sill: float = form.sill
		fill(FRONT, [Vector2(-0.05, sill + 0.20), Vector2(w * 0.52, sill + 0.20), Vector2(w * 0.58, sill + 0.07), Vector2(-0.05, sill + 0.07)], DARK)
		fill(FRONT, [Vector2(w * 0.64, sill + 0.23), Vector2(w * 0.95, sill + 0.27), Vector2(w * 0.95, sill + 0.10), Vector2(w * 0.70, sill + 0.07)], DARK)
		line(FRONT, [Vector2(w * 0.64, sill + 0.075), Vector2(w * 0.98, sill + 0.115)], CHROME, 0.014)
		line(FRONT, [Vector2(-0.05, sill + 0.040), Vector2(w * 0.62, sill + 0.040)], CHROME if grand else PLASTIC, 0.014)
		fill(FRONT, box(-0.05, w, 0.0, sill + 0.025), PLASTIC)
		line(TOP, [Vector2(z + 0.12, w * 0.55), Vector2(form.screens[0] - 0.05, w * 0.80)], SEAM, 0.05)

	func _suv_ends() -> void:
		var w := 1.01
		var z := -2.63
		fill(FRONT, box(-0.05, 0.53, 0.62, 1.09), DARK)
		_lamp([Vector2(0.60, 1.045), Vector2(1.05, 1.085), Vector2(1.05, 0.965), Vector2(0.60, 0.930)], [Vector3(0.700, 0.985, 0.026), Vector3(0.785, 0.992, 0.026), Vector3(0.870, 1.000, 0.026)], [Vector2(0.62, 1.025), Vector2(1.0, 1.062)], 0.018)
		fill(FRONT, [Vector2(0.80, 0.90), Vector2(0.94, 0.915), Vector2(0.94, 0.56), Vector2(0.84, 0.54)], PIANO)
		line(FRONT, [Vector2(0.885, 0.885), Vector2(0.905, 0.575)], LED, 0.026)
		var side := PackedVector2Array([Vector2(z - 0.1, 1.08), Vector2(z + 0.40, 1.105), Vector2(z + 0.32, 0.985), Vector2(z - 0.1, 0.965)])
		fill(SIDES, Geometry2D.offset_polygon(side, 0.008)[0], GAP)
		fill(SIDES, side, HOUSING)
		line(SIDES, [Vector2(z - 0.1, 1.055), Vector2(z + 0.35, 1.085)], LED, 0.016)
		fill(SIDES, box(z + 0.25, z + 0.315, 1.0, 1.04), AMBER)
		line(FRONT, [Vector2(-0.05, 0.585), Vector2(w, 0.585)], GAP, 0.010)
		fill(FRONT, box(-0.05, 0.78, 0.40, 0.565), DARK)
		fill(FRONT, box(-0.05, w, 0.0, 0.40), PLASTIC)
		fill(FRONT, box(-0.05, 0.60, 0.34, 0.385), STEEL)
		line(TOP, [Vector2(-2.5, 0.60), Vector2(-1.2, 0.74)], SEAM, 0.05)
		line(SIDES, [Vector2(-1.05, 1.02), Vector2(-1.16, 1.02), Vector2(-1.16, 0.84), Vector2(-1.05, 0.84)], CHROME, 0.022) # vent behind the front wheel
		# Tail: tall narrow lamps from the bumper to the window.
		var e := 2.65
		line(REAR, [Vector2(-0.05, 0.66), Vector2(w, 0.66)], GAP, 0.010)
		line(REAR, [Vector2(0.72, 0.66), Vector2(0.74, 1.26)], GAP, 0.008)
		fill(REAR, box(-0.05, 0.31, 0.785, 0.945), SHADE)
		fill(REAR, box(-0.05, 0.62, 1.02, 1.055), CHROME)
		var tail := box(0.79, 1.05, 0.74, 1.26)
		fill(REAR, tail, RED)
		fill(REAR, box(0.835, 0.875, 0.78, 1.22), RED_BULB)
		fill(REAR, box(0.92, 0.955, 0.78, 1.22), RED_BULB)
		fill(REAR, box(0.80, 1.0, 0.745, 0.775), HOUSING)
		fill(SIDES, box(e - 0.17, e + 0.04, 0.74, 1.26), RED)
		fill(SIDES, box(e - 0.14, e - 0.11, 0.78, 1.22), RED_BULB)
		fill(REAR, box(-0.05, w, 0.0, 0.46), PLASTIC)
		fill(REAR, box(0.70, 0.92, 0.50, 0.530), RED)

	func _box_side() -> void:
		var axles := [shape.size.front_axle, shape.size.front_axle + shape.size.wheelbase]
		fill(SIDES, box(-9.0, 9.0, 0.0, 0.455), PLASTIC)
		for axle: float in axles:
			disc(SIDES, Vector2(axle, shape.size.wheel), 0.487, DARK)
		# Flat doors with gaps all round, and the lip that catches the light beside each.
		for x: float in [-0.87, 0.135, 1.00]:
			line(SIDES, [Vector2(x + 0.012, 0.47), Vector2(x + 0.012, 1.13)], SEAM, 0.030)
		line(SIDES, [Vector2(-0.87, 1.14), Vector2(-0.87, 0.485), Vector2(0.135, 0.485), Vector2(0.135, 1.14)], GAP, 0.012)
		line(SIDES, [Vector2(0.135, 0.485), Vector2(0.92, 0.485), Vector2(1.00, 0.92), Vector2(1.00, 1.14)], GAP, 0.012)
		line(SIDES, [Vector2(-2.3, 1.065), Vector2(-0.87, 1.080)], GAP, 0.008)
		line(SIDES, [Vector2(-0.87, 1.120), Vector2(2.2, 1.120)], SEAM, 0.018)
		line(SIDES, [Vector2(1.95, 0.72), Vector2(2.2, 0.72)], GAP, 0.010)
		line(SIDES, [Vector2(1.94, 1.03), Vector2(2.06, 1.03), Vector2(2.06, 0.90), Vector2(1.94, 0.90), Vector2(1.94, 1.03)], GAP, 0.006)
		# Upright panes in black rubber.
		var high := 1.815
		for pane: PackedVector2Array in [PackedVector2Array([Vector2(-0.845, 1.195), Vector2(-0.64, high), Vector2(0.075, high), Vector2(0.075, 1.195)]), box(0.205, 0.975, 1.195, high), box(1.115, 1.905, 1.195, high)]:
			var from := Geometry2D.offset_polygon(pane, 0.012, Geometry2D.JOIN_ROUND)[0]
			fill(SIDES, from, DARK)
			fill(SIDES, Geometry2D.offset_polygon(Geometry2D.offset_polygon(pane, -0.045)[0], 0.032, Geometry2D.JOIN_ROUND)[0], GLASS)

	func _box_ends() -> void:
		fill(FRONT, box(-0.05, 1.0, 0.0, 0.745), PLASTIC)
		fill(FRONT, box(-0.05, 0.487, 0.785, 1.06), DARK)
		line(FRONT, [Vector2(-0.05, 1.085), Vector2(0.9, 1.085)], GAP, 0.008)
		line(FRONT, [Vector2(0.545, 1.08), Vector2(0.545, 0.74)], GAP, 0.006)
		# Round lamps: a bright ring round a cold lens.
		var at := Vector2(0.655, 0.925)
		disc(FRONT, at, 0.128, CHROME)
		disc(FRONT, at, 0.108, HOUSING)
		var ring := PackedVector2Array()
		for i in 29:
			ring.append(at + Vector2.from_angle(TAU * i / 28.0) * 0.092)
		line(FRONT, ring, LED, 0.020)
		disc(FRONT, at, 0.060, CHROME)
		disc(FRONT, at, 0.052, PIANO)
		disc(FRONT, at, 0.042, LED)
		line(FRONT, [at + Vector2(-0.075, 0), at + Vector2(0.075, 0)], PIANO, 0.012)
		line(TOP, [Vector2(-2.2, 0.60), Vector2(-1.04, 0.60)], GAP, 0.010)
		# Back: a door with outside hinges round the spare wheel.
		fill(REAR, box(-0.05, 1.0, 0.0, 0.52), PLASTIC)
		line(REAR, [Vector2(-0.05, 0.735), Vector2(0.70, 0.735), Vector2(0.70, 1.88)], GAP, 0.012)
		line(REAR, [Vector2(0.715, 0.735), Vector2(0.715, 1.86)], SEAM, 0.022)
		fill(REAR, box(0.735, 0.80, 0.95, 1.07), RED)
		fill(REAR, box(0.735, 0.80, 0.90, 0.945), AMBER)

	func _van_side() -> void:
		var form := shape.form
		fill(SIDES, box(-9.0, 9.0, 0.0, form.sill + 0.05), PLASTIC)
		for axle: float in [shape.size.front_axle, shape.size.front_axle + shape.size.wheelbase]:
			disc(SIDES, Vector2(axle, shape.size.wheel), form.arch + 0.012, DARK)
		var foot: float = form.sill + 0.09
		for x: float in [-1.30, -0.62, 0.80]:
			line(SIDES, [Vector2(x + 0.012, foot), Vector2(x + 0.012, 1.14)], SEAM, 0.032)
		line(SIDES, [Vector2(-1.42, 1.14), Vector2(-1.24, 0.80), Vector2(-1.24, foot), Vector2(-0.62, foot), Vector2(-0.62, 1.17)], GAP, 0.012)
		line(SIDES, [Vector2(-0.62, foot), Vector2(0.80, foot), Vector2(0.80, 1.17)], GAP, 0.012)
		line(SIDES, [Vector2(0.80, 1.085), Vector2(2.22, 1.085)], GAP, 0.024) # rail of the sliding door
		line(SIDES, _along_belt(-2.2, 2.4, -0.36), SEAM, 0.014)
		_panes(true)

	func _van_faces() -> void:
		var z := -2.60
		fill(FRONT, box(-0.05, 1.1, 0.0, 0.27), PLASTIC)
		fill(FRONT, [Vector2(-0.05, 0.875), Vector2(0.50, 0.875), Vector2(0.46, 0.665), Vector2(-0.05, 0.665)], DARK)
		fill(FRONT, [Vector2(-0.05, 0.545), Vector2(0.60, 0.545), Vector2(0.70, 0.34), Vector2(-0.05, 0.34)], DARK)
		fill(FRONT, [Vector2(0.74, 0.50), Vector2(0.92, 0.53), Vector2(0.92, 0.37), Vector2(0.78, 0.35)], DARK)
		line(FRONT, [Vector2(0.72, 0.335), Vector2(0.95, 0.355)], CHROME, 0.016)
		line(FRONT, [Vector2(-0.05, 0.955), Vector2(0.58, 0.965), Vector2(1.0, 1.05)], GAP, 0.010)
		_lamp([Vector2(0.54, 0.895), Vector2(0.80, 0.955), Vector2(1.05, 1.01), Vector2(1.05, 0.845), Vector2(0.78, 0.765), Vector2(0.60, 0.765)], [Vector3(0.690, 0.845, 0.028), Vector3(0.800, 0.865, 0.028)], [Vector2(0.62, 0.785), Vector2(0.575, 0.885), Vector2(0.80, 0.935), Vector2(1.0, 0.980)], 0.018)
		var side := PackedVector2Array([Vector2(z - 0.1, 0.96), Vector2(z + 0.30, 1.01), Vector2(z + 0.62, 1.06), Vector2(z + 0.50, 0.97), Vector2(z + 0.28, 0.87), Vector2(z - 0.1, 0.80)])
		fill(SIDES, Geometry2D.offset_polygon(side, 0.008)[0], GAP)
		fill(SIDES, side, HOUSING)
		line(SIDES, [Vector2(z + 0.05, 0.965), Vector2(z + 0.30, 0.99), Vector2(z + 0.52, 1.03)], LED, 0.014)
		# Tail: one big door, upright lamps beside the window.
		var e := 2.60
		line(REAR, [Vector2(-0.05, 0.60), Vector2(0.80, 0.60), Vector2(0.80, 2.18)], GAP, 0.012)
		fill(REAR, box(-0.05, 0.31, 0.705, 0.86), SHADE)
		fill(REAR, box(-0.05, 0.60, 0.98, 1.012), CHROME)
		fill(REAR, box(0.83, 1.05, 0.98, 1.62), RED)
		fill(REAR, box(0.862, 0.90, 1.02, 1.58), RED_BULB)
		fill(REAR, box(0.83, 1.05, 0.935, 0.975), AMBER)
		fill(SIDES, box(e - 0.16, e + 0.04, 0.98, 1.62), RED)
		fill(REAR, box(-0.05, 1.1, 0.0, 0.30), PLASTIC)
		fill(REAR, box(0.66, 0.90, 0.40, 0.430), RED)

	func _coupe_ends() -> void:
		var w := 0.97
		# Nose: three openings, thin lamps leaning back into the wings.
		fill(FRONT, [Vector2(-0.05, 0.36), Vector2(0.38, 0.36), Vector2(0.46, 0.17), Vector2(-0.05, 0.17)], DARK)
		fill(FRONT, [Vector2(0.50, 0.40), Vector2(0.88, 0.47), Vector2(0.88, 0.22), Vector2(0.56, 0.17)], DARK)
		line(FRONT, [Vector2(0.53, 0.30), Vector2(0.87, 0.35)], PIANO, 0.022)
		fill(FRONT, box(-0.05, w, 0.0, 0.155), PIANO)
		_lamp([Vector2(0.50, 0.500), Vector2(0.76, 0.600), Vector2(1.0, 0.690), Vector2(1.0, 0.600), Vector2(0.74, 0.505), Vector2(0.56, 0.465)], [Vector3(0.700, 0.535, 0.019)], [Vector2(0.53, 0.495), Vector2(0.76, 0.582), Vector2(0.98, 0.665)], 0.016)
		for view: int in [TOP, SIDES]:
			var z := -2.27
			if view == TOP: # they are seen from above too
				fill(TOP, [Vector2(z + 0.10, 0.62), Vector2(z + 0.56, 0.86), Vector2(z + 0.50, 0.92), Vector2(z + 0.02, 0.74)], HOUSING)
				line(TOP, [Vector2(z + 0.12, 0.66), Vector2(z + 0.50, 0.88)], LED, 0.016)
			else:
				fill(SIDES, [Vector2(z - 0.1, 0.66), Vector2(z + 0.56, 0.735), Vector2(z + 0.42, 0.66), Vector2(z - 0.1, 0.52)], HOUSING)
				line(SIDES, [Vector2(z + 0.05, 0.63), Vector2(z + 0.48, 0.712)], LED, 0.014)
		# Air scoop behind the door.
		fill(SIDES, [Vector2(0.70, 0.70), Vector2(0.98, 0.76), Vector2(0.90, 0.42), Vector2(0.78, 0.40)], DARK)
		line(TOP, [Vector2(-2.05, 0.42), Vector2(-1.05, 0.62)], SEAM, 0.05)
		for i in 5: # slats over the engine
			line(TOP, [Vector2(0.98 + i * 0.13, -0.05), Vector2(0.98 + i * 0.13, 0.44)], PIANO, 0.050)
		# Tail: a black band with one thin red line through it, a deep diffuser.
		fill(REAR, [Vector2(-0.05, 0.865), Vector2(0.82, 0.86), Vector2(1.0, 0.84), Vector2(1.0, 0.72), Vector2(-0.05, 0.70)], PIANO)
		line(REAR, [Vector2(-0.05, 0.795), Vector2(0.60, 0.795), Vector2(0.92, 0.805)], RED_BULB, 0.018)
		line(REAR, [Vector2(0.60, 0.768), Vector2(0.86, 0.775)], RED_BULB, 0.014)
		fill(SIDES, [Vector2(2.31, 0.84), Vector2(2.02, 0.84), Vector2(2.10, 0.74), Vector2(2.31, 0.73)], PIANO)
		line(SIDES, [Vector2(2.31, 0.800), Vector2(2.07, 0.805)], RED_BULB, 0.016)
		fill(REAR, [Vector2(-0.05, 0.345), Vector2(0.66, 0.345), Vector2(0.80, 0.25), Vector2(w, 0.22), Vector2(w, 0.0), Vector2(-0.05, 0.0)], PIANO)
		fill(REAR, box(-0.05, 0.31, 0.36, 0.485), SHADE)
		fill(REAR, box(0.68, 0.88, 0.40, 0.424), RED)

	## A blue band from nose to tail, and three letters under it and wherever else one looks.
	func _patrol() -> void:
		var tall: bool = shape.kind == "patrol_suv"
		var form := shape.form
		var e: float = shape.size.length * 0.5
		var band := PackedVector2Array()
		var back := PackedVector2Array()
		for i in 21:
			var z := lerpf(-e + 0.52, e - 0.46, i / 20.0)
			band.append(Vector2(z, shape.belt(z) - 0.045))
			back.append(Vector2(z, shape.belt(z) - (0.185 if tall else 0.165)))
		back.reverse()
		band.append_array(back)
		for part in Geometry2D.offset_polygon(band, 0.0):
			fill(SIDES, part, MARK)
		var line_y := 0.40 if tall else 0.265
		fill(SIDES, box(shape.size.front_axle + form.arch + 0.10, shape.size.front_axle + shape.size.wheelbase - form.arch - 0.10, form.sill + 0.13, form.sill + 0.165), MARK)
		for z: float in [form.pillars[0] - 0.17, shape.size.front_axle + shape.size.wheelbase - 0.14]: # the handles again, over the band
			var y := shape.belt(z) - 0.115
			fill(SIDES, box(z - 0.10, z + 0.10, y - 0.030, y - 0.004), GAP)
			fill(SIDES, box(z - 0.105, z + 0.105, y - 0.010, y + 0.016), SHINE)
		_letters(-0.42, shape.belt(0.0) - (0.505 if tall else 0.455), 0.33 if tall else 0.29)
		var spot: Vector2 = shape.corner.letters
		draw_rect(Rect2(spot, Vector2(304, 120)), _ink(PAINT))
		draw_string(face, spot + Vector2(2, 104), "ДПС", HORIZONTAL_ALIGNMENT_CENTER, 300, 128, _ink(MARK))

	## On both sides, round `z`, the right way round on each.
	func _letters(z: float, y: float, tall: float) -> void:
		for view: int in [RIGHT, LEFT]:
			var points := roundi(tall * shape.grain[view] * 1.38)
			var wide := face.get_string_size("ДПС", HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
			draw_set_transform(shape.spot(view, Vector2(z, y)), 0.0, Vector2(-1, 1) if view == RIGHT else Vector2.ONE)
			draw_string(face, Vector2(-wide * 0.5, 0), "ДПС", HORIZONTAL_ALIGNMENT_LEFT, -1, points, _ink(MARK))
			draw_set_transform(Vector2.ZERO)


# --- To look at ---------------------------------------------------------------------

func demo() -> Array:
	KitEscort.clock = 0.02 # pictures need lamps that burn: every other car starts half a beat later
	var z := -8.0
	var i := 0
	for kind: String in ["box_offroader", "big_saloon", "low_coupe", "big_suv", "estate_dark", "escort_van", "long_saloon", "box_offroader", "low_coupe", "big_suv", "big_saloon", "low_coupe"]:
		parked(kind, Transform3D(Basis(Vector3.UP, 0.02 * (i % 3 - 1)), Vector3(5.4, 0, z - CARS[kind].length * 0.5)), {"seed": 3 + i})
		z -= CARS[kind].length + 1.1
		i += 1
	put("patrol_saloon", Transform3D(Basis.IDENTITY, Vector3(-5.6, 0, -12.0)), {"seed": 2})
	put("patrol_suv", Transform3D(Basis.IDENTITY, Vector3(-5.6, 0, -20.0)), {"seed": 5, "flash": true})
	var at := -110.0
	var pattern: Texture2D = null
	if DisplayServer.get_name() != "headless":
		var game: Object = load("res://night_drive/night_drive.gd").new()
		pattern = game._beam_pattern()
		game.free()
	for k in MOTORCADE.size():
		var kind: String = MOTORCADE[k]
		var node := Node3D.new()
		node.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, at))
		town.home(node.position).add_child(node)
		var look := EscortLook.new(self, node, kind, 0.09 + k * 0.11, pattern, {"flash": true})
		look.show_at(Transform3D.IDENTITY, 1.0, k * 0.4)
		(look.node.get_child(0).get_node("flash") as Flashes).offset = k % 2 * 0.5
		at -= CARS[kind].length * 0.5 + CARS[MOTORCADE[mini(k + 1, 5)]].length * 0.5 + 7.0
	return [
		["cade_front", Vector3(1.6, 1.15, -78), Vector3(0, 1.0, -120)],
		["cade_far", Vector3(1.9, 1.15, -12), Vector3(0, 1.4, -120)],
		["cade_side", Vector3(4.9, 1.15, -110.5), Vector3(0, 0.85, -110)],
		["limo_side", Vector3(5.2, 1.15, -122.6), Vector3(0, 0.75, -122.9)],
		["limo_front", Vector3(2.7, 1.15, -114.8), Vector3(0, 0.8, -121)],
		["limo_back", Vector3(3.2, 1.15, -130.2), Vector3(0, 0.8, -124)],
		["box_front", Vector3(2.4, 1.15, -143.0), Vector3(0, 0.95, -148)],
		["cade_back", Vector3(2.2, 1.15, -192), Vector3(0, 1.0, -160)],
		["box_park", Vector3(1.6, 1.15, -3.0), Vector3(5.4, 0.95, -10.4)],
		["box_back", Vector3(2.0, 1.15, -57.4), Vector3(5.4, 0.95, -51.5)],
		["saloon", Vector3(1.4, 1.15, -9.8), Vector3(5.4, 0.75, -16)],
		["coupe", Vector3(1.8, 1.15, -17.8), Vector3(5.4, 0.65, -22.0)],
		["suv", Vector3(1.2, 1.15, -23.4), Vector3(5.4, 0.9, -28.6)],
		["estate", Vector3(1.2, 1.15, -39.4), Vector3(5.4, 0.7, -34.6)],
		["van", Vector3(0.8, 1.15, -35.8), Vector3(5.4, 1.1, -41.4)],
		["limo_park", Vector3(0.4, 1.15, -42.5), Vector3(5.4, 0.8, -48.0)],
		["patrol", Vector3(-1.2, 1.15, -5.4), Vector3(-5.6, 0.9, -12)],
		["patrol_suv", Vector3(-0.8, 1.15, -26.2), Vector3(-5.6, 1.0, -20)],
	]
