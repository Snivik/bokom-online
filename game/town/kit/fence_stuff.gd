class_name FenceStuff
## What KitFences and FenceThings are both made of. It stands by itself, so that either of them can be
## read before the other is there.

## What a surface is made of, as numbered in kit_fence.gdshader. A half more says something else of each.
const MINERAL := 0.0
const PAINTED := 1.0
const STEEL := 2.0
const SNOW := 3.0
const ZINC := 6.0
const ICE := 7.0
const BRICK := 10.0
const TIMBER := 11.0
const PLASTER := 12.0
const RUBBLE := 13.0
const GROUND := 14.0
const RUBBER := 15.0
const RAIL := 16.0
const RUSTY := 17.0
const CLOTH := 18.0
const SIDING := 19.0
const GLOW := 20.0
const HALF_MORE := 0.5

const WHITE := Color(0.83, 0.84, 0.86) # snow
const GREY_SNOW := Color(0.60, 0.59, 0.58)


static func icicle(s: KitEdges.Shape, from: Vector3, long: float, thick := 0.011) -> void:
	s.turned(from - Vector3(0, long, 0), PackedVector2Array([Vector2(0.001, 0.0), Vector2(thick * 0.45, long * 0.5), Vector2(thick, long)]), 4)
