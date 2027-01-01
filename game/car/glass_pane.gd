class_name GlassPane
extends RefCounted
## One window, cut into tiles. Each tile has its own temperature, and that decides
## what happens to the snow on it. Only numbers, no pictures.
##
## Heat comes from the blowers, the cabin air and the rubbing of the blades. It
## goes to the wind, to landing and melting snow, and to colder neighbours. At
## the rim it is lost to the air outside and does not come back.

enum { ICE, SLUSH, SOFT, WARM, VERY_WARM, HOT }

var across: int
var up: int
var half: Vector2 # half the width, and the height, in metres
var share := 1.0 # of the falling snow lands here
var side := false # a side window: its vents can be weaker, and no blade comes by
## Each blower: where its air meets the glass, where it blows, how wide it fans out, how strong it is.
var jets: Array = []

## Four numbers a tile, as the shader reads them.
var air := PackedFloat32Array() # temperature, fog inside, alcohol, warm air reaching it
var still := PackedFloat32Array() # where no blade reaches: ice, snow, water
var swept := PackedFloat32Array() # under the blades: ice, snow, water, start of the stroke that wiped it last
var before := PackedFloat32Array() # the same, just before that stroke

## How much steam from a hot cup drifts against each tile, 0 to 1. Empty while there is none.
var steam := PackedFloat32Array()

var _blown: Array[PackedFloat32Array] = [] # what each reach of the blowers brings to every tile
var _orders := [[], []] # tiles in the order the blades meet them, coming down and going up: [angle, tile, blade, segment]
var _stroke := -1
var _next := 0
const REACHES := [0.06, 0.12, 0.2, 0.32, 0.5, 0.8, 1.6]


func _init(tiles: Vector2i, size: Vector2, blowers: Array, lands := 1.0, beside := false) -> void:
	across = tiles.x
	up = tiles.y
	half = size
	jets = blowers
	share = lands
	side = beside
	for list: PackedFloat32Array in [air, still, swept, before]:
		list.resize(across * up * 4)
	fill(0.0, 0.0, 0.0)
	for reach: float in REACHES:
		_blown.append(_map(reach))


func fill(warmth: float, ice: float, snow: float, water := 0.0) -> void:
	for i in across * up:
		air[i * 4] = warmth
		air[i * 4 + 1] = 0.0
		air[i * 4 + 2] = 0.0
		for list: PackedFloat32Array in [still, swept, before]:
			list[i * 4] = ice
			list[i * 4 + 1] = snow
			list[i * 4 + 2] = water
		swept[i * 4 + 3] = -999.0
		before[i * 4 + 3] = -999.0


func place(i: int) -> Vector2:
	return Vector2(((i % across) + 0.5) / across * 2.0 * half.x - half.x, (i / across + 0.5) / up * half.y)


func tile_at(p: Vector2) -> int:
	return clampi(int((p.x + half.x) / (2.0 * half.x) * across), 0, across - 1) + clampi(int(p.y / half.y * up), 0, up - 1) * across


## Warm air on every tile when the blowers reach this far.
func _map(reach: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(across * up)
	for i in out.size():
		var p := place(i)
		var missed := 1.0
		for jet: Array in jets:
			var way: Vector2 = (jet[1] as Vector2).normalized()
			var off: Vector2 = p - jet[0]
			var along := off.dot(way)
			var wide: float = 0.045 + jet[2] * maxf(along, 0.0)
			var beside := off.dot(Vector2(-way.y, way.x)) / wide
			if along < 0.0:
				beside = Vector2(beside, along / 0.05).length()
			missed *= 1.0 - minf(jet[3] * exp(-0.5 * beside * beside - maxf(along, 0.0) / reach), 0.98)
		out[i] = 1.0 - missed
	return out


## Something hot stands below this place of the glass. Its steam climbs, so it reaches further up than down.
func steam_at(p: Vector2, wide: float) -> void:
	steam.resize(across * up)
	for i in steam.size():
		var off := place(i) - p
		steam[i] = exp(-0.5 * (off.x * off.x / (wide * wide) + off.y * off.y / (wide * wide * (2.6 if off.y > 0.0 else 0.5))))


## One step of all tiles from `from` up to `to`. `blow` is the heat of the fan, `vent` how warm
## its air is, `reach` how far it gets, `landing` the snow that falls on them a second.
func step(dt: float, from: int, to: int, s: Dictionary, blow: float, vent: float, reach: float, cabin: float, speed: float, landing: float) -> void:
	var k := 0
	while k < REACHES.size() - 2 and REACHES[k + 1] < reach:
		k += 1
	var between := clampf((reach - REACHES[k]) / (REACHES[k + 1] - REACHES[k]), 0.0, 1.0)
	var short := _blown[k]
	var long := _blown[k + 1]
	var outside: float = s.outside
	var inside: float = s.inside
	var wind: float = s.still_air + s.wind * speed
	var spread: float = s.spread
	var rim: float = s.rim
	var ice_below: float = s.ice_below
	var slush_from: float = s.slush_from
	var very_warm: float = s.very_warm_from
	var hot: float = s.hot_from
	var freezing: float = s.freezing
	var melting: float = s.melting
	var ice_melting: float = s.ice_melting
	var melt_chill: float = s.melt_chill
	var antifreeze: float = s.antifreeze
	var lands := landing * share
	var land_chill: float = lands * s.snow_chill
	var fogging: float = s.fogging
	var drying: float = s.drying
	var steams: float = s.steams
	var steamed := not steam.is_empty()
	var gone: float = 1.0 - exp(-s.alcohol_dries * (1.0 + speed * 0.05) * dt)
	var washer_chill: float = s.washer_chill
	var running: float = s.running * (0.25 + speed * 0.06)
	var layers: Array[PackedFloat32Array] = [still]
	if not side:
		layers.append(swept)
	for i in range(from, to):
		var a := i * 4
		var t := air[a]
		var x := i % across
		var warm_air := lerpf(short[i], long[i], between) * blow
		air[a + 3] = warm_air
		var flow := warm_air * (vent - t) + inside * (cabin - t) - wind * (t - outside) - land_chill
		# Neighbours share their heat. The rim only loses it.
		flow += spread * ((air[a - 4] - t) if x > 0 else 0.0)
		flow += spread * ((air[a + 4] - t) if x < across - 1 else 0.0)
		flow += spread * ((air[a - across * 4] - t) if i >= across else 0.0)
		flow += spread * ((air[a + across * 4] - t) if i < across * (up - 1) else 0.0)
		if x == 0 or x == across - 1 or i < across or i >= across * (up - 1):
			flow -= rim * (t - outside)
		var alcohol := air[a + 2]
		if alcohol > 0.001:
			flow -= alcohol * gone / dt * washer_chill
			alcohol *= 1.0 - gone
			air[a + 2] = alcohol
		var feels := t + alcohol * antifreeze # what the snow notices
		for which in layers.size():
			var on := layers[which]
			var ice := on[a]
			var snow := on[a + 1]
			var water := on[a + 2]
			snow += lands * (1.0 - snow) * dt
			if feels < slush_from:
				# Water and snow freeze on, the faster the colder it is.
				var set_hard := water * minf(0.10 * (slush_from - feels) * dt, 1.0)
				water -= set_hard
				ice += set_hard * 0.6 # a crust, part ice and part slush
				snow += set_hard * 0.4
				if feels < ice_below:
					set_hard = snow * minf(freezing * (ice_below - feels) * dt, 1.0) * (1.0 - ice * 0.8)
					snow -= set_hard
					ice += set_hard
			else:
				var above := feels - slush_from
				var thawed := minf(ice, ice_melting * above * dt)
				ice -= thawed
				snow += thawed * 0.5
				water += thawed * 0.5
				var melted := snow * minf(melting * above * dt, 1.0)
				snow -= melted
				water += melted
				if which == (0 if side else 1):
					flow -= melt_chill * (thawed + melted) / dt
			# Water dries up slowly, and runs off by itself where the glass is warm enough.
			water -= water * minf((0.05 + running * smoothstep(very_warm - 6.0, very_warm + 6.0, t)) * dt, 1.0)
			on[a] = clampf(ice, 0.0, 1.0)
			on[a + 1] = clampf(snow, 0.0, 1.0)
			on[a + 2] = clampf(water, 0.0, 1.0)
		t = clampf(t + flow * dt, outside, 100.0)
		air[a] = t
		# Hot glass fogs up from there; as it cools, it dries.
		var over := (t - hot) * 0.1
		var fog := clampf(air[a + 1] + (fogging * minf(over, 1.5) if over > 0.0 else drying * maxf(over, -2.0)) * dt, 0.0, 1.0)
		if steamed: # it settles on cold glass, and dry air from the blowers carries most of it away
			var settles := steams * steam[i] * smoothstep(27.0, 8.0, t) * (1.0 - 0.75 * minf(warm_air, 1.0))
			if fog < settles:
				fog = minf(maxf(fog, air[a + 1]) + fogging * dt, settles)
		air[a + 1] = fog
	if not side:
		for i in range(from, to): # nothing to compare with until the next stroke
			if swept[i * 4 + 3] == before[i * 4 + 3]:
				for k2 in 3:
					before[i * 4 + k2] = swept[i * 4 + k2]


## Which of the six states a tile is in.
static func state_of(t: float, s: Dictionary) -> int:
	if t < s.ice_below:
		return ICE
	if t < s.slush_from:
		return SLUSH
	if t < s.warm_from:
		return SOFT
	if t < s.very_warm_from:
		return WARM
	return VERY_WARM if t < s.hot_from else HOT


# --- Blades -----------------------------------------------------------------------

## Tell the glass where the blades turn. A tile counts as wiped when a blade gets near it, so
## the shader, which knows exactly where the blade is, never has to wait for a tile.
func meet_blades(hubs: Array, length: float, to := Wipers.TO) -> void:
	var tile := Vector2(2.0 * half.x / across, half.y / up)
	_orders = [[], []]
	for i in across * up:
		for blade in hubs.size():
			var least := INF
			var most := -INF
			var far := 0.0
			var count := 0
			for ky in 7:
				for kx in 7:
					var q: Vector2 = place(i) + tile * Vector2(kx / 3.0 - 1.0, ky / 3.0 - 1.0) - hubs[blade]
					var a := q.angle()
					if q.length() < 0.10 or q.length() > length or a < Wipers.FROM or a > to:
						continue
					least = minf(least, a)
					most = maxf(most, a)
					far += q.length()
					count += 1
			if count:
				var segment := clampi(int((far / count - 0.10) / (length - 0.10) * Wipers.SEGMENTS), 0, Wipers.SEGMENTS - 1)
				_orders[1].append([least, i, blade, segment])
				_orders[0].append([most, i, blade, segment])
	_orders[1].sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_orders[0].sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])


## Wipe what the blades have passed since the last call.
func wipe(blades: Wipers, s: Dictionary) -> void:
	if blades.strokes != _stroke:
		if _stroke >= 0:
			_finish(blades, s)
		elif blades.strokes == 0:
			return
		_stroke = blades.strokes
		_next = 0
	var rising := _stroke % 2 == 1
	var order: Array = _orders[int(rising)]
	while _next < order.size() and (blades.angle >= order[_next][0] if rising else blades.angle <= order[_next][0] or blades.moving == 0.0):
		_pass(order[_next], blades, s)
		_next += 1


## A stroke that ended between two steps: its last tiles.
func _finish(blades: Wipers, s: Dictionary) -> void:
	var order: Array = _orders[_stroke % 2]
	while _next < order.size():
		_pass(order[_next], blades, s)
		_next += 1


func _pass(meets: Array, blades: Wipers, s: Dictionary) -> void:
	var a: int = meets[1] * 4
	var blade: int = meets[2]
	var segment: int = meets[3]
	if swept[a + 3] != blades.began: # the other blade may have been here in the same stroke
		for k in 4:
			before[a + k] = swept[a + k]
		swept[a + 3] = blades.began
	var t := air[a]
	var alcohol := air[a + 2]
	var feels := t + alcohol * float(s.antifreeze)
	var takes := grip(feels, s)
	var misses := blades.misses(blade, segment)
	var snow := swept[a + 1]
	var taken := snow * takes * (1.0 - misses)
	var stays := snow - taken
	if feels < s.ice_below: # pressed onto the glass instead
		var pressed: float = stays * s.press * (1.0 - swept[a])
		stays -= pressed
		swept[a] = minf(swept[a] + pressed, 1.0)
	elif feels > s.slush_from: # soft ice comes off bit by bit
		swept[a] *= 1.0 - 0.22 * takes * (1.0 - misses)
	swept[a + 1] = stays
	swept[a + 2] *= 1.0 - 0.92 * (1.0 - misses)
	if t < s.very_warm_from:
		air[a] = t + s.rub
	blades.gather(blade, segment, snow, t, alcohol, s)


## Share of the snow one clean stroke takes at this temperature.
static func grip(t: float, s: Dictionary) -> float:
	var ice: float = s.ice_below
	var slush: float = (s.ice_below + s.slush_from) * 0.5
	var soft: float = (s.slush_from + s.warm_from) * 0.5
	var warm: float = s.warm_from + 1.0
	if t < slush:
		return lerpf(s.wipe_ice, s.wipe_slush, clampf((t - ice) / maxf(slush - ice, 0.1), 0.0, 1.0))
	if t < soft:
		return lerpf(s.wipe_slush, s.wipe_soft, (t - slush) / maxf(soft - slush, 0.1))
	return lerpf(s.wipe_soft, s.wipe_warm, clampf((t - soft) / maxf(warm - soft, 0.1), 0.0, 1.0))


# --- Things that land on it ---------------------------------------------------------

## Slush, or fluid, round a place.
func throw(p: Vector2, wide: float, snow: float, water: float, alcohol := 0.0, chill := 0.0) -> void:
	for i in across * up:
		var a := i * 4
		var much := exp(-0.5 * place(i).distance_squared_to(p) / (wide * wide))
		if much < 0.02:
			continue
		air[a] -= chill * much
		air[a + 2] = minf(air[a + 2] + alcohol * much, 1.0)
		for list: PackedFloat32Array in [still, swept]:
			list[a + 1] = minf(list[a + 1] + snow * much, 1.0)
			list[a + 2] = minf(list[a + 2] + water * much, 1.0)


## Average of one of the numbers over the glass, or over the part the blades reach.
func mean(list: PackedFloat32Array, which: int, reached := false) -> float:
	var sum := 0.0
	var count := 0
	if reached:
		for meets: Array in _orders[1]:
			sum += list[meets[1] * 4 + which]
			count += 1
	else:
		for i in across * up:
			sum += list[i * 4 + which]
			count += 1
	return sum / maxi(count, 1)
