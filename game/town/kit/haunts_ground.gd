class_name KitHauntsGround
## The ground the three big haunts take, as x and z of their place. The corners are those of the
## walls that KitHaunts builds, so what is noted in Town.taken is what stands there. A place is
## the middle of the front: z 0 is the line between the front corners of the walls, only steps,
## porches and eaves come out in front of it.

## Round the building from the left corner at the back.
const MARANI_ROOM := [Vector2(-12.2, -11.7), Vector2(12.2, -11.7), Vector2(12.2, -3.7), Vector2(-12.2, -3.7)]
const MARANI_HOUSE := [Vector2(-6.4, -25.3), Vector2(10.1, -25.3), Vector2(10.1, -11.7), Vector2(-6.4, -11.7)]
const ARENA := [Vector2(-41.25, -55.5), Vector2(24.2, -55.5), Vector2(41.25, -55.5), Vector2(41.25, -5.2), Vector2(24.2, -5.0), Vector2(24.2, 0.0), Vector2(-37.0, 0.0), Vector2(-41.25, -2.2)]
const PRIVOZ := [Vector2(-34.5, -36.2), Vector2(-16.2, -38.4), Vector2(16.9, -47.0), Vector2(36.4, -34.8), Vector2(34.2, 0.0), Vector2(8.3, -2.7), Vector2(-14.9, -2.0), Vector2(-34.2, 0.0)]

const MARANI_DOOR := -2.6 # x of the stairs
const MARANI_LAMPS := [Vector2(-8.4, -1.9), Vector2(5.4, -1.9)]

## Convex pieces: what, outline, from and to height above the ground. Eaves begin at 4 m at most,
## because no road may run under them.
static func pieces(kind: String) -> Array:
	match kind:
		"marani":
			var all := [["house", MARANI_ROOM, 0.0, 5.8], ["house", MARANI_HOUSE, 0.0, 12.2],
				["porch", _box(MARANI_DOOR - 2.35, -3.7, MARANI_DOOR + 2.35, 0.1), 0.0, 5.7],
				["porch", _box(-13.1, -11.7, 13.1, -2.6), 4.0, 5.8], ["porch", _box(-7.2, -26.1, 10.9, -11.0), 4.0, 12.2]]
			for at: Vector2 in MARANI_LAMPS:
				all.append(["lamp", Array(Taken.disc(at, 0.22)), 0.0, 4.2])
			return all
		"polyus_arena":
			return [["house", _some(ARENA, [0, 1, 5, 6, 7]), 0.0, 17.8], ["house", _some(ARENA, [1, 2, 3, 4]), 0.0, 11.6],
				["porch", _box(2.4, 0.0, 12.2, 1.8), 0.0, 3.5], ["porch", [Vector2(-41.5, -55.7), Vector2(24.4, -55.7), Vector2(24.4, 0.5), Vector2(-37.1, 0.3), Vector2(-41.5, -2.2)], 3.6, 10.0], ["porch", _box(24.2, -55.7, 41.4, -4.9), 3.6, 10.0]]
		"privoz":
			return [["house", _some(PRIVOZ, [0, 1, 6, 7]), 0.0, 11.9], ["house", _some(PRIVOZ, [1, 2, 5, 6]), 0.0, 11.9], ["house", _some(PRIVOZ, [2, 3, 4, 5]), 0.0, 11.9],
				["porch", _box(-34.7, -1.4, -20.9, 3.9), 0.0, 3.9],
				["porch", [Vector2(-35.6, -5.2), Vector2(-14.9, -5.2), Vector2(-14.9, 0.4), Vector2(-24.0, 1.5), Vector2(-34.2, 2.5), Vector2(-35.6, 2.5)], 3.6, 5.2],
				["porch", [Vector2(-14.9, -5.2), Vector2(8.3, -5.2), Vector2(8.3, -0.6), Vector2(-6.4, 0.1), Vector2(-14.9, 0.4)], 3.6, 6.9],
				["porch", [Vector2(8.3, -5.2), Vector2(35.8, -5.2), Vector2(35.8, 1.0), Vector2(34.5, 1.9), Vector2(8.3, -0.6)], 3.6, 6.5]]
	return []


## The same where a place is, ready for Taken.note.
static func outlines(kind: String, place: Transform3D) -> Array:
	return pieces(kind).map(func(one: Array) -> Array:
		var ring := PackedVector2Array()
		for corner: Vector2 in one[1]:
			var p := place * Vector3(corner.x, 0, corner.y)
			ring.append(Vector2(p.x, p.z))
		return [one[0], ring, one[2], one[3]])


static func _box(x0: float, z0: float, x1: float, z1: float) -> Array:
	return [Vector2(x0, z0), Vector2(x1, z0), Vector2(x1, z1), Vector2(x0, z1)]


## RealCity takes four corners for a box with right angles, so one more goes into the last edge.
static func _some(corners: Array, which: Array) -> Array:
	var ring := which.map(func(k: int) -> Vector2: return corners[k])
	if ring.size() == 4:
		ring.append((ring[3] + ring[0]) * 0.5)
	return ring
