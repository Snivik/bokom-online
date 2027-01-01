class_name KitVehicles
extends RefCounted
## The vehicles of a Moscow street today, built from code: electric buses, taxis,
## modern cars, vans and snow ploughs. Each kind is one mesh and one drawn picture
## of all its panels, so a whole row of parked cars costs a few draw calls.
## -Z is forward, the origin is on the ground in the middle, as in CarKit.

enum {RIGHT, LEFT, FRONT, REAR, TOP, SIDES} # views in a vehicle's picture; SIDES draws both sides

const NEAR := 46.0 # beyond this the cheap mesh takes over
const FAR := 230.0
const LARGE := ["electrobus", "truck", "skip_lorry"] # seen from further away

## Metres. `front_axle` is its z; the rear one is `wheelbase` further back.
## `head` and `tail` are the middles of the right-hand lamps.
const SIZES := {
	"sedan": {"length": 4.42, "width": 1.73, "height": 1.47, "wheelbase": 2.60, "wheel": 0.310, "tyre": 0.20, "front_axle": -1.37, "head": Vector3(0.64, 0.68, -2.10), "tail": Vector3(0.68, 0.83, 2.10)},
	"taxi": {"length": 4.84, "width": 1.84, "height": 1.46, "wheelbase": 2.82, "wheel": 0.330, "tyre": 0.21, "front_axle": -1.49, "head": Vector3(0.68, 0.68, -2.31), "tail": Vector3(0.70, 0.86, 2.32)},
	"hatch": {"length": 3.98, "width": 1.70, "height": 1.50, "wheelbase": 2.50, "wheel": 0.300, "tyre": 0.19, "front_axle": -1.20, "head": Vector3(0.62, 0.70, -1.88), "tail": Vector3(0.70, 0.90, 1.90)},
	"crossover": {"length": 4.40, "width": 1.81, "height": 1.68, "wheelbase": 2.64, "wheel": 0.350, "tyre": 0.22, "front_axle": -1.34, "head": Vector3(0.68, 0.86, -2.09), "tail": Vector3(0.74, 0.98, 2.10)},
	"suv": {"length": 4.90, "width": 1.96, "height": 1.84, "wheelbase": 2.84, "wheel": 0.385, "tyre": 0.25, "front_axle": -1.50, "head": Vector3(0.74, 0.96, -2.34), "tail": Vector3(0.82, 1.08, 2.36)},
	"van": {"length": 5.95, "width": 2.05, "height": 2.68, "wheelbase": 3.66, "wheel": 0.345, "tyre": 0.21, "front_axle": -2.02, "head": Vector3(0.80, 0.98, -2.84), "tail": Vector3(0.94, 1.05, 2.96)},
	"van_parcel": {"length": 5.95, "width": 2.05, "height": 2.68, "wheelbase": 3.66, "wheel": 0.345, "tyre": 0.21, "front_axle": -2.02, "head": Vector3(0.80, 0.98, -2.84), "tail": Vector3(0.94, 1.05, 2.96)},
	"electrobus": {"length": 12.0, "width": 2.55, "height": 3.38, "wheelbase": 5.98, "wheel": 0.480, "tyre": 0.29, "front_axle": -3.28, "head": Vector3(0.93, 0.72, -5.94), "tail": Vector3(1.08, 1.10, 5.98)},
	"truck": {"length": 8.70, "width": 2.50, "height": 3.18, "wheelbase": 5.00, "wheel": 0.500, "tyre": 0.30, "front_axle": -2.42, "head": Vector3(0.72, 1.60, -3.46), "tail": Vector3(1.00, 0.95, 4.22),
		"flash": [Vector3(-0.48, 3.09, -2.62), Vector3(0.48, 3.09, -2.62), Vector3(-1.10, 2.80, 3.90)]},
	"skip_lorry": {"length": 7.60, "width": 2.50, "height": 3.18, "wheelbase": 5.00, "wheel": 0.500, "tyre": 0.30, "front_axle": -2.42, "head": Vector3(0.88, 0.93, -3.32), "tail": Vector3(1.00, 0.95, 4.22)},
}

## The lines of each body. `plan`, `belt` and `top` run from nose to tail: half
## width, bottom of the windows, and the middle of bonnet, screens and roof. A
## point given twice is a crease. `flank`, `nose` and `stern` say how far the body
## is drawn in at a height, from 0 at the sill to 1 at the belt.
const FORMS := {
	"sedan": {
		"plan": [Vector2(-2.21, 0.0), Vector2(-2.205, 0.25), Vector2(-2.175, 0.48), Vector2(-2.11, 0.665), Vector2(-1.99, 0.785), Vector2(-1.82, 0.843), Vector2(-1.37, 0.862), Vector2(-0.6, 0.865), Vector2(0.6, 0.865), Vector2(1.23, 0.858), Vector2(1.72, 0.838), Vector2(1.95, 0.79), Vector2(2.09, 0.69), Vector2(2.17, 0.50), Vector2(2.205, 0.26), Vector2(2.21, 0.0)],
		"belt": [Vector2(-2.21, 0.70), Vector2(-2.0, 0.755), Vector2(-1.75, 0.82), Vector2(-1.3, 0.885), Vector2(-0.9, 0.915), Vector2(0.0, 0.935), Vector2(1.0, 0.965), Vector2(1.6, 0.99), Vector2(2.05, 1.0), Vector2(2.21, 0.99)],
		"top": [Vector2(-2.21, 0.70), Vector2(-2.05, 0.795), Vector2(-1.85, 0.865), Vector2(-1.5, 0.93), Vector2(-1.12, 0.975), Vector2(-1.12, 0.975), Vector2(-0.75, 1.195), Vector2(-0.36, 1.385), Vector2(-0.36, 1.385), Vector2(-0.1, 1.44), Vector2(0.3, 1.47), Vector2(0.75, 1.445), Vector2(1.05, 1.385), Vector2(1.05, 1.385), Vector2(1.36, 1.23), Vector2(1.68, 1.065), Vector2(1.68, 1.065), Vector2(1.9, 1.05), Vector2(2.12, 1.045), Vector2(2.21, 0.99)],
		"screens": [-1.12, -0.36, 1.05, 1.68], "glass": [1.50, 0.98], "pillars": [0.04, 1.02], "sill": 0.19, "arch": 0.365,
		"lean": 0.40, "crown": 0.05, "face": "low"},
	"taxi": {
		"plan": [Vector2(-2.42, 0.0), Vector2(-2.413, 0.28), Vector2(-2.38, 0.53), Vector2(-2.30, 0.725), Vector2(-2.17, 0.845), Vector2(-1.97, 0.90), Vector2(-1.49, 0.918), Vector2(-0.6, 0.92), Vector2(0.6, 0.92), Vector2(1.33, 0.915), Vector2(1.86, 0.89), Vector2(2.12, 0.84), Vector2(2.28, 0.74), Vector2(2.375, 0.54), Vector2(2.413, 0.28), Vector2(2.42, 0.0)],
		"belt": [Vector2(-2.42, 0.69), Vector2(-2.2, 0.745), Vector2(-1.9, 0.815), Vector2(-1.4, 0.88), Vector2(-0.9, 0.915), Vector2(0.0, 0.94), Vector2(1.0, 0.975), Vector2(1.7, 1.005), Vector2(2.2, 1.02), Vector2(2.42, 1.01)],
		"top": [Vector2(-2.42, 0.69), Vector2(-2.26, 0.785), Vector2(-2.0, 0.86), Vector2(-1.6, 0.925), Vector2(-1.14, 0.98), Vector2(-1.14, 0.98), Vector2(-0.72, 1.205), Vector2(-0.28, 1.39), Vector2(-0.28, 1.39), Vector2(0.0, 1.44), Vector2(0.4, 1.46), Vector2(0.85, 1.43), Vector2(1.15, 1.37), Vector2(1.15, 1.37), Vector2(1.55, 1.215), Vector2(1.96, 1.075), Vector2(1.96, 1.075), Vector2(2.12, 1.065), Vector2(2.33, 1.07), Vector2(2.42, 1.01)],
		"screens": [-1.14, -0.28, 1.15, 1.96], "glass": [1.78, 1.18], "pillars": [0.13, 1.14], "sill": 0.18, "arch": 0.39,
		"lean": 0.42, "crown": 0.05, "face": "wide"},
	"hatch": {
		"plan": [Vector2(-1.99, 0.0), Vector2(-1.985, 0.24), Vector2(-1.95, 0.47), Vector2(-1.88, 0.65), Vector2(-1.77, 0.765), Vector2(-1.62, 0.825), Vector2(-1.2, 0.845), Vector2(-0.5, 0.85), Vector2(0.6, 0.85), Vector2(1.3, 0.845), Vector2(1.66, 0.825), Vector2(1.84, 0.775), Vector2(1.93, 0.68), Vector2(1.975, 0.48), Vector2(1.988, 0.25), Vector2(1.99, 0.0)],
		"belt": [Vector2(-1.99, 0.72), Vector2(-1.8, 0.775), Vector2(-1.55, 0.835), Vector2(-1.1, 0.905), Vector2(-0.7, 0.935), Vector2(0.0, 0.955), Vector2(0.9, 0.99), Vector2(1.5, 1.02), Vector2(1.99, 1.01)],
		"top": [Vector2(-1.99, 0.72), Vector2(-1.84, 0.815), Vector2(-1.65, 0.885), Vector2(-1.35, 0.945), Vector2(-1.02, 0.99), Vector2(-1.02, 0.99), Vector2(-0.68, 1.20), Vector2(-0.30, 1.41), Vector2(-0.30, 1.41), Vector2(0.0, 1.475), Vector2(0.4, 1.50), Vector2(1.0, 1.475), Vector2(1.44, 1.42), Vector2(1.44, 1.42), Vector2(1.60, 1.27), Vector2(1.80, 1.05), Vector2(1.80, 1.05), Vector2(1.93, 1.03), Vector2(1.99, 1.01)],
		"screens": [-1.02, -0.30, 1.47, 1.80], "glass": [1.42, 1.22], "pillars": [0.12, 0.98], "sill": 0.19, "arch": 0.355,
		"lean": 0.36, "crown": 0.05, "face": "low"},
	"crossover": {
		"plan": [Vector2(-2.20, 0.0), Vector2(-2.19, 0.28), Vector2(-2.155, 0.53), Vector2(-2.08, 0.71), Vector2(-1.96, 0.825), Vector2(-1.78, 0.88), Vector2(-1.34, 0.90), Vector2(-0.6, 0.905), Vector2(0.6, 0.905), Vector2(1.30, 0.90), Vector2(1.78, 0.88), Vector2(2.0, 0.835), Vector2(2.11, 0.735), Vector2(2.17, 0.53), Vector2(2.195, 0.28), Vector2(2.20, 0.0)],
		"belt": [Vector2(-2.20, 0.90), Vector2(-2.0, 0.945), Vector2(-1.7, 0.995), Vector2(-1.2, 1.045), Vector2(-0.8, 1.06), Vector2(0.0, 1.075), Vector2(1.0, 1.11), Vector2(1.7, 1.15), Vector2(2.20, 1.13)],
		"top": [Vector2(-2.20, 0.90), Vector2(-2.05, 0.995), Vector2(-1.8, 1.05), Vector2(-1.5, 1.09), Vector2(-1.13, 1.125), Vector2(-1.13, 1.125), Vector2(-0.80, 1.355), Vector2(-0.44, 1.575), Vector2(-0.44, 1.575), Vector2(-0.1, 1.645), Vector2(0.4, 1.68), Vector2(1.1, 1.665), Vector2(1.62, 1.61), Vector2(1.62, 1.61), Vector2(1.80, 1.42), Vector2(1.99, 1.19), Vector2(1.99, 1.19), Vector2(2.12, 1.165), Vector2(2.20, 1.13)],
		"screens": [-1.13, -0.44, 1.65, 1.99], "glass": [1.62, 1.40], "pillars": [0.08, 1.02], "sill": 0.26, "arch": 0.415,
		"lean": 0.33, "crown": 0.05, "face": "tall", "cladding": 0.13},
	"suv": {
		"plan": [Vector2(-2.45, 0.0), Vector2(-2.44, 0.32), Vector2(-2.41, 0.60), Vector2(-2.34, 0.80), Vector2(-2.21, 0.915), Vector2(-2.02, 0.96), Vector2(-1.50, 0.975), Vector2(-0.6, 0.98), Vector2(0.8, 0.98), Vector2(1.34, 0.975), Vector2(1.95, 0.96), Vector2(2.24, 0.92), Vector2(2.37, 0.83), Vector2(2.43, 0.60), Vector2(2.445, 0.32), Vector2(2.45, 0.0)],
		"belt": [Vector2(-2.45, 1.03), Vector2(-2.2, 1.075), Vector2(-1.8, 1.12), Vector2(-1.2, 1.15), Vector2(-0.8, 1.16), Vector2(0.0, 1.17), Vector2(1.2, 1.19), Vector2(2.0, 1.21), Vector2(2.45, 1.20)],
		"top": [Vector2(-2.45, 1.03), Vector2(-2.30, 1.13), Vector2(-2.0, 1.185), Vector2(-1.6, 1.215), Vector2(-1.16, 1.235), Vector2(-1.16, 1.235), Vector2(-0.88, 1.48), Vector2(-0.56, 1.72), Vector2(-0.56, 1.72), Vector2(-0.2, 1.80), Vector2(0.4, 1.84), Vector2(1.4, 1.83), Vector2(2.06, 1.785), Vector2(2.06, 1.785), Vector2(2.18, 1.56), Vector2(2.30, 1.25), Vector2(2.30, 1.25), Vector2(2.38, 1.235), Vector2(2.45, 1.20)],
		"screens": [-1.16, -0.56, 2.08, 2.30], "glass": [2.10, 1.94], "pillars": [0.06, 1.06], "sill": 0.30, "arch": 0.455,
		"lean": 0.27, "crown": 0.05, "face": "tall", "cladding": 0.05},
	"van": {
		"plan": [Vector2(-2.975, 0.0), Vector2(-2.965, 0.32), Vector2(-2.925, 0.62), Vector2(-2.83, 0.83), Vector2(-2.66, 0.945), Vector2(-2.45, 0.99), Vector2(-2.02, 1.012), Vector2(-1.3, 1.02), Vector2(1.6, 1.02), Vector2(2.4, 1.015), Vector2(2.80, 1.005), Vector2(2.90, 0.985), Vector2(2.945, 0.93), Vector2(2.965, 0.80), Vector2(2.972, 0.45), Vector2(2.975, 0.0)],
		"belt": [Vector2(-2.975, 0.98), Vector2(-2.75, 1.05), Vector2(-2.45, 1.13), Vector2(-2.05, 1.20), Vector2(-1.5, 1.22), Vector2(2.975, 1.22)],
		"top": [Vector2(-2.975, 0.98), Vector2(-2.86, 1.09), Vector2(-2.62, 1.20), Vector2(-2.34, 1.30), Vector2(-2.34, 1.30), Vector2(-1.96, 1.74), Vector2(-1.58, 2.17), Vector2(-1.58, 2.17), Vector2(-1.36, 2.42), Vector2(-1.05, 2.60), Vector2(-0.6, 2.665), Vector2(0.4, 2.68), Vector2(1.6, 2.68), Vector2(2.78, 2.66), Vector2(2.89, 2.60), Vector2(2.89, 2.60), Vector2(2.945, 1.40), Vector2(2.975, 1.22)],
		"flank": [Vector2(0.0, 0.05), Vector2(0.10, 0.015), Vector2(0.35, 0.0), Vector2(0.55, 0.012), Vector2(0.8, 0.0), Vector2(1.0, 0.006)],
		"stern": [Vector2(0.0, 0.03), Vector2(0.12, 0.0), Vector2(0.30, 0.0), Vector2(0.36, 0.02), Vector2(1.0, 0.02)],
		"screens": [-2.34, -1.58], "glass": [-0.98, -1.02], "glass_top": 2.02, "pillars": [-1.0], "sill": 0.30, "arch": 0.415, "ledge": 0.004,
		"lean": 0.075, "crown": 0.06, "round": 0.13, "face": "van", "grain": 200.0, "plate_front": 0.50, "plate_back": 0.62, "snow": 1.1, "mud": 1.15},
	"electrobus": {
		"plan": [Vector2(-6.0, 0.0), Vector2(-5.985, 0.45), Vector2(-5.94, 0.82), Vector2(-5.84, 1.07), Vector2(-5.66, 1.21), Vector2(-5.36, 1.265), Vector2(-3.28, 1.275), Vector2(0.0, 1.275), Vector2(2.7, 1.275), Vector2(5.45, 1.27), Vector2(5.72, 1.25), Vector2(5.88, 1.19), Vector2(5.96, 1.07), Vector2(5.985, 0.82), Vector2(5.995, 0.45), Vector2(6.0, 0.0)],
		"belt": [Vector2(-6.0, 2.84), Vector2(6.0, 2.84)],
		"top": [Vector2(-6.0, 2.84), Vector2(-5.70, 2.90), Vector2(-5.35, 2.98), Vector2(-4.9, 3.02), Vector2(-1.4, 3.02), Vector2(-0.4, 3.02), Vector2(0.6, 3.02), Vector2(1.5, 3.02), Vector2(4.4, 3.02), Vector2(5.3, 3.02), Vector2(5.7, 2.97), Vector2(6.0, 2.84)],
		"rise": [0.0, 0.03, 0.10, 0.24, 0.28, 0.60, 0.87, 0.93, 1.0], "rise_far": [0.0, 0.10, 0.28, 0.87, 1.0],
		"flank": [Vector2(0.0, 0.05), Vector2(0.03, 0.018), Vector2(0.10, 0.0), Vector2(0.28, 0.0), Vector2(0.60, 0.012), Vector2(0.87, 0.045), Vector2(1.0, 0.085)],
		"nose": [Vector2(0.0, 0.08), Vector2(0.05, 0.02), Vector2(0.18, 0.0), Vector2(0.28, 0.01), Vector2(0.60, 0.075), Vector2(0.87, 0.175), Vector2(1.0, 0.25)],
		"stern": [Vector2(0.0, 0.10), Vector2(0.10, 0.0), Vector2(0.5, 0.015), Vector2(1.0, 0.09)],
		"screens": [], "sill": 0.30, "arch": 0.60, "lean": 0.9, "crown": 0.06, "round": 0.15, "face": "bus", "two_sides": true, "snow": 0.8, "mud": 1.05,
		"plate_front": 0.42, "plate_back": 0.62},
	"truck": {
		"plan": [Vector2(-3.36, 0.0), Vector2(-3.35, 0.45), Vector2(-3.32, 0.82), Vector2(-3.24, 1.06), Vector2(-3.10, 1.19), Vector2(-2.90, 1.235), Vector2(-2.42, 1.245), Vector2(-2.0, 1.245), Vector2(-1.62, 1.24), Vector2(-1.52, 1.22), Vector2(-1.47, 1.15), Vector2(-1.45, 0.95), Vector2(-1.445, 0.5), Vector2(-1.44, 0.0)],
		"belt": [Vector2(-3.36, 1.72), Vector2(-1.44, 1.72)],
		"top": [Vector2(-3.36, 1.72), Vector2(-3.29, 1.80), Vector2(-3.29, 1.80), Vector2(-3.19, 2.22), Vector2(-3.07, 2.66), Vector2(-3.07, 2.66), Vector2(-2.90, 2.84), Vector2(-2.6, 2.93), Vector2(-2.0, 2.94), Vector2(-1.60, 2.90), Vector2(-1.52, 2.82), Vector2(-1.52, 2.82), Vector2(-1.46, 1.80), Vector2(-1.44, 1.72)],
		"flank": [Vector2(0.0, 0.03), Vector2(0.08, 0.0), Vector2(0.7, 0.0), Vector2(1.0, 0.010)],
		"nose": [Vector2(0.0, 0.03), Vector2(0.08, 0.0), Vector2(0.38, 0.0), Vector2(0.42, 0.035), Vector2(1.0, 0.055)],
		"stern": [Vector2(0.0, 0.0), Vector2(1.0, 0.0)],
		"screens": [-3.29, -3.07], "glass": [-2.02, -2.05], "glass_top": 2.52, "pillars": [], "sill": 0.55, "arch": 0.66, "ledge": 0.006,
		"lean": 0.12, "crown": 0.06, "round": 0.14, "face": "truck", "grain": 150.0, "snow": 0.8, "mud": 1.5, "plate_front": 0.70, "long": 8.70},
}
const LIKE := {"van_parcel": "van", "skip_lorry": "truck"} # the same body or cab
const FLANK := [Vector2(0.0, 0.075), Vector2(0.10, 0.022), Vector2(0.28, 0.012), Vector2(0.46, 0.026), Vector2(0.66, 0.006), Vector2(0.82, 0.0), Vector2(1.0, 0.042)]
const NOSE := [Vector2(0.0, 0.10), Vector2(0.12, 0.030), Vector2(0.42, 0.0), Vector2(0.55, 0.012), Vector2(0.80, 0.045), Vector2(1.0, 0.105)]
const STERN := [Vector2(0.0, 0.12), Vector2(0.14, 0.035), Vector2(0.42, 0.0), Vector2(0.52, 0.028), Vector2(0.80, 0.036), Vector2(0.95, 0.045), Vector2(1.0, 0.065)]
const RISE := [0.0, 0.12, 0.28, 0.46, 0.66, 0.84, 1.0] # rows of the flank
const RISE_FAR := [0.0, 0.30, 0.80, 1.0]
const LOAF := [0.0, 0.0, 0.0, 0.06, 0.70, 0.97, 1.02, 1.0] # share of the snow on each row above the belt

## What things are made of: colour, then how (paint, smoothness, lamp).
const PAINT := [Color(1, 1, 1), Color(1, 0.72, 0)]
const SHADE := [Color(0.62, 0.62, 0.62), Color(1, 0.66, 0)]
const GAP := [Color(0.07, 0.07, 0.07), Color(0.12, 0.2, 0)]
const SHINE := [Color(1, 1, 1), Color(1, 0.86, 0)]
const GLASS := [Color(0.075, 0.082, 0.09), Color(0, 1, 0)]
const SEAT := [Color(0.13, 0.13, 0.135), Color(0, 1, 0)]
const PIANO := [Color(0.05, 0.05, 0.055), Color(0, 0.86, 0)]
const PLASTIC := [Color(0.15, 0.15, 0.155), Color(0, 0.42, 0)]
const DARK := [Color(0.05, 0.05, 0.05), Color(0, 0.1, 0)]
const CHROME := [Color(0.72, 0.73, 0.75), Color(0, 0.84, 0)]
const HOUSING := [Color(0.22, 0.23, 0.25), Color(0, 0.88, 0.10)]
const BULB := [Color(0.78, 0.80, 0.84), Color(0, 0.88, 1)]
const RED := [Color(0.42, 0.02, 0.02), Color(0, 0.86, 0.45)]
const RED_BULB := [Color(0.80, 0.04, 0.03), Color(0, 0.86, 1)]
const AMBER := [Color(0.62, 0.27, 0.04), Color(0, 0.86, 1)]
const RUBBER := [Color(0.13, 0.13, 0.135), Color(0, 0.12, 0)]
const ALLOY := [Color(0.50, 0.51, 0.53), Color(0, 0.6, 0)]
const WHITE := [Color(0.93, 0.93, 0.92), Color(0, 0.5, 0)]
const INK := [Color(0.05, 0.05, 0.05), Color(0, 0.4, 0)]
const STEEL := [Color(0.42, 0.42, 0.43), Color(0, 0.45, 0)]
const BLUE := [Color(0.03, 0.16, 0.42), Color(0, 0.7, 0)]
const CLOTH := [Color(0.10, 0.27, 0.62), Color(0, 0.1, 0)]
const POLE := [Color(0.98, 0.72, 0.08), Color(0, 0.6, 0)]
const FLOOR := [Color(0.42, 0.43, 0.46), Color(0, 0.3, 0)]
const SKIN := [Color(0.66, 0.48, 0.38), Color(0, 0.3, 0)]
const COATS := [[Color(0.16, 0.17, 0.21), Color(0, 0.1, 0)], [Color(0.42, 0.13, 0.13), Color(0, 0.1, 0)], [Color(0.30, 0.33, 0.24), Color(0, 0.1, 0)]]
const FELT := [Color(0.24, 0.20, 0.19), Color(0, 0.1, 0)]
const BEACON := [Color(1.0, 0.45, 0.02), Color(0, 0.8, 1)]
const LAMP_WHITE := [Color(1.0, 0.97, 0.9), Color(0, 0.8, 1)]
const SWATCHES := {"dark": DARK, "rubber": RUBBER, "plastic": PLASTIC, "paint": PAINT, "chrome": CHROME, "white": WHITE, "ink": INK, "steel": STEEL, "blue": BLUE, "cloth": CLOTH,
	"pole": POLE, "floor": FLOOR, "skin": SKIN, "coat0": COATS[0], "coat1": COATS[1], "coat2": COATS[2], "felt": FELT, "beacon": BEACON, "white_lamp": LAMP_WHITE, "red": RED_BULB, "deep": [Color(0.80, 0.80, 0.80), Color(1, 0.55, 0)]}
## Route boards of the buses: number and where it goes.
static var routes := [["т47", "Белорусская"], ["м1", "Беговая"], ["22", "Ул. 1905 года"], ["105", "Динамо"]] # four buses, and where they go. Films use invented ones

## Today's paints: white, black, graphite, silver, dark blue, white, black, brown, dark red, grey green.
const PAINTS := [Color(0.60, 0.60, 0.58), Color(0.008, 0.008, 0.009), Color(0.060, 0.063, 0.068), Color(0.30, 0.31, 0.32), Color(0.010, 0.024, 0.080), Color(0.58, 0.58, 0.57), Color(0.012, 0.012, 0.013), Color(0.085, 0.055, 0.035), Color(0.150, 0.010, 0.012), Color(0.075, 0.090, 0.080)]
const OWN_PAINT := {"taxi": Color(0.80, 0.44, 0.006), "van": Color(0.58, 0.58, 0.565), "van_parcel": Color(0.58, 0.58, 0.565), "electrobus": Color(0.008, 0.115, 0.56), "truck": Color(0.62, 0.150, 0.008), "skip_lorry": Color(0.62, 0.150, 0.008)}

static var _shapes := {} # kind -> Shape

var town: Town
var _materials := {} # kind -> ShaderMaterial
var _waiting := {} # kind -> cell -> Array of [place, colour, custom]


func _init(on: Town) -> void:
	town = on
	if not town.plates:
		town.plates = load("res://car/plates.png")


## A standing vehicle. Options: `seed`, `snow` (0 driven today, 1 buried), `paint`,
## `dirt` (0 to 1), `lit` (0 to 1, lamps on).
func parked(kind: String, place: Transform3D, options := {}) -> void:
	var state := _state(kind, options, hash(Vector3i(place.origin * 8.0)))
	town.taken.note("car", kind, outline(kind, place), 0.0, SIZES[kind].height)
	var cell := Vector2i((Vector2(place.origin.x, place.origin.z) / Town.CELL).floor())
	(_waiting.get_or_add(kind, {}) as Dictionary).get_or_add(cell, []).append([place, state[0], state[1]])


static func outline(kind: String, place: Transform3D, grow := Vector2.ZERO) -> PackedVector2Array:
	return Taken.patch(place, Rect2(-SIZES[kind].width * 0.5, -SIZES[kind].length * 0.5, SIZES[kind].width, SIZES[kind].length).grow_individual(grow.x, grow.y, grow.x, grow.y))


## One vehicle that can drive. Its children are "body", "far" and the hubs
## "wheel_fl", "wheel_fr", "wheel_bl", "wheel_br": turn them about x to roll and
## the front ones about y to steer. show_lamps() switches the lamps.
func moving(kind: String, options := {}) -> Node3D:
	var state := _state(kind, options, 1)
	var shape := _shape(kind)
	var node := Node3D.new()
	node.name = kind
	var parts := {"body": shape.body, "far": shape.far}
	for part: String in parts:
		var skin := MeshInstance3D.new()
		skin.name = part
		skin.mesh = parts[part]
		skin.material_override = _material(kind)
		if part == "body":
			skin.visibility_range_end = NEAR + 14.0
		else:
			skin.visibility_range_begin = NEAR + 14.0
			skin.visibility_range_end = town.reach + 20.0
		_dress(skin, state)
		node.add_child(skin)
	for hub: Array in shape.hubs():
		var wheel := Node3D.new()
		wheel.name = hub[0]
		wheel.position = hub[1]
		node.add_child(wheel)
		var tyre := MeshInstance3D.new()
		tyre.mesh = shape.wheel
		tyre.material_override = _material(kind)
		tyre.rotation.y = 0.0 if wheel.position.x > 0.0 else PI
		tyre.visibility_range_end = NEAR + 14.0
		_dress(tyre, state)
		wheel.add_child(tyre)
	_lights(shape, [Transform3D.IDENTITY], node)
	return node


## What a vehicle throws around itself: the bus its window light, the plough its flashes.
func _lights(shape: Shape, places: Array, parent: Node3D = null) -> void:
	for place: Transform3D in places:
		var flashes := []
		for at: Vector3 in shape.beacons():
			flashes.append(place * Transform3D(Basis.IDENTITY, at))
		if flashes and not parent: # on one that drives CarLook makes them flash
			town.halo(flashes, Color(1.0, 0.45, 0.06), 2.6, 1.6, town.home(place.origin), 1.4)
		if shape.form.face == "bus":
			var glow := town.omni(place * Vector3(0, 2.6, 1.0), Color(1.0, 0.84, 0.60), 5.0, 8.0, 60.0)
			glow.light_specular = 0.0
			if parent:
				glow.reparent(parent, false)
				glow.position = Vector3(0, 2.6, 1.0)


## Lamps of a vehicle made by moving(): 0 is off; headlamps about 18, tail lamps 5 driving and 12 braking, blinkers 8.
static func show_lamps(vehicle: Node3D, head: float, tail: float, blinkers := 0.0) -> void:
	for part: String in ["body", "far"]:
		(vehicle.get_node(part) as MeshInstance3D).set_instance_shader_parameter("own_lamps", Vector3(head, tail, blinkers))


func finish() -> void:
	var heaps := {} # kind -> places where snow has been ploughed against the car
	for kind: String in _waiting:
		var shape := _shape(kind)
		for cell: Vector2i in _waiting[kind]:
			var list: Array = _waiting[kind][cell]
			for one: Array in list:
				if one[2].r > 0.6 and shape.form.has("glass"):
					heaps.get_or_add(kind, []).append(one[0])
			if shape.form.face in ["bus", "truck"]:
				_lights(shape, list.map(func(one: Array) -> Transform3D: return one[0]))
			for near: bool in [true, false]:
				var many := MultiMesh.new()
				many.transform_format = MultiMesh.TRANSFORM_3D
				many.use_colors = true
				many.use_custom_data = true
				many.mesh = shape.whole if near else shape.far
				many.instance_count = list.size()
				for i in list.size():
					many.set_instance_transform(i, list[i][0])
					many.set_instance_color(i, list[i][1])
					many.set_instance_custom_data(i, list[i][2])
				var node := MultiMeshInstance3D.new()
				node.multimesh = many
				node.material_override = _material(kind)
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				# Every car picks its own mesh in the shader, so the groups can stay large.
				var switch := NEAR * (1.6 if kind in LARGE else 1.0)
				node.set_instance_shader_parameter("own_range", Vector2(0.0, switch) if near else Vector2(switch, 9999.0))
				node.visibility_range_end = switch + Town.CELL * 0.75 if near else FAR * (1.4 if kind in LARGE else 1.0)
				if near: # its cars swap one by one, so the group as a whole must not fade
					node.visibility_range_end_margin = 0.01
				town.home((list[0][0] as Transform3D).origin).add_child(node)
	for kind: String in heaps:
		town.scatter(_shape(kind).heap(), town.shader("snowy", {"noise": town.noise, "base": Color(0.62, 0.65, 0.70), "cover": 1.0}), heaps[kind], false, 90.0)
	_waiting.clear()


## Paint with dirt, and snow, plate, seed, lamps, as the shader wants them.
func _state(kind: String, options: Dictionary, fallback: int) -> Array:
	var dice := RandomNumberGenerator.new()
	dice.seed = options.get("seed", fallback)
	var paint: Color = options.get("paint", OWN_PAINT.get(kind, PAINTS[dice.randi() % PAINTS.size()]))
	paint.a = options.get("dirt", dice.randf_range(0.65, 1.0))
	return [paint, Color(options.get("snow", 0.0), dice.randf(), dice.randf(), options.get("lit", 0.0))]


func _dress(node: MeshInstance3D, state: Array) -> void:
	var paint: Color = state[0]
	var how: Color = state[1]
	node.set_instance_shader_parameter("own_paint", Vector4(paint.r, paint.g, paint.b, paint.a))
	node.set_instance_shader_parameter("own_state", Vector4(how.r, how.g, how.b, how.a))


func _shape(kind: String) -> Shape:
	if not _shapes.has(kind):
		_shapes[kind] = Shape.new(kind)
	return _shapes[kind]


func _material(which: String) -> ShaderMaterial:
	var kind := "truck" if which == "skip_lorry" else which # one picture serves both
	if not _materials.has(kind):
		var shape := _shape(kind)
		var material := town.shader("kit_car", {"noise": town.noise, "plates": town.plates, "mud": shape.form.get("mud", 0.8)})
		var pane: ShaderMaterial = null
		if shape.form.face == "bus":
			material.set_shader_parameter("hollow", 1.0)
			material.set_shader_parameter("wash", 0.09)
			material.set_shader_parameter("sign_step", Vector2(0, 76.0 / shape.pixels.y))
			pane = town.shader("kit_car_glass", {"noise": town.noise})
			material.next_pass = pane
		for made: bool in [false, true]:
			var picture := Picture.new()
			picture.shape = _shape(kind)
			picture.made = made
			var into := "finish" if made else "colour"
			picture.done = func(image: Texture2D) -> void:
				material.set_shader_parameter(into, image)
				if made and pane:
					pane.set_shader_parameter(into, image)
			picture.texture(town, picture.shape.pixels)
		_materials[kind] = material
	return _materials[kind]


# --- Meshes -----------------------------------------------------------------

## Triangles on their way to becoming a mesh.
class Hull:
	var at := PackedVector3Array()
	var normal := PackedVector3Array()
	var uv := PackedVector2Array()
	var extra := PackedVector2Array() # own light; 1 number plate, 2 route board, 3 flashing, below 0 a windscreen
	var cap := PackedFloat32Array() # normal of the snow, and how deep it can lie
	var order := PackedInt32Array()
	var on_side := PackedByteArray() # 1 where the picture differs between left and right

	## Skins points[column][row]. The outside is where row direction x column direction points.
	## `look` gives the picture place: look.call(point, face normal, row) -> Vector3(u, v, 1 if on a side).
	func grid(points: Array, look: Callable, deep := [], glow := 0.0, screens := []) -> void:
		var cols := points.size()
		var rows: int = points[0].size()
		var faces := _faces(points)
		var snowed := []
		if deep:
			var raised := []
			for c in cols:
				var line := PackedVector3Array()
				for r in rows:
					line.append(points[c][r] + Vector3(0, deep[c][r], 0))
				raised.append(line)
			snowed = _faces(raised)
		var made := {} # corner -> [[normal, uv, vertex], ...]
		for c in cols - 1:
			for r in rows - 1:
				var face: Vector3 = faces[c][r]
				if face == Vector3.ZERO:
					continue
				var four := PackedInt32Array()
				var way := face.normalized()
				for k in 4:
					var cc := c + (k >> 1)
					var rr := r + (k & 1)
					var p: Vector3 = points[cc][rr]
					var n := _smooth(faces, cc, rr, way, 0.62)
					if absf(p.x) < 0.001 and absf(n.x) < 0.5:
						n = Vector3(0, n.y, n.z).normalized()
					var spot: Vector3 = look.call(p, way, r)
					var place := Vector2(spot.x, spot.y)
					var found := -1
					var key := cc * rows + rr
					for old: Array in made.get(key, []):
						if (old[0] as Vector3).dot(n) > 0.999 and (old[1] as Vector2).is_equal_approx(place):
							found = old[2]
							break
					if found < 0:
						found = at.size()
						at.append(p)
						normal.append(n)
						uv.append(place)
						extra.append(Vector2(glow, -screens[cc] if screens and r >= 3 else 0.0))
						on_side.append(int(spot.z))
						if deep:
							var s := _smooth(snowed, cc, rr, Vector3.ZERO, -2.0)
							if absf(p.x) < 0.001:
								s = Vector3(0, s.y, s.z).normalized()
							cap.append_array([s.x, s.y, s.z, deep[cc][rr]])
						else:
							cap.append_array([n.x, n.y, n.z, 0.0])
						made.get_or_add(key, []).append([n, place, found])
					four.append(found)
				order.append_array([four[0], four[2], four[1], four[1], four[2], four[3]])

	static func _faces(points: Array) -> Array:
		var faces := []
		for c in points.size() - 1:
			var here: PackedVector3Array = points[c]
			var next: PackedVector3Array = points[c + 1]
			var line := PackedVector3Array()
			for r in here.size() - 1:
				var n := (here[r + 1] - next[r]).cross(next[r + 1] - here[r])
				line.append(n if n.length_squared() > 1e-10 else Vector3.ZERO)
			faces.append(line)
		return faces

	static func _smooth(faces: Array, c: int, r: int, way: Vector3, limit: float) -> Vector3:
		var sum := Vector3.ZERO
		for i in range(maxi(c - 1, 0), mini(c + 1, faces.size())):
			for j in range(maxi(r - 1, 0), mini(r + 1, faces[i].size())):
				var n: Vector3 = faces[i][j]
				if limit < -1.0 or n.normalized().dot(way) > limit:
					sum += n
		return sum.normalized() if sum.length_squared() > 1e-14 else Vector3.UP

	## The other half: everything so far once more with x turned round. `shift` moves its side views to the left side's picture.
	func mirror(shift := Vector2.ZERO) -> void:
		var count := at.size()
		var corners := order.size()
		at.append_array(at)
		normal.append_array(normal)
		uv.append_array(uv)
		extra.append_array(extra)
		cap.append_array(cap)
		on_side.append_array(on_side)
		for i in range(count, count * 2):
			at[i].x = -at[i].x
			normal[i].x = -normal[i].x
			cap[i * 4] = -cap[i * 4]
			if on_side[i]:
				uv[i] += shift
		for i in range(0, corners, 3):
			order.append_array([order[i] + count, order[i + 2] + count, order[i + 1] + count])

	func add(other: Hull, place: Transform3D) -> void:
		var count := at.size()
		at.append_array(place * other.at)
		normal.append_array(Transform3D(place.basis.orthonormalized(), Vector3.ZERO) * other.normal)
		uv.append_array(other.uv)
		extra.append_array(other.extra)
		cap.append_array(other.cap)
		on_side.append_array(other.on_side)
		for i in other.order:
			order.append(i + count)

	## A six-sided block in one plain colour; `top` narrows its upper face. Snow up to `deep` lies on it as a slab of its own.
	func block(size: Vector3, place: Transform3D, spot: Vector2, top := Vector2.ONE, glow := 0.0, deep := 0.0) -> void:
		_box(size, place, spot, top, glow, 0.0)
		if deep > 0.0:
			var lid := Transform3D(Basis.IDENTITY, Vector3(0, size.y * 0.5 + 0.003, 0))
			_box(Vector3(size.x * top.x, 0.006, size.z * top.y), place * lid, spot, Vector2(0.90, 0.96), glow, deep)

	func _box(size: Vector3, place: Transform3D, spot: Vector2, top: Vector2, glow: float, deep: float) -> void:
		var h := size * 0.5
		var corner := func(sx: float, sy: float, sz: float) -> Vector3:
			var narrow := top if sy > 0.0 else Vector2.ONE
			return Vector3(sx * h.x * narrow.x, sy * h.y, sz * h.z * narrow.y)
		for axis in 3:
			for side: float in [-1.0, 1.0]:
				var dir := Vector3.ZERO
				dir[axis] = side
				var u := Vector3.ZERO
				u[(axis + 1) % 3] = 1.0
				var v := Vector3.ZERO
				v[(axis + 2) % 3] = side
				var first := at.size()
				for k: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
					var p := dir + u * k.x + v * k.y
					at.append(place * (corner.call(p.x, p.y, p.z) as Vector3))
					normal.append((place.basis * dir).normalized())
					uv.append(spot)
					extra.append(Vector2(glow, 0))
					on_side.append(0)
					cap.append_array([0.0, 1.0, 0.0, deep if p.y > 0.0 else 0.0])
				order.append_array([first, first + 2, first + 1, first + 1, first + 2, first + 3])

	## An upright board of `size` looking along its place's +Z, showing `part` of the picture.
	func board(size: Vector2, place: Transform3D, part: Rect2, which := 0.0, glow := 0.0) -> void:
		var first := at.size()
		for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
			at.append(place * Vector3((k.x - 0.5) * size.x, (0.5 - k.y) * size.y, 0))
			normal.append(place.basis.z.normalized())
			uv.append(part.position + part.size * k)
			extra.append(Vector2(glow, which))
			on_side.append(0)
			cap.append_array([0.0, 1.0, 0.0, 0.0])
		order.append_array([first, first + 1, first + 2, first + 1, first + 3, first + 2])

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = at
		arrays[Mesh.ARRAY_NORMAL] = normal
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = extra
		arrays[Mesh.ARRAY_CUSTOM0] = cap
		arrays[Mesh.ARRAY_INDEX] = order
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		out.custom_aabb = out.get_aabb().grow(0.12)
		return out


## The body of one kind: its lines, its meshes and where everything is in its picture.
class Shape:
	var kind: String
	var size: Dictionary
	var form: Dictionary
	var long: float # what its picture covers from nose to tail
	var pixels := Vector2i(1280, 640)
	var corner := {} # view -> pixels
	var grain := {} # view -> pixels per metre
	var wheel_spot := Vector2.ZERO
	var wheel_grain := 150.0
	var whole: ArrayMesh # with wheels, for parked ones
	var body: ArrayMesh
	var far: ArrayMesh
	var wheel: ArrayMesh

	func _init(which: String) -> void:
		kind = which
		size = SIZES[kind]
		form = FORMS[LIKE.get(kind, kind)]
		long = form.get("long", size.length)
		_lay_out()
		var skin := _shell(true)
		_trim(skin, true)
		body = skin.mesh()
		var round := _wheel(12)
		wheel = round.mesh()
		_put_wheels(skin, round)
		whole = skin.mesh()
		var plain := _shell(false)
		_trim(plain, false)
		_put_wheels(plain, _wheel(8))
		far = plain.mesh()

	func hubs() -> Array:
		var x: float = size.width * 0.5 - size.tyre * 0.5 - 0.022
		var back: float = size.front_axle + size.wheelbase
		var y: float = size.wheel
		var list := [["wheel_fl", Vector3(-x, y, size.front_axle)], ["wheel_fr", Vector3(x, y, size.front_axle)], ["wheel_bl", Vector3(-x, y, back)], ["wheel_br", Vector3(x, y, back)]]
		if form.face == "truck":
			list.append_array([["wheel_ml", Vector3(-x, y, back - 1.32)], ["wheel_mr", Vector3(x, y, back - 1.32)]])
		return list

	func _put_wheels(skin: Hull, round: Hull) -> void:
		for hub: Array in hubs():
			skin.add(round, Transform3D(Basis(Vector3.UP, 0.0 if hub[1].x > 0.0 else PI), hub[1]))

	# Lines

	## A smooth curve through points sorted by x; it never overshoots them.
	static func curve(p: Array, t: float) -> float:
		var last := p.size() - 1
		if t <= p[0].x:
			return p[0].y
		if t >= p[last].x:
			return p[last].y
		var i := 0
		while p[i + 1].x < t:
			i += 1
		var h: float = p[i + 1].x - p[i].x
		var own: float = (p[i + 1].y - p[i].y) / h
		var ends := [own, own]
		for k in 2:
			var j := i - 1 if k == 0 else i + 1
			if j < 0 or j >= last or p[j + 1].x - p[j].x < 0.0001:
				continue
			var other: float = (p[j + 1].y - p[j].y) / (p[j + 1].x - p[j].x)
			ends[k] = 2.0 * own * other / (own + other) if own * other > 0.0 else 0.0
		var s: float = (t - p[i].x) / h
		var s2 := s * s
		var s3 := s2 * s
		return p[i].y * (2.0 * s3 - 3.0 * s2 + 1.0) + ends[0] * h * (s3 - 2.0 * s2 + s) + p[i + 1].y * (3.0 * s2 - 2.0 * s3) + ends[1] * h * (s3 - s2)

	func belt(z: float) -> float:
		return curve(form.belt, z)

	func top(z: float) -> float:
		return curve(form.top, z)

	## Where the flank ends and the windows begin, on the straight part of the side.
	func edge(z: float) -> Vector3:
		return Vector3(curve(form.plan, z) - _drawn_in(1.0, 0.0), belt(z), z)

	func _drawn_in(share: float, ahead: float) -> float:
		var side := curve(form.get("flank", FLANK), share)
		var end := curve(form.get("nose", NOSE) if ahead < 0.0 else form.get("stern", STERN), share)
		return lerpf(side, end, smoothstep(0.25, 0.85, absf(ahead)))

	## From the belt up over the side window and the roof edge to the middle, at one z.
	func rib(from: Vector3, fine := true) -> PackedVector3Array:
		var middle := top(from.z)
		var rise := maxf(middle - from.y, 0.0)
		var crown: float = form.crown
		var wall := maxf(rise - crown * (1.0 - exp(-rise / crown)), 0.0)
		var round: float = form.get("round", 0.075)
		var r := round * clampf(wall / 0.22, 0.5, 1.0)
		var lean: float = form.lean
		var base := minf(form.get("ledge", 0.018), from.x * 0.1)
		var line := PackedVector3Array()
		var x := from.x - base
		var x_at := func(h: float) -> float: return maxf(x - lean * h + 0.05 * h * (wall - h), 0.0)
		var h3 := maxf(wall - r * 0.95, 0.0)
		var x3: float = x_at.call(h3)
		var x4 := maxf(x3 - r * (0.35 + lean * 0.5), 0.0)
		var x5 := maxf(x4 - r * 0.85, 0.0)
		var y4 := maxf(wall - r * 0.28, h3)
		line.append(from)
		line.append(Vector3(x, from.y + minf(0.012, wall * 0.1), from.z))
		line.append(Vector3(x_at.call(h3 * 0.5), from.y + h3 * 0.5, from.z))
		line.append(Vector3(x3, from.y + h3, from.z))
		line.append(Vector3(x4, from.y + y4, from.z))
		var fall := middle - from.y - wall
		line.append(Vector3(x5, middle - fall * 0.80, from.z))
		line.append(Vector3(x5 * 0.55, middle - fall * 0.24, from.z))
		line.append(Vector3(0, middle, from.z))
		if not fine:
			return PackedVector3Array([line[0], line[3], line[5], line[7]])
		return line

	## The z of every column of the skin, nose to tail.
	func _columns(fine: bool) -> PackedFloat32Array:
		var found := PackedFloat32Array()
		var plan: Array = form.plan
		for i in plan.size():
			var end := i < 6 or i > plan.size() - 7
			if end and (fine or i % 2 == (0 if i < 6 else 1)):
				found.append(plan[i].x)
		if form.has("arch"):
			for axle: float in _axles():
				var steps := 8 if fine else 4
				for i in steps + 1:
					found.append(axle - form.arch * cos(PI * i / steps))
				found.append(axle - form.arch - 0.012)
				found.append(axle + form.arch + 0.012)
		var extra := []
		for i in range(1, form.top.size()):
			var crease: bool = form.top[i].x - form.top[i - 1].x < 0.001
			if crease:
				extra.push_front(form.top[i].x)
			elif fine:
				extra.append(form.top[i].x)
		for z: float in extra:
			var free := true
			for other in found:
				free = free and absf(other - z) > 0.035
			if free:
				found.append(z)
		found.sort()
		return found

	func _axles() -> Array:
		return [size.front_axle, size.front_axle + size.wheelbase]

	func _shell(fine: bool) -> Hull:
		var columns := _columns(fine)
		var rise: Array = form.get("rise", RISE) if fine else form.get("rise_far", RISE_FAR)
		var outline := PackedVector2Array() # x, z
		for z in columns:
			outline.append(Vector2(curve(form.plan, z), z))
		var points := []
		var deep := []
		var screens := []
		var wells := []
		for c in columns.size():
			var ahead := outline[mini(c + 1, columns.size() - 1)] - outline[maxi(c - 1, 0)]
			var out := Vector2(ahead.y, -ahead.x).normalized()
			if c == 0 or c == columns.size() - 1:
				out = Vector2(0, -1 if c == 0 else 1)
			var here := outline[c]
			var high := belt(here.y)
			var low: float = form.sill
			var foot := low
			for axle: float in _axles():
				if form.has("arch") and absf(here.y - axle) <= form.arch + 0.001:
					foot = size.wheel + sqrt(maxf(form.arch * form.arch - (here.y - axle) * (here.y - axle), 0.0))
			var line := PackedVector3Array()
			for share: float in rise:
				var y := maxf(lerpf(low, high, share), foot)
				var p := here - out * _drawn_in((y - low) / (high - low), out.y)
				line.append(Vector3(maxf(p.x, 0.0), y, p.y))
			var over := rib(line[line.size() - 1], fine)
			line.append_array(over.slice(1))
			points.append(line)
			var z := over[0].z
			deep.append(_snow_on(over, z, rise.size() - 1, fine))
			var swept := 0.0
			for i in range(0, form.screens.size(), 2):
				swept += clampf(minf(z - form.screens[i], form.screens[i + 1] - z) / 0.04 + 1.0, 0.0, 1.0)
			screens.append(swept)
			if foot > low:
				wells.append(PackedVector3Array([line[0], line[0] - Vector3(0.34, 0, 0)]))
			elif wells and wells[-1] is PackedVector3Array:
				wells.append(null)
		var skin := Hull.new()
		var belt_row := rise.size() - 1
		skin.grid(points, func(p: Vector3, way: Vector3, r: int) -> Vector3: return _look(p, way, r >= belt_row), deep, 0.0, screens)
		var dark := swatch("dark")
		var strip := []
		for part: Variant in wells + [null]:
			if part == null:
				if strip.size() > 1:
					skin.grid(strip, func(_p: Vector3, _way: Vector3, _r: int) -> Vector3: return Vector3(dark.x, dark.y, 0), [], 0.001) # a trace of light keeps the saloon's wall off it
				strip = []
			else:
				strip.append(part)
		skin.mirror(place_of(LEFT, Vector3.ZERO) - place_of(RIGHT, Vector3.ZERO))
		if form.face != "bus" and form.face != "truck":
			skin.block(Vector3(size.width - 0.62, form.belt[0].y - form.sill, size.length - 0.5), Transform3D(Basis.IDENTITY, Vector3(0, (form.belt[0].y + form.sill) * 0.5 - 0.02, 0)), dark)
		return skin

	## Which view of the picture a face shows.
	func _look(p: Vector3, way: Vector3, over_belt := true) -> Vector3:
		var view := RIGHT
		if absf(way.z) > 0.70:
			view = FRONT if way.z < 0.0 else REAR
		elif over_belt and (way.y > 0.55 or way.y > absf(way.x)):
			view = TOP
		var place := place_of(view, p)
		return Vector3(place.x, place.y, float(view == RIGHT))

	## How far the snow of several days would lift each point of a rib. It fills the
	## hollow before the windscreen and lies thinner where the roof falls away.
	func _snow_on(over: PackedVector3Array, z: float, below: int, fine: bool) -> PackedFloat32Array:
		var around := 0.0
		for i in 9:
			around += top(z + (i - 4) * 0.085) / 9.0
		var depth: float = maxf(around - top(z) + 0.20, 0.10) * form.get("snow", 1.0)
		var nose: float = form.top[0].x
		var tail: float = form.top[-1].x
		depth *= smoothstep(nose + 0.02, nose + 0.30, z) * smoothstep(tail - 0.03, tail - 0.22, z)
		var line := PackedFloat32Array()
		line.resize(below)
		var share: Array = LOAF if fine else [0.0, 0.05, 0.94, 1.0]
		for i in over.size():
			line.append(depth * share[i])
		return line

	## Ploughed and swept snow lying against a car that nobody has moved for days.
	func heap() -> ArrayMesh:
		var points := []
		for i in 33:
			var a := TAU * i / 32.0
			var way := Vector2(cos(a), sin(a))
			var fat := pow(pow(absf(way.x), 5.0) + pow(absf(way.y), 5.0), -0.2)
			var at := way * fat * Vector2(size.width, size.length) * 0.5
			var high := 0.24 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 7.0)
			var line := PackedVector3Array()
			for p: Vector2 in [Vector2(0.62, -0.03), Vector2(0.34, 0.45), Vector2(0.10, 0.95), Vector2(-0.14, 1.08), Vector2(-0.42, 1.0)]:
				line.append(Vector3(at.x + way.x * p.x, p.y * high, at.y + way.y * p.x))
			points.append(line)
		var skin := Hull.new()
		skin.grid(points, func(_p: Vector3, _way: Vector3, _r: int) -> Vector3: return Vector3.ZERO, [], 0.0, [])
		return skin.mesh()

	# Trim

	func _trim(skin: Hull, fine: bool) -> void:
		var plate := Rect2(0, 0, 1, 1)
		var z: float = size.length * 0.5
		match form.face:
			"bus": _bus_trim(skin, fine)
			"truck":
				_chassis(skin)
				if kind == "truck":
					_truck_trim(skin, fine)
				else:
					_skip(skin)
			"van": _van_trim(skin)
			_: _car_trim(skin, fine)
		if form.face == "truck":
			return
		skin.board(Vector2(0.52, 0.112), Transform3D(Basis(Vector3.UP, PI), Vector3(0, form.get("plate_front", 0.43), -z - 0.012)), plate, 1.0)
		skin.board(Vector2(0.52, 0.112), Transform3D(Basis.IDENTITY, Vector3(0, form.get("plate_back", 0.60), z + 0.012)), plate, 1.0)

	func _car_trim(skin: Hull, fine: bool) -> void:
		# Mirrors, on the corner of the front window.
		var root := edge(form.screens[0] + 0.36)
		for side: float in [-1.0, 1.0]:
			var at := Vector3(side * (root.x + 0.115), root.y + 0.075, root.z)
			if not fine:
				skin.block(Vector3(0.20, 0.135, 0.11), Transform3D(Basis(Vector3.UP, side * -0.25), at), swatch("paint"), Vector2(0.86, 0.62), 0.0, 0.05)
			else:
				_pod(skin, Vector3(0.115, 0.078, 0.075), Transform3D(Basis(Vector3.UP, side * -0.25), at))
				skin.block(Vector3(0.10, 0.035, 0.05), Transform3D(Basis.IDENTITY, Vector3(side * (root.x + 0.01), root.y + 0.02, root.z)), swatch("plastic"))
		if kind == "taxi":
			var up := Vector3(0, top(0.05) + 0.055, 0.05)
			skin.block(Vector3(0.40, 0.03, 0.17), Transform3D(Basis.IDENTITY, up - Vector3(0, 0.05, 0)), swatch("ink"))
			var lamp := Rect2(picture_part(Rect2(wheel_spot + Vector2(130, -100), Vector2(120, 44))))
			skin.block(Vector3(0.36, 0.11, 0.12), Transform3D(Basis.IDENTITY, up + Vector3(0, 0.015, 0)), lamp.position + lamp.size * 0.06, Vector2(0.88, 0.60), 2.6)
			for turn: float in [0.0, PI]:
				var tilt := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, -0.21)
				skin.board(Vector2(0.32, 0.105), Transform3D(tilt, up + Vector3(0, 0.015, 0) + Basis(Vector3.UP, turn) * Vector3(0, 0, 0.052)), lamp, 0.0, 2.6)

	## A mirror: a rounded shell, flat and dark on the side the driver looks at.
	func _pod(skin: Hull, half: Vector3, place: Transform3D) -> void:
		var points := []
		var deep := []
		for i in 7:
			var a := TAU * (i + 0.5) / 6.0
			var around := Vector2(cos(a), sin(a))
			around *= pow(pow(absf(around.x), 3.0) + pow(absf(around.y), 3.0), -1.0 / 3.0)
			var line := PackedVector3Array()
			for ring: Vector2 in [Vector2(0.0, 0.72), Vector2(0.94, 0.80), Vector2(1.0, 0.5), Vector2(0.78, -0.60), Vector2(0.0, -1.0)]:
				line.append(place * (Vector3(around.x * ring.x, -around.y * ring.x, ring.y) * half))
			points.append(line)
			var lift := PackedFloat32Array()
			for p in line:
				lift.append(0.05 * smoothstep(0.02, 0.06, p.y - place.origin.y))
			deep.append(lift)
		var paint := swatch("paint")
		var glass := swatch("chrome")
		skin.grid(points, func(_p: Vector3, _way: Vector3, r: int) -> Vector3: return Vector3(glass.x, glass.y, 0) if r == 0 else Vector3(paint.x, paint.y, 0), deep)

	func _van_trim(skin: Hull) -> void:
		for side: float in [-1.0, 1.0]:
			skin.block(Vector3(0.20, 0.34, 0.12), Transform3D(Basis(Vector3.UP, side * -0.2), Vector3(side * 1.17, 1.50, -1.86)), swatch("plastic"), Vector2(0.9, 0.7), 0.0, 0.05)
			skin.block(Vector3(0.16, 0.05, 0.06), Transform3D(Basis.IDENTITY, Vector3(side * 1.04, 1.36, -1.84)), swatch("plastic"))
		for x: float in [-0.42, 0.42]:
			skin.block(Vector3(0.09, 0.055, 0.11), Transform3D(Basis.IDENTITY, Vector3(x, 2.665, -0.72)), swatch("beacon"), Vector2(0.7, 0.6))

	func _bus_trim(skin: Hull, fine: bool) -> void:
		var paint := swatch("paint")
		# Batteries and heating on the roof.
		for box: Array in [[-3.9, 2.0], [-1.1, 2.9], [2.05, 2.7], [4.35, 1.5]]:
			skin.block(Vector3(1.94, 0.34, box[1]), Transform3D(Basis.IDENTITY, Vector3(0, 3.18, box[0])), paint, Vector2(0.86, 0.95), 0.0, 0.10)
		for side: float in [-1.0, 1.0]:
			skin.block(Vector3(0.20, 0.46, 0.10), Transform3D(Basis(Vector3.UP, side * -0.3), Vector3(side * 1.36, 2.05, -6.10)), swatch("ink"), Vector2(0.9, 0.9))
			skin.block(Vector3(0.06, 0.06, 0.52), Transform3D(Basis(Vector3.UP, side * 0.30) * Basis(Vector3.RIGHT, -0.35), Vector3(side * 1.27, 2.38, -5.92)), swatch("ink"))
		var tilt := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -0.26)
		skin.board(Vector2(1.86, 0.27), Transform3D(tilt, Vector3(0, 2.655, -5.805)), route_part(0.0, 1.0), 2.0, 5.0)
		skin.board(Vector2(1.10, 0.16), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(1.244, 2.40, -3.42)), route_part(0.0, 1.0), 2.0, 5.0)
		skin.board(Vector2(0.48, 0.27), Transform3D(Basis.IDENTITY, Vector3(0, 2.60, 5.945)), route_part(0.0, 0.26), 2.0, 5.0)
		_saloon(skin, fine)

	## Floor, seats, poles and people of the bus, lit by its own lamps.
	func _saloon(skin: Hull, fine: bool) -> void:
		var light := 0.95
		skin.block(Vector3(2.42, 0.04, 11.3), Transform3D(Basis.IDENTITY, Vector3(0, 0.40, 0.05)), swatch("floor"), Vector2.ONE, light)
		var seats := [] # x, z
		for z: float in [-2.2, -1.42, 0.86, 1.64, 2.42, 3.20, 5.30]:
			for x: float in [-1.0, -0.57, 0.57, 1.0]:
				seats.append(Vector2(x, z))
		for z: float in [-0.64, 0.10, 4.0, 4.7]:
			for x: float in [-1.0, -0.57]:
				seats.append(Vector2(x, z))
		for seat: Vector2 in seats:
			if fine:
				skin.block(Vector3(0.40, 0.09, 0.42), Transform3D(Basis.IDENTITY, Vector3(seat.x, 0.86, seat.y)), swatch("cloth"), Vector2.ONE, light)
				skin.block(Vector3(0.40, 0.66, 0.07), Transform3D(Basis(Vector3.RIGHT, 0.14), Vector3(seat.x, 1.17, seat.y + 0.24)), swatch("cloth"), Vector2(0.86, 1.0), light)
			elif seat.x in [-1.0, 1.0]:
				skin.block(Vector3(0.84, 0.70, 0.10), Transform3D(Basis.IDENTITY, Vector3(seat.x * 0.79, 1.15, seat.y + 0.24)), swatch("cloth"), Vector2.ONE, light)
		if fine:
			for side: float in [-1.0, 1.0]:
				# The seats stand on a step over wheels and batteries.
				var step := [7.6, 1.6] if side < 0.0 else [2.9, 2.1]
				skin.block(Vector3(0.90, 0.40, step[0]), Transform3D(Basis.IDENTITY, Vector3(side * 0.79, 0.61, step[1])), swatch("floor"), Vector2.ONE, light * 0.5)
				for z: float in [-3.7, -1.05, 0.52, 1.3, 2.85, 3.75, 5.0]:
					skin.block(Vector3(0.035, 2.4, 0.035), Transform3D(Basis.IDENTITY, Vector3(side * 0.36, 1.62, z)), swatch("pole"), Vector2.ONE, light * 1.3)
				skin.block(Vector3(0.035, 0.035, 8.8), Transform3D(Basis.IDENTITY, Vector3(side * 0.36, 2.28, 0.7)), swatch("pole"), Vector2.ONE, light * 1.3)
		# The driver, behind a dark partition.
		skin.block(Vector3(0.95, 1.5, 0.04), Transform3D(Basis.IDENTITY, Vector3(-0.76, 1.20, -4.35)), swatch("floor"), Vector2.ONE, 0.30)
		_person(skin, Vector3(-0.68, 1.02, -5.0), 0.62, "coat0", "felt", light * 0.35, fine)
		var dice := RandomNumberGenerator.new()
		dice.seed = 11
		for i in 9 if fine else 5:
			var seat: Vector2 = seats[(i * 7 + 3) % seats.size()]
			_person(skin, Vector3(seat.x, 0.92, seat.y + 0.06), 0.60, "coat%d" % (i % 3), "felt" if i % 4 else "coat1", light, fine)
		for x: float in [-0.98, -0.52, 0.62]:
			_person(skin, Vector3(x, 0.92, 5.32), 0.60, "coat%d" % (dice.randi() % 3), "felt", light, fine)
		for at: Vector2 in [Vector2(0.18, -3.1), Vector2(-0.12, -0.15), Vector2(0.75, 0.05), Vector2(0.1, 4.35)]:
			_person(skin, Vector3(at.x, 0.42, at.y), 1.30, "coat%d" % (dice.randi() % 3), "felt", light, fine)

	## Shoulders and a head in a hat: nobody looks closer through a fogged window.
	func _person(skin: Hull, at: Vector3, tall: float, coat: String, hat: String, light: float, fine: bool) -> void:
		var steps := 7 if fine else 4
		for part: Array in [[coat, [Vector2(0.17, 0.0), Vector2(0.21, tall * 0.35), Vector2(0.225, tall * 0.80), Vector2(0.17, tall * 0.95), Vector2(0.06, tall)]],
				["skin", [Vector2(0.055, tall - 0.02), Vector2(0.085, tall + 0.07), Vector2(0.09, tall + 0.16)]],
				[hat, [Vector2(0.10, tall + 0.14), Vector2(0.105, tall + 0.21), Vector2(0.07, tall + 0.28), Vector2(0.0, tall + 0.295)]]]:
			var points := []
			for i in steps + 1:
				var a := -TAU * i / steps
				var line := PackedVector3Array()
				for p: Vector2 in part[1]:
					line.append(at + Vector3(cos(a) * p.x, p.y, sin(a) * p.x * (0.62 if part[0] == coat else 1.1)))
				points.append(line)
			var place := swatch(part[0])
			skin.grid(points, func(_p: Vector3, _way: Vector3, _r: int) -> Vector3: return Vector3(place.x, place.y, 0), [], light)

	## Frame, fuel tank, battery box, mudguards, mirrors and tail lamps of a lorry.
	func _chassis(skin: Hull) -> void:
		var dark := swatch("dark")
		var plastic := swatch("plastic")
		var steel := swatch("steel")
		for x: float in [-0.42, 0.42]:
			skin.block(Vector3(0.10, 0.28, 7.3), Transform3D(Basis.IDENTITY, Vector3(x, 0.92, 0.50)), dark)
		skin.block(Vector3(1.7, 0.75, 1.7), Transform3D(Basis.IDENTITY, Vector3(0, 0.95, -2.45)), dark)
		skin.block(Vector3(0.52, 0.50, 0.95), Transform3D(Basis.IDENTITY, Vector3(0.92, 0.82, -0.62)), steel, Vector2(0.9, 1.0), 0.0, 0.04)
		skin.block(Vector3(0.50, 0.46, 0.70), Transform3D(Basis.IDENTITY, Vector3(-0.94, 0.82, -0.70)), plastic, Vector2.ONE, 0.0, 0.04)
		for side: float in [-1.0, 1.0]:
			for at: Array in [[1.26, 0.42, 0.95], [1.92, 0.0, 1.15], [2.58, -0.42, 0.95]]:
				skin.block(Vector3(0.52, 0.035, 0.80), Transform3D(Basis(Vector3.RIGHT, -at[1]), Vector3(side * 0.99, 1.10 if at[1] != 0.0 else 1.20, at[0])), plastic, Vector2.ONE, 0.0, 0.05)
		for side: float in [-1.0, 1.0]:
			skin.block(Vector3(0.44, 0.13, 0.05), Transform3D(Basis.IDENTITY, Vector3(side * 0.96, 0.86, 4.20)), swatch("red"))
			skin.block(Vector3(0.22, 0.62, 0.14), Transform3D(Basis(Vector3.UP, side * -0.25), Vector3(side * 1.44, 2.12, -3.22)), swatch("ink"), Vector2(0.9, 0.9))
			skin.block(Vector3(0.24, 0.035, 0.04), Transform3D(Basis.IDENTITY, Vector3(side * 1.32, 2.46, -3.18)), dark)
		skin.block(Vector3(2.40, 0.10, 0.10), Transform3D(Basis.IDENTITY, Vector3(0, 1.26 if kind == "truck" else 0.96, 4.10)), dark)
		skin.board(Vector2(0.52, 0.112), Transform3D(Basis.IDENTITY, Vector3(0.0, 1.32 if kind == "truck" else 0.95, 4.215)), Rect2(0, 0, 1, 1), 1.0)
		if kind != "truck":
			skin.board(Vector2(0.52, 0.112), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.70, -3.375)), Rect2(0, 0, 1, 1), 1.0)

	## A rubbish skip in its hoisting arms, heaped with snow.
	func _skip(skin: Hull) -> void:
		var body := swatch("blue")
		var frame := swatch("plastic")
		skin.block(Vector3(1.80, 0.12, 5.2), Transform3D(Basis.IDENTITY, Vector3(0, 1.16, 1.50)), frame)
		skin.block(Vector3(1.86, 1.25, 2.30), Transform3D(Basis.IDENTITY, Vector3(0, 1.86, 1.35)), body, Vector2(1.06, 1.55), 0.0, 0.03)
		skin.block(Vector3(1.90, 0.10, 3.40), Transform3D(Basis.IDENTITY, Vector3(0, 2.47, 1.35)), swatch("white"), Vector2(0.55, 0.6), 0.0, 0.40)
		for side: float in [-1.0, 1.0]:
			skin.block(Vector3(0.10, 0.09, 3.62), Transform3D(Basis.IDENTITY, Vector3(side * 0.985, 2.46, 1.35)), body, Vector2.ONE, 0.0, 0.05)
			for z: float in [0.75, 1.95]:
				skin.block(Vector3(0.06, 1.15, 0.09), Transform3D(Basis(Vector3.BACK, side * -0.04), Vector3(side * 0.965, 1.86, z)), body)
			# Arm: a foot, a long beam over the skip, chains down to its lugs.
			skin.block(Vector3(0.16, 1.75, 0.24), Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(side * 1.12, 1.95, 3.05)), swatch("paint"), Vector2(1, 0.8))
			skin.block(Vector3(0.14, 0.20, 1.60), Transform3D(Basis(Vector3.RIGHT, -0.10), Vector3(side * 1.12, 2.80, 1.98)), swatch("paint"), Vector2(1, 1), 0.0, 0.06)
			skin.block(Vector3(0.12, 0.12, 1.30), Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(side * 1.12, 1.62, 2.45)), swatch("steel"))
			for z: float in [0.35, 2.30]:
				skin.block(Vector3(0.03, 1.00, 0.03), Transform3D(Basis(Vector3.RIGHT, (z - 1.30) * -0.45), Vector3(side * 1.09, 2.35, lerpf(z, 1.30, 0.4))), swatch("steel"))
		skin.block(Vector3(2.30, 0.12, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, 2.86, 1.25)), swatch("paint"), Vector2.ONE, 0.0, 0.05)

	func _truck_trim(skin: Hull, fine: bool) -> void:
		var dark := swatch("dark")
		var plastic := swatch("plastic")
		var steel := swatch("steel")
		# The tank for salt and brine, with straps, a hatch walk and a snow cover.
		var points := []
		var deep := []
		for z: float in [-1.20, -1.17, -1.05, -0.85, 0.6, 2.0, 3.40, 3.60, 3.72, 3.75] if fine else [-1.20, -1.05, 3.60, 3.75]:
			var end := minf(z + 1.20, 3.75 - z)
			var swell := 0.80 + 0.20 * sqrt(clampf(1.0 - pow(1.0 - end / 0.35, 2.0), 0.0, 1.0)) if end < 0.35 else 1.0
			if end < 0.001:
				swell = 0.0
			var line := PackedVector3Array()
			var lift := PackedFloat32Array()
			var count := 10 if fine else 6
			for i in count + 1:
				var a := PI * i / count
				var out := Vector2(sin(a), -cos(a))
				var fat := pow(pow(absf(out.x), 2.7) + pow(absf(out.y), 2.7), -1.0 / 2.7)
				line.append(Vector3(out.x * fat * 1.16 * swell, 1.98 + out.y * fat * 0.76 * swell, z))
				lift.append(0.16 * smoothstep(0.45, 0.95, out.y) * smoothstep(0.0, 0.3, end))
			points.append(line)
			deep.append(lift)
		var half := Hull.new()
		half.grid(points, func(p: Vector3, way: Vector3, _r: int) -> Vector3:
			if way.z < -0.7:
				var plain := swatch("deep")
				return Vector3(plain.x, plain.y, 0)
			return _look(p, way), deep)
		half.mirror()
		skin.add(half, Transform3D.IDENTITY)
		for z: float in [-0.55, 0.62, 1.80, 2.95]:
			skin.block(Vector3(2.36, 0.10, 0.09), Transform3D(Basis.IDENTITY, Vector3(0, 1.18, z)), dark)
		skin.block(Vector3(0.50, 0.12, 3.6), Transform3D(Basis.IDENTITY, Vector3(0, 2.78, 1.2)), steel, Vector2(0.9, 1.0), 0.0, 0.12)
		# Spreader, tail board with warning stripes, lamps.
		skin.block(Vector3(0.62, 0.55, 0.50), Transform3D(Basis.IDENTITY, Vector3(0, 0.98, 3.95)), swatch("deep"), Vector2(1.3, 1.2))
		skin.block(Vector3(0.72, 0.05, 0.72), Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 4.10)), steel)
		for side: float in [-1.0, 1.0]:
			skin.board(Vector2(0.62, 0.40), Transform3D(Basis.IDENTITY, Vector3(side * 0.90, 1.12, 4.215)), picture_part(Rect2(corner.stripes, Vector2(96, 60))))
			skin.block(Vector3(0.64, 0.42, 0.05), Transform3D(Basis.IDENTITY, Vector3(side * 0.90, 1.12, 4.185)), dark)
		skin.block(Vector3(0.05, 1.45, 0.05), Transform3D(Basis.IDENTITY, Vector3(-1.10, 1.98, 3.90)), dark)
		# Beacons on the cab and at the back.
		skin.block(Vector3(1.20, 0.05, 0.16), Transform3D(Basis.IDENTITY, Vector3(0, 2.985, -2.62)), plastic)
		for at: Vector3 in beacons():
			var first := skin.at.size()
			skin.block(Vector3(0.15, 0.19, 0.15), Transform3D(Basis.IDENTITY, at), swatch("beacon"), Vector2(0.75, 0.75), 6.0)
			for i in range(first, skin.at.size()):
				skin.extra[i].y = 3.0
		for side: float in [-1.0, 1.0]:
			# Raised working lamps, since the blade hides the others.
			skin.block(Vector3(0.24, 0.15, 0.10), Transform3D(Basis.IDENTITY, Vector3(side * 0.72, 1.60, -3.42)), swatch("ink"))
			skin.block(Vector3(0.19, 0.11, 0.02), Transform3D(Basis.IDENTITY, Vector3(side * 0.72, 1.60, -3.48)), swatch("white_lamp"))
		_blade(skin, fine)
		_brush(skin, fine)

	## Lamps that flash on top of the snow plough.
	func beacons() -> Array:
		return SIZES.get(kind, {}).get("flash", [])

	func _blade(skin: Hull, fine: bool) -> void:
		# Its right end is further back, so the snow goes to that side.
		var turned := Transform3D(Basis(Vector3.UP, -0.27), Vector3(0, 0, -3.92))
		var rows := [Vector2(0.07, -0.10), Vector2(0.22, 0.03), Vector2(0.45, 0.10), Vector2(0.72, 0.08), Vector2(0.95, -0.03), Vector2(1.06, -0.16)]
		var points := []
		for i in 9 if fine else 3:
			var x := lerpf(1.75, -1.75, i / (8.0 if fine else 2.0))
			var line := PackedVector3Array()
			for p: Vector2 in rows:
				line.append(turned * Vector3(x, p.x * (1.0 + 0.10 * absf(x) / 1.75), p.y))
			points.append(line)
		points.reverse()
		var from: Vector2 = corner.blade
		var first := skin.at.size()
		skin.grid(points, func(p: Vector3, _way: Vector3, _r: int) -> Vector3:
			var flat_p := turned.affine_inverse() * p
			var at := (from + Vector2((flat_p.x + 1.8) * 88.8, 120.0 - flat_p.y * 100.0)) / Vector2(pixels)
			return Vector3(at.x, at.y, 0))
		for i in range(first, skin.at.size()): # the stripes throw back any light that falls on them
			if skin.at[i].y > 0.9:
				skin.extra[i].x = 0.35
		for i in 5:
			skin.block(Vector3(0.05, 0.86, 0.16), turned * Transform3D(Basis.IDENTITY, Vector3(-1.4 + i * 0.70, 0.55, 0.15)), swatch("deep"), Vector2(1, 0.4))
		for side: float in [-1.0, 1.0]:
			skin.block(Vector3(0.12, 0.14, 0.75), Transform3D(Basis(Vector3.RIGHT, -0.12), Vector3(side * 0.42, 0.58, -3.55)), swatch("blue"))
			skin.block(Vector3(0.02, 0.55, 0.02), turned * Transform3D(Basis.IDENTITY, Vector3(side * 1.72, 1.35, -0.02)), swatch("red"))

	func _brush(skin: Hull, fine: bool) -> void:
		var turned := Transform3D(Basis(Vector3.UP, 0.42), Vector3(0, 0.44, 0.42))
		var steps := 12 if fine else 6
		var points := []
		for i in steps + 1:
			var a := TAU * i / steps
			var out := Vector3(0, cos(a), -sin(a)) * 0.40
			points.append(PackedVector3Array([turned * Vector3(-1.2, 0, 0), turned * (Vector3(-1.2, 0, 0) + out), turned * (Vector3(1.2, 0, 0) + out), turned * Vector3(1.2, 0, 0)]))
		var from: Vector2 = corner.brush
		skin.grid(points, func(p: Vector3, _way: Vector3, _r: int) -> Vector3:
			var q := turned.affine_inverse() * p
			var at := (from + Vector2((q.x + 1.25) * 60.0, 30.0 + q.y * 60.0)) / Vector2(pixels)
			return Vector3(at.x, at.y, 0))
		skin.block(Vector3(2.4, 0.05, 0.85), turned * Transform3D(Basis.IDENTITY, Vector3(0, 0.46, 0)), swatch("blue"), Vector2(1, 0.8))

	func route_part(from: float, to: float) -> Rect2:
		return picture_part(Rect2(corner.routes + Vector2(from * 512.0, 0), Vector2((to - from) * 512.0, 72)))

	func _wheel(steps: int) -> Hull:
		var r: float = size.wheel
		var half: float = size.tyre * 0.5
		var points := []
		for i in steps + 1:
			var a := TAU * i / steps
			var out := Vector3(0, cos(a), -sin(a))
			points.append(PackedVector3Array([Vector3(-half, 0, 0) + out * r * 0.90, Vector3(-half * 0.8, 0, 0) + out * r, Vector3(half * 0.72, 0, 0) + out * r, Vector3(half, 0, 0) + out * r * 0.86, Vector3(half * 0.92, 0, 0) + out * r * 0.66, Vector3(half * 0.55, 0, 0)]))
		var skin := Hull.new()
		var rubber := swatch("rubber")
		skin.grid(points, func(p: Vector3, _way: Vector3, row: int) -> Vector3:
			if row < 2:
				return Vector3(rubber.x, rubber.y, 0)
			var spot := (wheel_spot + Vector2(p.z, -p.y) / r * wheel_grain * 0.5) / Vector2(pixels)
			return Vector3(spot.x, spot.y, 0))
		return skin

	# Picture

	func _lay_out() -> void:
		var d: float = form.get("grain", 252.0)
		var across: float = (long + 0.1) * d
		var high: float = (size.height + 0.08) * d
		var wide: float = size.width * 0.5 + 0.08
		if form.face == "bus":
			_lay_out_bus()
			return
		corner = {RIGHT: Vector2(4, 4), LEFT: Vector2(4, 4), FRONT: Vector2(12 + across, 4), REAR: Vector2(20 + across + wide * d, 4), TOP: Vector2(4, 12 + high)}
		grain = {RIGHT: d, LEFT: d, FRONT: d, REAR: d, TOP: d}
		wheel_grain = 200.0
		wheel_spot = Vector2(20 + across + 100, 12 + high + 110)
		pixels = Vector2i(ceili((24 + across + wide * d * 2.0) / 8.0) * 8, ceili((16 + high + maxf(wide * d, 224.0)) / 8.0) * 8)
		if kind == "van_parcel":
			corner[LEFT] = Vector2(4, pixels.y + 4)
			pixels.y += ceili(high / 8.0 + 1.0) * 8
		if form.face == "truck":
			corner.blade = Vector2(4, pixels.y + 4)
			corner.stripes = Vector2(334, pixels.y + 4)
			corner.brush = Vector2(440, pixels.y + 4)
			pixels.y += 136

	func _lay_out_bus() -> void:
		var d := 166.0
		var high: float = (size.height + 0.08) * d
		var e := 300.0
		corner = {RIGHT: Vector2(4, 4), LEFT: Vector2(4, 8 + high), FRONT: Vector2(4, 12 + high * 2.0 - 0.30 * e), REAR: Vector2(424, 12 + high * 2.0 - 0.30 * e), TOP: Vector2(850, 1900)}
		grain = {RIGHT: d, LEFT: d, FRONT: e, REAR: e, TOP: 60.0}
		corner.routes = Vector2(860, 16 + high * 2.0)
		wheel_grain = 200.0
		wheel_spot = Vector2(970, 440 + high * 2.0)
		pixels = Vector2i(2048, 2048)

	## Pixel of a point given flat in its view: (z, y) from the side, (x, y) from the ends, (z, x) from above.
	func spot(view: int, p: Vector2) -> Vector2:
		var from: Vector2 = corner[view]
		var by: float = grain[view]
		if view == TOP:
			return from + Vector2(p.x + long * 0.5 + 0.05, p.y + 0.04) * by
		if view == FRONT or view == REAR:
			return from + Vector2(p.x + 0.04, size.height + 0.04 - p.y) * by
		return from + Vector2(p.x + long * 0.5 + 0.05, size.height + 0.04 - p.y) * by

	static func flat(view: int, p: Vector3) -> Vector2:
		if view == TOP:
			return Vector2(p.z, absf(p.x))
		return Vector2(absf(p.x), p.y) if view == FRONT or view == REAR else Vector2(p.z, p.y)

	func place_of(view: int, p: Vector3) -> Vector2:
		return spot(view, flat(view, p)) / Vector2(pixels)

	func swatch(which: String) -> Vector2:
		return (swatch_corner(SWATCHES.keys().find(which)) + Vector2(12, 12)) / Vector2(pixels)

	func swatch_corner(i: int) -> Vector2:
		var from := Vector2(pixels.x - 28, corner[TOP].y + 4)
		if form.face == "bus":
			from = Vector2(pixels.x - 28, 1800)
		return from + Vector2(-28 * (i / 7), 28 * (i % 7))

	func picture_part(part: Rect2) -> Rect2:
		return Rect2(part.position / Vector2(pixels), part.size / Vector2(pixels))


# --- Pictures ----------------------------------------------------------------

## Draws all panels of one kind, once in colour and once as what they are made of.
class Picture:
	extends StillPicture

	var shape: Shape
	var made := false
	var done: Callable
	var face := SystemFont.new()

	func _init() -> void:
		face.font_names = PackedStringArray(["Arial", "Helvetica Neue", "DejaVu Sans"])
		face.font_weight = 700

	func _process(delta: float) -> void:
		if DisplayServer.get_name() == "headless": # nothing is ever drawn there
			set_process(false)
			get_viewport().queue_free()
			return
		super(delta)
		if is_processing():
			return
		# A still image can have mipmaps, a live view cannot.
		var image := get_viewport().get_texture().get_image()
		if image:
			image.generate_mipmaps()
			done.call(ImageTexture.create_from_image(image))
		get_viewport().queue_free()

	func _draw() -> void:
		get_viewport().set("msaa_2d", Viewport.MSAA_4X)
		draw_rect(Rect2(Vector2.ZERO, size), _ink(PAINT))
		var names := SWATCHES.keys()
		for i in names.size():
			draw_rect(Rect2(shape.swatch_corner(i), Vector2(24, 24)), _ink(SWATCHES[names[i]]))
		_wheel()
		match shape.form.face:
			"bus": _bus()
			"truck": _truck()
			"van": _van()
			_: _car()

	func _ink(stuff: Array) -> Color:
		return stuff[1] if made else stuff[0]

	func _views(view: int) -> Array:
		return [view] if view != SIDES else ([RIGHT, LEFT] if shape.corner[LEFT] != shape.corner[RIGHT] else [RIGHT])

	## A filled outline in metres, in the view's own flat coordinates.
	func fill(view: int, points: PackedVector2Array, stuff: Array) -> void:
		if points.size() < 3:
			return
		for one: int in _views(view):
			var out := PackedVector2Array()
			for p in points:
				out.append(shape.spot(one, p))
			draw_colored_polygon(out, _ink(stuff))

	func line(view: int, points: PackedVector2Array, stuff: Array, wide := 0.008) -> void:
		for one: int in _views(view):
			var out := PackedVector2Array()
			for p in points:
				out.append(shape.spot(one, p))
			draw_polyline(out, _ink(stuff), wide * shape.grain[one])

	func disc(view: int, at: Vector2, radius: float, stuff: Array) -> void:
		for one: int in _views(view):
			draw_circle(shape.spot(one, at), radius * shape.grain[one], _ink(stuff))

	static func box(a: float, b: float, c: float, d: float) -> PackedVector2Array:
		return PackedVector2Array([Vector2(a, c), Vector2(b, c), Vector2(b, d), Vector2(a, d)])

	func _wheel() -> void:
		var c := shape.wheel_spot
		var r := shape.wheel_grain * 0.5
		draw_circle(c, r + 6.0, _ink(RUBBER))
		draw_circle(c, r * 0.90, _ink([Color(0.17, 0.17, 0.175), Color(0, 0.22, 0)]))
		draw_circle(c, r * 0.69, _ink(ALLOY))
		if shape.form.face in ["bus", "truck", "van"]:
			# Plain steel wheel: holes round the rim, a hub with nuts.
			draw_circle(c, r * 0.62, _ink([Color(0.33, 0.33, 0.34), Color(0, 0.4, 0)]))
			for i in 10:
				draw_circle(c + Vector2.from_angle(TAU * i / 10.0) * r * 0.50, r * 0.055, _ink(DARK))
			draw_arc(c, r * 0.36, 0.0, TAU, 40, _ink(PLASTIC), r * 0.03)
			for i in 10:
				draw_circle(c + Vector2.from_angle(TAU * (i + 0.5) / 10.0) * r * 0.28, r * 0.03, _ink(CHROME))
			draw_circle(c, r * 0.17, _ink(PLASTIC))
			return
		draw_circle(c, r * 0.64, _ink(DARK))
		for i in 5:
			for side: float in [-0.17, 0.17]:
				var a := TAU * i / 5.0
				draw_line(c + Vector2.from_angle(a + side * 0.7) * r * 0.10, c + Vector2.from_angle(a + side) * r * 0.66, _ink(ALLOY), r * 0.085)
		draw_circle(c, r * 0.17, _ink(ALLOY))
		draw_circle(c, r * 0.10, _ink(PLASTIC))

	# Cars

	func _car() -> void:
		var form := shape.form
		var s: Array = form.screens
		_side_panels()
		_side_windows()
		if form.face == "wide":
			line(SIDES, _along_belt(s[0] + 0.25, form.glass[0] - 0.02, 0.016), CHROME, 0.012)
		_screen(s[0] + 0.05, s[1] - 0.03, true)
		_screen(s[2] + 0.03, s[3] - 0.04, false)
		_front()
		_back()
		if shape.kind == "taxi":
			_taxi()

	func _side_windows() -> void:
		var form := shape.form
		var s: Array = form.screens
		# Side windows: from the belt up to the roof edge, cut off by the rear pillar.
		var low := PackedVector2Array()
		var high := PackedVector2Array()
		var z: float = s[0]
		while z < form.glass[0] + 0.2:
			var over := shape.rib(shape.edge(z))
			if over[3].y > over[0].y + 0.05:
				low.append(Vector2(z, over[0].y + 0.022))
				high.append(Vector2(z, over[3].y - 0.004))
			z += 0.05
		high.reverse()
		low.append_array(high)
		var y0 := shape.belt(form.glass[0])
		var y1: float = form.get("glass_top", shape.top(form.glass[1]))
		var cut := PackedVector2Array([Vector2(-9, y0 - 0.3), Vector2(form.glass[0], y0 - 0.3), Vector2(form.glass[0], y0 + 0.05), Vector2(form.glass[1], y1), Vector2(-9, y1)])
		var panes := Geometry2D.intersect_polygons(low, cut)
		if panes:
			for rim: PackedVector2Array in Geometry2D.offset_polygon(panes[0], 0.016, Geometry2D.JOIN_ROUND):
				fill(SIDES, rim, PIANO)
			for pane: PackedVector2Array in Geometry2D.offset_polygon(panes[0], -0.012, Geometry2D.JOIN_ROUND):
				fill(SIDES, pane, GLASS)
			for i in form.pillars.size():
				var at: float = form.pillars[i]
				var foot := Vector2(at, shape.belt(at) - 0.01)
				if form.face != "van":
					line(SIDES, [foot, Vector2(at + (0.05 if i == 0 else 0.10), shape.top(at) - 0.03)], PIANO, 0.085 if i == 0 else 0.030)

	func _along_belt(from: float, to: float, lift: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for i in 25:
			var z := lerpf(from, to, i / 24.0)
			out.append(Vector2(z, shape.belt(z) + lift))
		return out

	func _side_panels() -> void:
		var form := shape.form
		var s: Array = form.screens
		var sill: float = form.sill
		var axles := [shape.size.front_axle, shape.size.front_axle + shape.size.wheelbase]
		var r: float = form.arch
		var clad: float = form.get("cladding", 0.0)
		if clad > 0.0:
			fill(SIDES, box(-9.0 if clad > 0.1 else axles[0], 9.0 if clad > 0.1 else axles[1], 0.0, sill + clad + 0.05), PLASTIC)
			for axle: float in axles:
				disc(SIDES, Vector2(axle, shape.size.wheel), r + clad * 0.62, PLASTIC)
		else:
			fill(SIDES, box(-9.0, 9.0, 0.0, sill + 0.035), PLASTIC)
		for axle: float in axles:
			disc(SIDES, Vector2(axle, shape.size.wheel), r + 0.012, DARK)
		# Doors: leading edge, the gap between them, and the rear edge round the arch.
		var foot := sill + maxf(clad, 0.035) + 0.05
		var front: float = s[0] + 0.24
		var middle: float = form.pillars[0]
		var arch: float = axles[1]
		var hip := shape.belt(arch - 0.1)
		line(SIDES, [Vector2(front + 0.02, shape.belt(front) + 0.02), Vector2(front - 0.03, 0.62), Vector2(front - 0.01, foot + 0.10), Vector2(front + 0.05, foot)], GAP)
		line(SIDES, [Vector2(middle + 0.01, shape.belt(middle)), Vector2(middle - 0.01, foot)], GAP)
		var back := PackedVector2Array([Vector2(arch + 0.16, hip + 0.03), Vector2(arch - 0.02, shape.size.wheel + r + clad + 0.12)])
		for i in 5:
			back.append(Vector2(arch, shape.size.wheel) + Vector2.from_angle(lerpf(2.0, 3.0, i / 4.0)) * (r + clad * 0.7 + 0.05))
		back.append(Vector2(arch - r - clad - 0.02, foot))
		line(SIDES, back, GAP)
		line(SIDES, [Vector2(front + 0.05, foot), Vector2(arch - r - clad - 0.02, foot)], GAP)
		# Bumper joints and the bonnet's edge.
		var nose: float = -shape.size.length * 0.5
		line(SIDES, [Vector2(axles[0] - r * 0.86, shape.size.wheel + r * 0.62), Vector2(axles[0] - r - 0.05, shape.belt(axles[0] - r) - 0.17)], GAP, 0.006)
		line(SIDES, [Vector2(arch + r * 0.86, shape.size.wheel + r * 0.62), Vector2(-nose - 0.30, shape.belt(1.8) - 0.33)], GAP, 0.006)
		# Handles: a light catch over a dark hollow.
		for z: float in [middle - 0.17, arch - 0.14]:
			var y := shape.belt(z) - 0.115
			fill(SIDES, box(z - 0.10, z + 0.10, y - 0.030, y - 0.004), GAP)
			fill(SIDES, box(z - 0.105, z + 0.105, y - 0.010, y + 0.016), CHROME if form.face == "wide" else SHINE)
		line(SIDES, [Vector2(arch + 0.32, shape.belt(arch) - 0.10), Vector2(arch + 0.48, shape.belt(arch) - 0.10), Vector2(arch + 0.48, shape.belt(arch) - 0.25), Vector2(arch + 0.32, shape.belt(arch) - 0.25), Vector2(arch + 0.32, shape.belt(arch) - 0.10)], GAP, 0.005)

	## The front or rear window, drawn into both views it may be seen in.
	func _screen(from: float, to: float, front: bool) -> void:
		for view: int in [TOP, FRONT if front else REAR]:
			for ring: Array in [[0.0, PIANO], [0.03, GLASS]]:
				var inset: float = ring[0]
				var out := PackedVector2Array([Vector2.ZERO])
				for i in 7:
					var z := lerpf(from + inset, to - inset, i / 6.0)
					var over := shape.rib(shape.edge(z))
					out.append(Shape.flat(view, Vector3(over[4].x - 0.012 - inset * 0.8, over[5].y, z)))
				out[0] = Shape.flat(view, Vector3(-0.05, shape.top(from + inset), from + inset))
				out.append(Shape.flat(view, Vector3(-0.05, shape.top(to - inset), to - inset)))
				if view == TOP:
					out[0].y = -0.05
					out[-1].y = -0.05
				else:
					out[0].x = -0.05
					out[-1].x = -0.05
				fill(view, out, ring[1])

	func _front() -> void:
		var form := shape.form
		var up: float = form.belt[0].y
		var w: float = shape.size.width * 0.5
		var sill: float = form.sill
		var z: float = -shape.size.length * 0.5
		line(FRONT, [Vector2(-0.05, up + 0.012), Vector2(w * 0.62, up + 0.022), Vector2(w, up + 0.06)], GAP, 0.010)
		# Lower intake and its lip.
		fill(FRONT, [Vector2(-0.05, sill + 0.28), Vector2(w * 0.60, sill + 0.28), Vector2(w * 0.72, sill + 0.16), Vector2(w * 0.66, sill + 0.05), Vector2(-0.05, sill + 0.05)], PLASTIC)
		fill(FRONT, [Vector2(-0.05, sill + 0.255), Vector2(w * 0.575, sill + 0.255), Vector2(w * 0.66, sill + 0.155), Vector2(w * 0.62, sill + 0.08), Vector2(-0.05, sill + 0.08)], DARK)
		for i in 3:
			line(FRONT, [Vector2(-0.05, sill + 0.115 + i * 0.045), Vector2(w * 0.62, sill + 0.115 + i * 0.045)], PLASTIC, 0.010)
		fill(FRONT, box(-0.05, w, 0.0, sill + 0.035), PLASTIC)
		var tall: bool = form.face == "tall"
		# Fog lamp corner.
		var fog := up - (0.36 if tall else 0.27)
		fill(FRONT, [Vector2(w * 0.76, fog + 0.05), Vector2(w * 0.94, fog + 0.09), Vector2(w * 0.95, fog - 0.10), Vector2(w * 0.80, fog - 0.09)], PIANO)
		disc(FRONT, Vector2(w * 0.86, fog - 0.01), 0.040, HOUSING)
		if tall:
			fill(FRONT, box(-0.05, w, 0.0, sill + 0.10), PLASTIC)
			fill(FRONT, [Vector2(-0.05, up - 0.03), Vector2(w * 0.60, up - 0.03), Vector2(w * 0.54, up - 0.26), Vector2(w * 0.42, up - 0.31), Vector2(-0.05, up - 0.31)], CHROME)
			fill(FRONT, [Vector2(-0.05, up - 0.045), Vector2(w * 0.578, up - 0.045), Vector2(w * 0.522, up - 0.25), Vector2(w * 0.41, up - 0.293), Vector2(-0.05, up - 0.293)], DARK)
			for i in 5:
				line(FRONT, [Vector2(-0.05, up - 0.085 - i * 0.042), Vector2(w * (0.565 - 0.012 * i), up - 0.085 - i * 0.042)], PLASTIC, 0.014)
			line(FRONT, [Vector2(-0.05, up - 0.165), Vector2(w * 0.54, up - 0.165)], CHROME, 0.016)
		else:
			fill(FRONT, [Vector2(-0.05, up - 0.015), Vector2(w * 0.52, up - 0.02), Vector2(w * 0.46, up - 0.125), Vector2(w * 0.36, up - 0.155), Vector2(-0.05, up - 0.155)], DARK)
			for i in 3:
				line(FRONT, [Vector2(-0.05, up - 0.05 - i * 0.034), Vector2(w * (0.50 - 0.02 * i), up - 0.05 - i * 0.034)], CHROME if form.face == "wide" or i == 0 else PLASTIC, 0.010)
		# Headlamps wrap round the corner: the same heights in both views.
		var inner := w * (0.60 if tall else 0.53)
		var high := up + 0.012
		var low := up - (0.155 if tall else 0.125)
		var lamp := PackedVector2Array([Vector2(inner, high - 0.02), Vector2(w * 0.80, high + 0.018), Vector2(w * 1.05, high + 0.055), Vector2(w * 1.05, low + 0.045), Vector2(w * 0.78, low), Vector2(inner + 0.05, low + 0.03)])
		fill(FRONT, Geometry2D.offset_polygon(lamp, 0.008)[0], GAP)
		fill(FRONT, lamp, HOUSING)
		var side := PackedVector2Array([Vector2(z - 0.1, high + 0.04), Vector2(z + 0.24, high + 0.055), Vector2(z + 0.60, high + 0.095), Vector2(z + 0.50, high + 0.045), Vector2(z + 0.24, low + 0.045), Vector2(z - 0.1, low + 0.03)])
		fill(SIDES, Geometry2D.offset_polygon(side, 0.008)[0], GAP)
		fill(SIDES, side, HOUSING)
		var mid := (high + low) * 0.5
		disc(FRONT, Vector2(w * 0.855, mid + 0.006), 0.048, CHROME)
		disc(FRONT, Vector2(w * 0.855, mid + 0.006), 0.042, PIANO)
		disc(FRONT, Vector2(w * 0.855, mid + 0.006), 0.026, BULB)
		fill(FRONT, [Vector2(w * 0.655, mid + 0.020), Vector2(w * 0.785, mid + 0.026), Vector2(w * 0.770, mid - 0.026), Vector2(w * 0.680, mid - 0.022)], PIANO)
		fill(FRONT, [Vector2(w * 0.675, mid + 0.012), Vector2(w * 0.772, mid + 0.016), Vector2(w * 0.762, mid - 0.016), Vector2(w * 0.690, mid - 0.014)], BULB)
		line(FRONT, [Vector2(inner + 0.03, high - 0.032), Vector2(w * 0.80, high), Vector2(w * 0.98, high + 0.03)], BULB, 0.016)
		line(FRONT, [Vector2(inner + 0.07, low + 0.030), Vector2(w * 0.78, low + 0.014), Vector2(w * 0.98, low + 0.05)], CHROME, 0.008)
		fill(SIDES, [Vector2(z + 0.26, low + 0.070), Vector2(z + 0.38, low + 0.085), Vector2(z + 0.38, low + 0.100), Vector2(z + 0.26, low + 0.090)], AMBER)

	func _back() -> void:
		var form := shape.form
		var up: float = form.belt[-1].y
		var w: float = shape.size.width * 0.5
		var sill: float = form.sill
		var z: float = shape.size.length * 0.5
		var tall: bool = form.face == "tall"
		var bumper := sill + (0.40 if tall else 0.36)
		line(REAR, [Vector2(-0.05, bumper), Vector2(w * 0.70, bumper), Vector2(w, bumper + 0.05)], GAP, 0.010)
		fill(REAR, [Vector2(-0.05, sill + 0.20), Vector2(w * 0.62, sill + 0.20), Vector2(w * 0.76, sill + 0.08), Vector2(w, sill + 0.06), Vector2(w, 0.0), Vector2(-0.05, 0.0)], PLASTIC)
		if form.has("cladding") and form.cladding > 0.1:
			fill(REAR, box(-0.05, w, 0.0, sill + 0.24), PLASTIC)
		fill(REAR, box(w * 0.66, w * 0.90, sill + 0.245, sill + 0.275), RED)
		# Boot lid and the recess for the plate, which hangs at `plate_back`.
		var plate: float = form.get("plate_back", 0.60)
		line(REAR, [Vector2(w * 0.60, bumper), Vector2(w * 0.63, up - 0.03), Vector2(w * 0.60, up + 0.05)], GAP, 0.008)
		fill(REAR, [Vector2(-0.05, plate + 0.095), Vector2(0.31, plate + 0.095), Vector2(0.33, plate - 0.075), Vector2(-0.05, plate - 0.075)], SHADE)
		fill(REAR, box(-0.05, 0.31, plate + 0.075, plate + 0.105), CHROME if form.face != "low" else GAP)
		# Tail lamps.
		var high := up - 0.045
		var low := up - (0.25 if tall else 0.20)
		var lamp := PackedVector2Array([Vector2(w * 0.50, high - 0.02), Vector2(w * 0.80, high), Vector2(w * 1.05, high + 0.02), Vector2(w * 1.05, low + 0.02), Vector2(w * 0.74, low), Vector2(w * 0.54, high - 0.10)])
		var side := PackedVector2Array([Vector2(z + 0.1, high + 0.02), Vector2(z - 0.24, high + 0.015), Vector2(z - 0.44, high - 0.015), Vector2(z - 0.30, low + 0.06), Vector2(z - 0.20, low + 0.02), Vector2(z + 0.1, low + 0.02)])
		fill(REAR, Geometry2D.offset_polygon(lamp, 0.007)[0], GAP)
		fill(SIDES, Geometry2D.offset_polygon(side, 0.007)[0], GAP)
		fill(REAR, lamp, RED)
		fill(SIDES, side, RED)
		line(REAR, [Vector2(w * 0.53, high - 0.035), Vector2(w * 0.80, high - 0.028), Vector2(w * 1.02, high - 0.012)], RED_BULB, 0.022)
		line(REAR, [Vector2(w * 0.76, low + 0.028), Vector2(w * 1.02, low + 0.045)], RED_BULB, 0.018)
		line(SIDES, [Vector2(z + 0.1, high - 0.010), Vector2(z - 0.22, high - 0.012), Vector2(z - 0.36, high - 0.030)], RED_BULB, 0.018)
		fill(REAR, [Vector2(w * 0.78, (high + low) * 0.5 + 0.014), Vector2(w * 0.94, (high + low) * 0.5 + 0.020), Vector2(w * 0.94, (high + low) * 0.5 - 0.022), Vector2(w * 0.78, (high + low) * 0.5 - 0.022)], AMBER)
		if form.face == "wide":
			line(REAR, [Vector2(-0.05, high - 0.040), Vector2(w * 0.54, high - 0.036)], RED_BULB, 0.020)

	## White and black squares that swell towards the tail, and the word on the lamp.
	func _taxi() -> void:
		var from := -0.92
		var to := 1.02
		var n := 22
		for i in n:
			var z := lerpf(from, to, float(i) / n)
			var z1 := lerpf(from, to, float(i + 1) / n)
			var mid := 0.655
			var h0 := lerpf(0.018, 0.085, float(i) / n)
			var h1 := lerpf(0.018, 0.085, float(i + 1) / n)
			for half in 2:
				var sign_y := 1.0 if half == 0 else -1.0
				fill(SIDES, [Vector2(z, mid), Vector2(z1, mid), Vector2(z1, mid + h1 * sign_y), Vector2(z, mid + h0 * sign_y)], INK if (i + half) % 2 else WHITE)
		var spot := shape.wheel_spot + Vector2(130, -100)
		draw_rect(Rect2(spot, Vector2(120, 44)), Color(0, 0.4, 0) if made else Color(0.98, 0.50, 0.04))
		draw_string(face, spot + Vector2(0, 34), "ТАКСИ", HORIZONTAL_ALIGNMENT_CENTER, 120, 33, _ink(INK))


	# Vans

	func _van() -> void:
		var form := shape.form
		var axles := [shape.size.front_axle, shape.size.front_axle + shape.size.wheelbase]
		if shape.kind == "van_parcel":
			_parcels()
		fill(SIDES, box(-9.0, 9.0, 0.0, 0.42), PLASTIC)
		fill(SIDES, box(-1.55, 2.97, 0.72, 0.80), PLASTIC)
		for axle: float in axles:
			disc(SIDES, Vector2(axle, shape.size.wheel), form.arch + 0.055, PLASTIC)
			disc(SIDES, Vector2(axle, shape.size.wheel), form.arch + 0.010, DARK)
		_side_windows()
		_screen(form.screens[0] + 0.06, form.screens[1] - 0.05, true)
		# Cab door, sliding door with its rail, panel seams.
		line(SIDES, [Vector2(-1.94, 1.24), Vector2(-1.55, 1.02), Vector2(-1.55, 0.44), Vector2(-0.92, 0.44), Vector2(-0.92, 2.06), Vector2(-1.45, 2.10)], GAP, 0.010)
		line(RIGHT, [Vector2(-0.84, 0.44), Vector2(-0.84, 2.24), Vector2(0.44, 2.24), Vector2(0.44, 0.44)], GAP, 0.012)
		line(RIGHT, [Vector2(0.44, 1.30), Vector2(1.78, 1.30)], GAP, 0.022)
		for z: float in [0.62, 1.72, 2.70] if shape.kind == "van" else []:
			line(SIDES, [Vector2(z, 0.84), Vector2(z, 2.42)], SHADE, 0.012)
		line(SIDES, [Vector2(-0.75, 2.44), Vector2(2.88, 2.44)], SHADE, 0.014)
		for z: float in [-1.02, -0.70]:
			fill(SIDES, box(z - 0.09, z + 0.09, 1.06, 1.12), PLASTIC)
		_van_ends()

	func _van_ends() -> void:
		# Nose: a grey bumper, a dark grille, tall lamps that wrap round.
		fill(FRONT, box(-0.05, 1.1, 0.0, 0.66), PLASTIC)
		fill(FRONT, box(-0.05, 0.58, 0.36, 0.58), DARK)
		disc(FRONT, Vector2(0.78, 0.50), 0.055, HOUSING)
		fill(FRONT, [Vector2(-0.05, 0.955), Vector2(0.52, 0.955), Vector2(0.46, 0.70), Vector2(-0.05, 0.70)], DARK)
		for i in 4:
			line(FRONT, [Vector2(-0.05, 0.74 + i * 0.058), Vector2(0.465 + i * 0.014, 0.74 + i * 0.058)], CHROME if i == 3 else PLASTIC, 0.018)
		line(FRONT, [Vector2(-0.05, 1.0), Vector2(0.60, 1.0), Vector2(0.98, 1.08)], GAP, 0.012)
		fill(FRONT, [Vector2(0.58, 0.96), Vector2(0.74, 1.05), Vector2(1.1, 1.12), Vector2(1.1, 0.80), Vector2(0.72, 0.76), Vector2(0.60, 0.80)], HOUSING)
		fill(SIDES, [Vector2(-3.1, 1.11), Vector2(-2.62, 1.12), Vector2(-2.50, 1.13), Vector2(-2.62, 0.90), Vector2(-3.1, 0.80)], HOUSING)
		disc(FRONT, Vector2(0.72, 0.89), 0.062, BULB)
		disc(FRONT, Vector2(0.86, 0.93), 0.045, BULB)
		fill(FRONT, [Vector2(0.60, 0.79), Vector2(0.95, 0.82), Vector2(0.95, 0.795), Vector2(0.60, 0.765)], AMBER)
		# Tail: two tall doors, hinges, upright lamps.
		fill(REAR, box(-0.05, 1.1, 0.0, 0.50), PLASTIC)
		line(REAR, [Vector2(0.0, 0.52), Vector2(0.0, 2.52)], GAP, 0.022)
		line(REAR, [Vector2(-0.05, 0.52), Vector2(0.86, 0.52), Vector2(0.86, 2.45), Vector2(0.78, 2.53), Vector2(-0.05, 2.53)], GAP, 0.012)
		for y: float in [0.72, 1.50, 2.25]:
			fill(REAR, box(0.83, 0.93, y - 0.05, y + 0.05), SHADE)
		fill(REAR, box(0.05, 0.12, 1.02, 1.30), PLASTIC)
		fill(REAR, box(0.10, 0.78, 1.55, 2.25), SHADE)
		fill(REAR, box(0.88, 1.05, 0.72, 1.36), PLASTIC)
		fill(REAR, box(0.895, 1.05, 0.98, 1.34), RED)
		fill(REAR, box(0.895, 1.05, 1.24, 1.32), RED_BULB)
		fill(REAR, box(0.895, 1.05, 0.87, 0.96), AMBER)
		fill(REAR, box(0.895, 1.05, 0.75, 0.85), HOUSING)
		fill(SIDES, box(2.86, 3.1, 0.75, 1.34), RED)
		fill(REAR, box(-0.05, 0.24, 2.555, 2.585), RED)

	## An invented parcel service: a magpie's black, white and teal.
	func _parcels() -> void:
		var teal := [Color(0.0, 0.52, 0.52), Color(0, 0.6, 0)]
		var deep := [Color(0.02, 0.12, 0.17), Color(0, 0.6, 0)]
		var wave := PackedVector2Array([Vector2(3.0, 0.3), Vector2(3.0, 2.7)])
		var crest := PackedVector2Array([Vector2(3.0, 0.3), Vector2(3.0, 2.30)])
		for i in 17:
			var t := i / 16.0
			wave.append(Vector2(lerpf(1.55, -0.35, t), lerpf(2.7, 0.3, smoothstep(0.0, 1.0, t)) + 0.10 * sin(t * 9.0)))
			crest.append(Vector2(lerpf(2.35, 0.75, t), lerpf(2.30, 0.3, smoothstep(0.0, 1.0, t))))
		fill(SIDES, wave, teal)
		fill(SIDES, crest, deep)
		fill(REAR, box(-0.05, 1.1, 0.5, 1.42), teal)
		_words("СОРОКА", 0.05, 1.86, 0.52, deep)
		_words("посылки за вечер", -0.10, 1.53, 0.145, deep)

	## Words along both sides, so that they read the right way round on each. `z` is where they start towards the nose, `y` their foot.
	func _words(text: String, z: float, y: float, tall: float, stuff: Array, sides := [RIGHT, LEFT]) -> void:
		for view: int in sides:
			var px: float = shape.grain[view]
			var points := roundi(tall * px)
			var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
			var at := shape.spot(view, Vector2(z - 0.9, y))
			if view == RIGHT:
				draw_set_transform(at + Vector2(wide, 0), 0.0, Vector2(-1, 1))
			else:
				draw_set_transform(at)
			draw_string(face, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, points, _ink(stuff))
			draw_set_transform(Vector2.ZERO)

	# Electric bus

	func _bus() -> void:
		draw_rect(Rect2(shape.corner[TOP], Vector2(760, 90)), _ink(PAINT))
		for view: int in [RIGHT, LEFT]:
			fill(view, box(-9.0, 9.0, 0.0, 0.37), PLASTIC)
			fill(view, box(-5.62, 5.42 if view == RIGHT else 4.70, 0.96, 2.62), PIANO)
			var doors := [-4.84, -0.28, 4.10] if view == RIGHT else []
			var panes := [[-4.12, -2.62], [-2.55, -1.05], [0.49, 1.90], [1.97, 3.33], [4.87, 5.36]] if view == RIGHT else [[-4.30, -2.75], [-2.68, -1.13], [-1.06, 0.49], [0.56, 2.11], [2.18, 3.73], [3.80, 4.64]]
			for pane: Array in panes:
				fill(view, box(pane[0] + 0.03, pane[1] - 0.03, 1.02, 2.56), GLASS)
				if pane[1] - pane[0] > 1.2:
					line(view, [Vector2(pane[0], 2.20), Vector2(pane[1], 2.20)], PIANO, 0.030)
			for z: float in doors:
				fill(view, box(z - 0.70, z + 0.70, 0.36, 2.62), PIANO)
				for side: float in [-1.0, 1.0]:
					fill(view, box(minf(z + side * 0.05, z + side * 0.62), maxf(z + side * 0.05, z + side * 0.62), 0.46, 2.50), GLASS)
					line(view, [Vector2(z + side * 0.13, 0.75), Vector2(z + side * 0.13, 1.75)], POLE, 0.030)
			# Driver's window comes lower.
			fill(view, [Vector2(-5.56, 0.92), Vector2(-4.52, 0.92), Vector2(-4.52, 2.55), Vector2(-5.44, 2.55)] if view == LEFT else [Vector2(-5.60, 1.02), Vector2(-5.58, 1.02), Vector2(-5.58, 2.5)], GLASS)
			for axle: float in [-3.28, 2.70]:
				disc(view, Vector2(axle, 0.48), 0.645, PIANO)
				disc(view, Vector2(axle, 0.48), 0.605, DARK)
			for z: float in [-4.0, -2.3, -1.2, 0.8, 1.8, 3.4, 4.9]:
				line(view, [Vector2(z, 0.37), Vector2(z, 0.93)], GAP, 0.012)
			for z: float in [-2.45, -0.95 if view == LEFT else 0.95, 1.7, 3.6, 5.2]:
				fill(view, box(z - 0.05, z + 0.05, 0.39, 0.43), AMBER)
			_lace(view, -5.45, 5.75)
		_words("электробус", -0.95, 0.56, 0.30, WHITE, [LEFT])
		_words("электробус", 1.55, 0.56, 0.26, WHITE, [RIGHT])
		var dice := RandomNumberGenerator.new()
		dice.seed = 3
		for view: int in [RIGHT, LEFT]:
			for i in 16:
				_flake(view, Vector2(dice.randf_range(4.95 if view == LEFT else 5.52, 5.75), 0.75 + i * 0.115), dice.randf_range(0.05, 0.13))
			for i in 10:
				_flake(view, Vector2(3.55 + i * 0.22, 0.48 + 0.40 * dice.randf()), dice.randf_range(0.04, 0.09))
		_bus_ends()
		_routes()

	func _bus_ends() -> void:
		fill(FRONT, [Vector2(-0.05, 0.98), Vector2(1.02, 1.02), Vector2(1.3, 1.10), Vector2(1.3, 2.62), Vector2(1.06, 2.84), Vector2(-0.05, 2.84)], PIANO)
		fill(FRONT, [Vector2(-0.05, 1.03), Vector2(1.00, 1.07), Vector2(1.10, 1.20), Vector2(1.06, 2.40), Vector2(0.98, 2.49), Vector2(-0.05, 2.49)], GLASS)
		line(FRONT, [Vector2(0.08, 1.05), Vector2(0.86, 1.13)], INK, 0.022)
		line(FRONT, [Vector2(0.72, 1.05), Vector2(0.42, 1.60)], INK, 0.018)
		fill(FRONT, box(-0.05, 1.3, 0.0, 0.40), PLASTIC)
		line(FRONT, [Vector2(-0.05, 0.56), Vector2(0.62, 0.56), Vector2(0.70, 0.92)], GAP, 0.010)
		fill(FRONT, [Vector2(0.70, 0.86), Vector2(1.3, 0.96), Vector2(1.3, 0.66), Vector2(1.05, 0.58), Vector2(0.74, 0.60)], PIANO)
		for x: float in [0.82, 0.99]:
			disc(FRONT, Vector2(x, 0.72), 0.062, HOUSING)
			disc(FRONT, Vector2(x, 0.72), 0.050, BULB)
		line(FRONT, [Vector2(0.74, 0.83), Vector2(1.12, 0.89)], BULB, 0.018)
		fill(FRONT, box(1.08, 1.16, 0.66, 0.80), AMBER)
		disc(FRONT, Vector2(0.86, 0.47), 0.045, HOUSING)
		# Tail.
		fill(REAR, [Vector2(-0.05, 1.42), Vector2(0.92, 1.42), Vector2(0.98, 1.50), Vector2(0.96, 2.42), Vector2(-0.05, 2.42)], PIANO)
		fill(REAR, [Vector2(-0.05, 1.47), Vector2(0.88, 1.47), Vector2(0.92, 1.53), Vector2(0.90, 2.36), Vector2(-0.05, 2.36)], GLASS)
		fill(REAR, box(-0.05, 0.32, 2.45, 2.76), PIANO)
		fill(REAR, box(-0.05, 1.3, 0.0, 0.46), PLASTIC)
		line(REAR, [Vector2(-0.05, 1.32), Vector2(0.90, 1.32), Vector2(0.90, 0.52), Vector2(-0.05, 0.52)], GAP, 0.012)
		for i in 5:
			line(REAR, [Vector2(-0.05, 0.98 + i * 0.05), Vector2(0.62, 0.98 + i * 0.05)], GAP, 0.018)
		fill(REAR, [Vector2(0.99, 0.72), Vector2(1.17, 0.72), Vector2(1.17, 1.52), Vector2(0.99, 1.46)], PIANO)
		for i in 4:
			disc(REAR, Vector2(1.08, 0.82 + i * 0.18), 0.070, [HOUSING, AMBER, RED_BULB, RED_BULB][i])
		fill(REAR, box(0.4, 0.62, 2.62, 2.66), RED_BULB)
		for view: int in [REAR]:
			_lace(view, 0.40, 1.25)
			for at: Vector3 in [Vector3(0.98, 2.30, 0.09), Vector3(1.04, 1.95, 0.07), Vector3(0.97, 1.66, 0.06), Vector3(0.40, 0.72, 0.13), Vector3(0.72, 0.84, 0.08), Vector3(0.12, 0.84, 0.07)]:
				_flake(view, Vector2(at.x, at.y), at.z)

	## New Year lace: scallops along the roof edge with snowflakes hanging from them.
	func _lace(view: int, from: float, to: float) -> void:
		var step := 0.28
		var i := 0
		var x := from + step * 0.5
		while x < to:
			for ring: Array in [[0.135, 0.016], [0.085, 0.011]]:
				var arc := PackedVector2Array()
				for k in 11:
					arc.append(Vector2(x, 2.86) + Vector2.from_angle(PI + PI * k / 10.0) * ring[0] * Vector2(1.0, 1.15))
				line(view, arc, WHITE, ring[1])
			disc(view, Vector2(x, 2.80), 0.020, WHITE)
			disc(view, Vector2(x + step * 0.5, 2.81), 0.024, WHITE)
			line(view, [Vector2(x - step * 0.5, 2.88), Vector2(x + step * 0.5, 2.88)], WHITE, 0.022)
			var drop: float = [0.18, 0.31, 0.22, 0.40][i % 4]
			line(view, [Vector2(x, 2.71), Vector2(x, 2.86 - drop + 0.05)], WHITE, 0.007)
			_flake(view, Vector2(x, 2.86 - drop - 0.05), [0.055, 0.095, 0.060, 0.080][i % 4])
			i += 1
			x += step

	func _flake(view: int, at: Vector2, radius: float) -> void:
		var wide := maxf(radius * 0.13, 0.008)
		for i in 6:
			var way := Vector2.from_angle(TAU * i / 6.0 + PI / 6.0)
			line(view, [at, at + way * radius], WHITE, wide)
			for side: float in [-0.9, 0.9]:
				line(view, [at + way * radius * 0.55, at + way * radius * 0.55 + way.rotated(side) * radius * 0.36], WHITE, wide * 0.8)

	func _routes() -> void:
		var from: Vector2 = shape.corner.routes
		for i in KitVehicles.routes.size():
			var at := from + Vector2(0, i * 76)
			draw_rect(Rect2(at, Vector2(512, 72)), _ink(INK))
			var ink := Color(0, 0.4, 0) if made else Color(1.0, 0.42, 0.03)
			draw_string(face, at + Vector2(4, 60), KitVehicles.routes[i][0], HORIZONTAL_ALIGNMENT_CENTER, 128, 62, ink)
			draw_string(face, at + Vector2(146, 53), KitVehicles.routes[i][1], HORIZONTAL_ALIGNMENT_CENTER, 360, 46, ink)
			if not made: # rows of single diodes
				for k in 128:
					draw_line(at + Vector2(k * 4, 0), at + Vector2(k * 4, 72), Color(0.02, 0.01, 0.0, 0.75), 1.0)
				for k in 18:
					draw_line(at + Vector2(0, k * 4), at + Vector2(512, k * 4), Color(0.02, 0.01, 0.0, 0.75), 1.0)

	# Snow plough

	func _truck() -> void:
		var form := shape.form
		# Cab: orange with a blue sill and a dark step.
		fill(SIDES, box(-3.6, -1.3, 0.0, 0.98), PLASTIC)
		fill(SIDES, box(-3.6, -1.3, 1.28, 1.44), BLUE)
		disc(SIDES, Vector2(shape.size.front_axle, 0.5), form.arch + 0.05, PLASTIC)
		disc(SIDES, Vector2(shape.size.front_axle, 0.5), form.arch + 0.01, DARK)
		_side_windows()
		_screen(form.screens[0] + 0.03, form.screens[1] - 0.02, true)
		line(SIDES, [Vector2(-3.12, 1.74), Vector2(-3.10, 1.30), Vector2(-2.90, 1.02)], GAP, 0.012)
		line(SIDES, [Vector2(-1.92, 1.0), Vector2(-1.92, 2.62), Vector2(-2.9, 2.62)], GAP, 0.012)
		fill(SIDES, box(-2.16, -1.98, 1.54, 1.60), PLASTIC)
		for i in 4:
			line(SIDES, [Vector2(-1.80, 1.86 + i * 0.09), Vector2(-1.58, 1.86 + i * 0.09)], GAP, 0.03)
		fill(FRONT, box(-0.05, 1.3, 0.0, 1.02), PLASTIC)
		fill(FRONT, box(-0.05, 1.3, 1.02, 1.10), BLUE)
		fill(FRONT, box(-0.05, 0.80, 1.16, 1.66), DARK)
		for i in 5:
			line(FRONT, [Vector2(-0.05, 1.21 + i * 0.10), Vector2(0.80, 1.21 + i * 0.10)], PLASTIC, 0.035)
		fill(FRONT, box(0.66, 1.12, 0.82, 1.00), HOUSING)
		disc(FRONT, Vector2(0.78, 0.91), 0.070, BULB)
		disc(FRONT, Vector2(0.95, 0.91), 0.055, BULB)
		fill(FRONT, box(1.04, 1.12, 0.84, 0.98), AMBER)
		# Tank: darker orange, straps, a blue band with the service's name.
		fill(SIDES, box(-1.25, 3.9, 1.0, 2.9), SWATCHES.deep)
		fill(SIDES, box(-0.95, 3.45, 1.80, 2.12), BLUE)
		for z: float in [-0.55, 0.62, 1.80, 2.95]:
			line(SIDES, [Vector2(z, 1.0), Vector2(z, 2.9)], PLASTIC, 0.07)
		fill(REAR, box(-0.05, 1.3, 1.45, 2.9), SWATCHES.deep)
		line(REAR, [Vector2(0.34, 1.45), Vector2(0.34, 2.62)], STEEL, 0.035)
		line(REAR, [Vector2(0.72, 1.45), Vector2(0.72, 2.62)], STEEL, 0.035)
		for i in 5:
			line(REAR, [Vector2(0.34, 1.55 + i * 0.22), Vector2(0.72, 1.55 + i * 0.22)], STEEL, 0.03)
		var red := [Color(0.80, 0.06, 0.04), Color(0, 0.6, 0)]
		_stripes(Rect2(shape.corner.stripes, Vector2(96, 60)), 24.0, red)
		# Blade: black, scraped to bare steel at the foot, with stripes along its upper edge.
		var from: Vector2 = shape.corner.blade
		draw_rect(Rect2(from, Vector2(320, 124)), _ink(DARK))
		_stripes(Rect2(from, Vector2(320, 30)), 40.0, red)
		draw_rect(Rect2(from + Vector2(0, 104), Vector2(320, 20)), _ink(STEEL))
		var dice := RandomNumberGenerator.new()
		dice.seed = 5
		for i in 40:
			var at := from + Vector2(dice.randf_range(4, 300), dice.randf_range(62, 104))
			draw_line(at, at + Vector2(dice.randf_range(6, 40), dice.randf_range(-2, 3)), _ink(STEEL), dice.randf_range(0.8, 3.0))
		from = shape.corner.brush
		draw_rect(Rect2(from, Vector2(150, 60)), _ink([Color(0.10, 0.16, 0.30), Color(0, 0, 0)]))
		for i in 75:
			draw_line(from + Vector2(i * 2, 0), from + Vector2(i * 2 + dice.randf_range(-3, 3), 60), _ink([Color(0.16, 0.22, 0.36) if i % 3 else Color(0.05, 0.06, 0.09), Color.BLACK]), 1.2)

	func _stripes(area: Rect2, wide: float, stuff: Array) -> void:
		draw_rect(area, _ink(WHITE))
		var frame := PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)])
		var x := area.position.x - area.size.y
		while x < area.end.x:
			var band := PackedVector2Array([Vector2(x, area.end.y), Vector2(x + wide * 0.5, area.end.y), Vector2(x + wide * 0.5 + area.size.y, area.position.y), Vector2(x + area.size.y, area.position.y)])
			for piece in Geometry2D.intersect_polygons(band, frame):
				draw_colored_polygon(piece, _ink(stuff))
			x += wide


# --- To look at ----------------------------------------------------------------

func demo() -> Array:
	var x := 5.2
	var i := 0
	for z: float in [-8.0, -13.6, -19.2, -24.8, -30.4, -36.0, -41.6, -47.2, -52.8, -58.4, -64.0, -69.6, -75.2, -80.8, -86.4]:
		var kind: String = ["sedan", "crossover", "hatch", "taxi", "suv"][i % 5]
		parked(kind, Transform3D(Basis.IDENTITY, Vector3(x, 0, z)), {"seed": i, "snow": [0.0, 1.0, 0.35, 0.0, 1.0, 1.0, 0.0, 0.8][i % 8] if kind != "taxi" else 0.0})
		i += 1
	parked("van", Transform3D(Basis.IDENTITY, Vector3(-5.6, 0, -9)), {"seed": 1})
	parked("van_parcel", Transform3D(Basis.IDENTITY, Vector3(-5.6, 0, -16)), {"seed": 2})
	parked("van", Transform3D(Basis.IDENTITY, Vector3(-5.6, 0, -23)), {"seed": 3, "snow": 1.0})
	parked("electrobus", Transform3D(Basis(Vector3.UP, PI), Vector3(-5.4, 0, -36)), {"seed": 4, "snow": 0.4, "lit": 1.0})
	var bus := moving("electrobus", {"seed": 9, "snow": 0.4})
	bus.position = Vector3(1.9, 0, -112)
	town.home(bus.position).add_child(bus)
	show_lamps(bus, 18.0, 5.0)
	parked("skip_lorry", Transform3D(Basis.IDENTITY, Vector3(-6.0, 0, -62)), {"seed": 3, "snow": 0.7, "paint": Color(0.55, 0.55, 0.53)})
	var plough := moving("truck", {"seed": 3})
	plough.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(-2.0, 0, -140))
	town.home(plough.position).add_child(plough)
	show_lamps(plough, 18.0, 5.0)
	return [
		["vans", Vector3(0.5, 1.15, -2.5), Vector3(-5.0, 1.1, -13)],
		["van_front", Vector3(-0.4, 1.15, -29.5), Vector3(-5.2, 1.1, -21)],
		["parcel", Vector3(1.6, 1.15, -16.5), Vector3(-5.2, 1.3, -16)],
		["bus_front", Vector3(0.6, 1.15, -22.5), Vector3(-4.6, 1.6, -34)],
		["bus_side", Vector3(3.6, 1.15, -98.0), Vector3(2.0, 1.6, -110)],
		["bus_left", Vector3(-3.6, 1.15, -103.0), Vector3(1.6, 1.7, -111)],
		["plough", Vector3(1.2, 1.15, -124), Vector3(-1.8, 1.4, -138)],
		["plough_back", Vector3(1.2, 1.15, -151), Vector3(-1.8, 1.4, -141)],
		["bus_right", Vector3(9.4, 1.5, -107.5), Vector3(3.0, 1.6, -112)],
		["truck_side", Vector3(4.6, 1.5, -136), Vector3(-1.8, 1.5, -140)],
		["skip", Vector3(0.6, 1.15, -51.5), Vector3(-5.0, 1.5, -60)],
		["taxi_side", Vector3(2.0, 1.15, -25.6), Vector3(5.2, 0.75, -24.8)],
		["sedan_nose", Vector3(3.6, 1.15, -12.0), Vector3(5.2, 0.7, -8.6)],
		["fronts", Vector3(0.6, 1.15, -22.0), Vector3(5.4, 0.7, -17.0)],
		["row", Vector3(0, 1.15, 0), Vector3(3.6, 0.9, -14)],
		["sedan", Vector3(0.8, 1.15, -4.0), Vector3(5.2, 0.8, -8.0)],
		["crossover", Vector3(0.8, 1.15, -9.6), Vector3(5.2, 0.8, -13.6)],
		["taxi", Vector3(0.6, 1.15, -28.4), Vector3(5.2, 0.7, -24.6)],
		["back", Vector3(0.8, 1.15, -30.0), Vector3(5.2, 0.8, -36.0)],
	]
