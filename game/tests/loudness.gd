class_name Loudness
## How loud a sound is to people, in LUFS, as broadcasters measure it (ITU-R BS.1770): what the ear
## hears less of counts less, and silence does not count at all. Music on the radio is at -8 to -14.


static func of(sound: PackedVector2Array, rate := 44100.0) -> float:
	var shelf := tan(PI * 1681.974450955533 / rate)
	var deep := tan(PI * 38.13547087602444 / rate)
	var high := pow(10.0, 3.999843853973347 / 20.0)
	var middle := pow(high, 0.4996667741545416)
	var a := 1.0 + shelf / 0.7071752369554196 + shelf * shelf
	var one := [(high + middle * shelf / 0.7071752369554196 + shelf * shelf) / a, 2.0 * (shelf * shelf - high) / a, (high - middle * shelf / 0.7071752369554196 + shelf * shelf) / a,
		2.0 * (shelf * shelf - 1.0) / a, (1.0 - shelf / 0.7071752369554196 + shelf * shelf) / a]
	a = 1.0 + deep / 0.5003270373238773 + deep * deep
	var two := [1.0, -2.0, 1.0, 2.0 * (deep * deep - 1.0) / a, (1.0 - deep / 0.5003270373238773 + deep * deep) / a]
	var x1 := Vector2.ZERO; var x2 := Vector2.ZERO
	var y1 := Vector2.ZERO; var y2 := Vector2.ZERO
	var z1 := Vector2.ZERO; var z2 := Vector2.ZERO
	var block := int(rate * 0.4)
	var blocks := PackedFloat64Array()
	var sum := 0.0
	for i in sound.size():
		var x := sound[i]
		var y: Vector2 = x * one[0] + x1 * one[1] + x2 * one[2] - y1 * one[3] - y2 * one[4]
		var z: Vector2 = y - y1 * 2.0 + y2 - z1 * two[3] - z2 * two[4]
		x2 = x1; x1 = x
		y2 = y1; y1 = y
		z2 = z1; z1 = z
		sum += z.length_squared()
		if i % block == block - 1:
			blocks.append(sum / block)
			sum = 0.0
	var loud := _mean(blocks, _power(-70.0))
	return _level(_mean(blocks, maxf(loud * 0.1, _power(-70.0))))


static func peak(sound: PackedVector2Array) -> float:
	var most := 0.0
	for one in sound:
		most = maxf(most, maxf(absf(one.x), absf(one.y)))
	return linear_to_db(most)


static func _mean(blocks: PackedFloat64Array, above: float) -> float:
	var sum := 0.0
	var count := 0
	for one in blocks:
		if one > above:
			sum += one
			count += 1
	return sum / maxi(count, 1)


static func _level(power: float) -> float:
	return -0.691 + 10.0 * log(maxf(power, 1e-12)) / log(10.0)


static func _power(level: float) -> float:
	return pow(10.0, (level + 0.691) / 10.0)
