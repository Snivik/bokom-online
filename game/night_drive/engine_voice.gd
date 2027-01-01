class_name EngineVoice
extends RefCounted
## The engine of a car that has its own: loops at a few steady revs, with the gas on and off, from the driver's seat and
## from the street, faded into each other. tools/car/voice.mjs makes them from what was measured in a recording and
## says how they are mixed. This has to do the same, or a car sounds different from what was picked in the wizard.

const REVS := [700, 960, 1300, 1780, 2430, 3300, 4500, 6100] # of the loops
const LOUD := 1.33 # as loud as the engine that all cars had before: the wizard plays that one at three quarters

static var _known := {} # kind of car -> its voice, or null

var _loops := {} # "seat_on_700" -> its sound


## Null for a car that sounds like all others.
static func of(car: String) -> EngineVoice:
	var kind := CarKit.family(car)
	if not _known.has(kind):
		var folder := "res://car/models/%s/sound/" % kind
		var made: EngineVoice = null
		if ResourceLoader.exists(folder + "seat_on_700.wav"):
			made = EngineVoice.new()
			for seat: String in ["seat", "street"]:
				for gas: String in ["on", "off"]:
					for revs: int in REVS:
						var name := "%s_%s_%d" % [seat, gas, revs]
						made._loops[name] = load(folder + name + ".wav")
		_known[kind] = made
	return _known[kind]


static func loudness(revs: float, gas: float) -> float:
	return (0.34 + 0.40 * smoothstep(700.0, 5600.0, revs)) * (0.62 + 0.38 * gas)


## What to play at these revs with so much gas, 0 to 1: sound -> [how fast, how loud].
func mix(revs: float, gas: float, seat: bool) -> Dictionary:
	var at := clampf(revs, REVS[0], REVS[-1])
	var i := 0
	while i < REVS.size() - 2 and at > REVS[i + 1]:
		i += 1
	var t := log(at / REVS[i]) / log(float(REVS[i + 1]) / REVS[i]) * PI / 2.0
	var out := {}
	for one: Array in [[i, cos(t)], [i + 1, sin(t)]]:
		for on: float in [0.0, 1.0]:
			var much: float = one[1] * sqrt(gas if on else 1.0 - gas) * loudness(revs, on) * LOUD
			if much > 0.002:
				out[_loops["%s_%s_%d" % ["seat" if seat else "street", "on" if on else "off", REVS[one[0]]]]] = [clampf(revs / REVS[one[0]], 0.3, 4.0), much]
	return out


## Plays such a mix. `players` holds what sounds already, `another` makes one more player.
static func play(players: Dictionary, what: Dictionary, another: Callable) -> void:
	for sound: AudioStream in players:
		if not what.has(sound):
			players[sound].stop()
	for sound: AudioStream in what:
		if not players.has(sound):
			players[sound] = another.call()
			players[sound].stream = sound
		var player: Node = players[sound]
		player.pitch_scale = what[sound][0]
		player.volume_db = linear_to_db(what[sound][1])
		if not player.playing:
			player.play(randf() * sound.get_length() * 0.9)
