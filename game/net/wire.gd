class_name Wire
## What game and server say to each other, as bytes. The first byte tells the kind.
## Rare messages are a line of JSON after it; positions, which are sent many times
## a second, are packed tightly. Whatever arrives may be broken or made up, so
## everything read here is checked, and nothing read can carry code.

const PROTOCOL := 4 # raise it whenever old and new games would misunderstand each other
const PORT := 24640 # UDP, and TCP for those whose provider cuts UDP
const LOBBY_PORT := 24650

enum {HELLO = 1, STATE, PING, ASK_ROOMS, HIT, TOY, WISH, # from a game; HIT and TOY also from a server. Games that do not know a number pass over it
	WELCOME = 10, REFUSED, JOINED, LEFT, WORLD, PONG, ROOMS, SNOW, CHASE, MEET, START, PLACES, RESULTS} # from a server

const CAR := 24 # bytes of a player's car, or a street racer's
const TRAFFIC := 20
const LONGEST := 4096 # no message is longer
const REACH := 60000.0 # metres from the middle of a map: further away is nonsense
const FASTEST := 95.0 # metres per second


## A car as others need to know it. No windscreens, heaters or wipers here.
class State:
	var id := 0
	var time := 0.0 # seconds on the server's clock at which it was like this
	var at := Vector2.ZERO
	var velocity := Vector2.ZERO
	var yaw := 0.0
	var turning := 0.0 # radians per second
	var steer := 0.0
	var wheels := 0.0 # speed of the driven wheels: spinning ones throw snow
	var revs := 0.0 # of the engine, for the ear
	var pulls := false # with the gas down
	var level := 0
	var braking := false
	var handbrake := false
	var signals := 0 # of FreeCar: horn, lamps and indicators
	var loose := false # a car of the traffic that was knocked out of its lane
	var life := 0 # traffic: changes when the car starts again somewhere else, so that nobody sees it fly there


static func talk(kind: int, what: Dictionary) -> PackedByteArray:
	var out := PackedByteArray([kind])
	out.append_array(JSON.stringify(what).to_utf8_buffer())
	return out


static func heard(packet: PackedByteArray) -> Dictionary:
	if packet.size() < 3 or packet.size() > LONGEST:
		return {}
	if not _is_text(packet): # get_string_from_utf8 would complain in the log, and strangers could fill it
		return {}
	var reader := JSON.new() # its parse() stays quiet about nonsense
	if reader.parse(packet.slice(1).get_string_from_utf8()) != OK:
		return {}
	return reader.data if reader.data is Dictionary else {}


## Is it {...} in proper UTF-8, after the first byte?
static func _is_text(packet: PackedByteArray) -> bool:
	if packet[1] != 123 or packet[-1] != 125:
		return false
	var more := 0
	var letter := 0
	var least := 0
	for i in range(1, packet.size()):
		var b := packet[i]
		if more:
			if b & 0xc0 != 0x80:
				return false
			letter = letter << 6 | (b & 0x3f)
			more -= 1
			if more == 0 and (letter < least or letter > 0x10ffff or (letter >= 0xd800 and letter < 0xe000)):
				return false
		elif b == 0:
			return false
		elif b >= 0x80:
			more = 1 if b & 0xe0 == 0xc0 else 2 if b & 0xf0 == 0xe0 else 3 if b & 0xf8 == 0xf0 else 0
			if more == 0:
				return false
			least = [0, 0x80, 0x800, 0x10000][more]
			letter = b & (0x3f >> more)
	return more == 0


## A whole number from a message, or `otherwise` if there is none.
static func whole(from: Dictionary, key: String, otherwise := 0) -> int:
	var found: Variant = from.get(key)
	return int(found) if (found is float or found is int) and is_finite(found) and absf(found) < 2e9 else otherwise


## A line somebody else wrote, fit to be shown.
static func line(text: Variant, most := 20) -> String:
	if not text is String:
		return ""
	var out := ""
	for letter: String in (text as String).left(most * 4):
		var code := letter.unicode_at(0)
		# Control characters, and marks that turn the direction of writing or hide.
		if code < 32 or (code >= 127 and code < 160) or (code >= 0x200b and code <= 0x200f) or (code >= 0x2028 and code <= 0x202e) or (code >= 0x2060 and code <= 0x206f) or code == 0xfeff:
			continue
		out += letter
	return out.strip_edges().left(most)


static func _clock(time: float) -> int:
	return int(time * 1000.0) & 0xffff


## The full time from its last 16 bits, given that it is near `about`.
static func _full(short: int, about: float) -> float:
	var whole_now := int(about * 1000.0)
	var apart := (short - (whole_now & 0xffff) + 0x8000 & 0xffff) - 0x8000
	return (whole_now + apart) / 1000.0


static func _pack(out: PackedByteArray, from: int, s: State) -> void:
	out.encode_s32(from, int(roundf(s.at.x * 1000.0)))
	out.encode_s32(from + 4, int(roundf(s.at.y * 1000.0)))
	out.encode_u16(from + 8, int(roundf(fposmod(s.yaw, TAU) / TAU * 65536.0)) & 0xffff)
	out.encode_s16(from + 10, clampi(int(roundf(s.velocity.x * 300.0)), -32767, 32767))
	out.encode_s16(from + 12, clampi(int(roundf(s.velocity.y * 300.0)), -32767, 32767))
	out.encode_s16(from + 14, clampi(int(roundf(s.turning * 1000.0)), -32767, 32767))
	out[from + 16] = (s.level & 7) | int(s.braking) << 3 | int(s.handbrake) << 4 | int(s.loose) << 5 | (s.life & 3) << 6


static func _unpack(from: PackedByteArray, i: int, s: State) -> void:
	s.at = Vector2(from.decode_s32(i), from.decode_s32(i + 4)) / 1000.0
	s.yaw = from.decode_u16(i + 8) / 65536.0 * TAU
	s.velocity = Vector2(from.decode_s16(i + 10), from.decode_s16(i + 12)) / 300.0
	s.turning = from.decode_s16(i + 14) / 1000.0
	var flags := from[i + 16]
	s.level = flags & 7
	s.braking = flags & 8 != 0
	s.handbrake = flags & 16 != 0
	s.loose = flags & 32 != 0
	s.life = flags >> 6


static func _car(out: PackedByteArray, from: int, s: State) -> void:
	_pack(out, from, s)
	out.encode_s8(from + 17, clampi(int(roundf(s.steer * 127.0)), -127, 127))
	out.encode_s8(from + 18, clampi(int(roundf(s.wheels * 1.3)), -127, 127))
	out.encode_u16(from + 19, _clock(s.time))
	out[from + 21] = s.id
	out[from + 22] = clampi(roundi(s.revs / 56.0), 0, 127) | int(s.pulls) << 7
	out[from + 23] = s.signals & 15


static func _read_car(from: PackedByteArray, i: int, about: float) -> State:
	var s := State.new()
	_unpack(from, i, s)
	s.steer = from.decode_s8(i + 17) / 127.0
	s.wheels = from.decode_s8(i + 18) / 1.3
	s.time = _full(from.decode_u16(i + 19), about)
	s.id = from[i + 21]
	s.revs = (from[i + 22] & 127) * 56.0
	s.pulls = from[i + 22] & 128 != 0
	s.signals = from[i + 23] & 15
	return s


## My own car, for the server.
static func state(s: State) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(1 + CAR)
	out[0] = STATE
	_car(out, 1, s)
	return out


## Null if it is not a car that could be where it says.
static func read_state(packet: PackedByteArray, about: float) -> State:
	if packet.size() != 1 + CAR:
		return null
	var s := _read_car(packet, 1, about)
	return s if absf(s.at.x) < REACH and absf(s.at.y) < REACH and s.velocity.length() < FASTEST else null


## What is around one player: the other players, and some cars of the traffic.
static func world(time: float, players: Array[State], traffic: Array[State], with_traffic: bool) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(7 + players.size() * CAR + traffic.size() * TRAFFIC)
	out[0] = WORLD
	out.encode_u32(1, int(time * 1000.0))
	out[5] = players.size()
	out[6] = traffic.size() if with_traffic else 255
	var i := 7
	for s in players:
		_car(out, i, s)
		i += CAR
	for s in traffic:
		_pack(out, i, s)
		out.encode_u16(i + 17, s.id)
		out[i + 19] = s.signals
		i += TRAFFIC
	return out


## [time, players, traffic or null]. Empty if it is broken.
static func read_world(packet: PackedByteArray) -> Array:
	if packet.size() < 7:
		return []
	var time := packet.decode_u32(1) / 1000.0
	var many := packet[5]
	var cars := 0 if packet[6] == 255 else packet[6]
	if packet.size() != 7 + many * CAR + cars * TRAFFIC:
		return []
	var players: Array[State] = []
	var i := 7
	for k in many:
		players.append(_read_car(packet, i, time))
		i += CAR
	if packet[6] == 255:
		return [time, players, null]
	var traffic: Array[State] = []
	for k in cars:
		var s := State.new()
		_unpack(packet, i, s)
		s.id = packet.decode_u16(i + 17)
		s.signals = packet[i + 19] & 15
		s.time = time
		traffic.append(s)
		i += TRAFFIC
	return [time, players, traffic]


## Adds a row of the snow to a message: its number, and its cells one after the other, or how many
## alike there are of each if that is shorter.
static func add_snow(out: PackedByteArray, row: int, cells: PackedByteArray) -> void:
	var runs := PackedByteArray()
	var from := 0
	for i in range(1, cells.size() + 1):
		if i == cells.size() or cells[i] != cells[from]:
			runs.append(i - from)
			runs.append(cells[from])
			from = i
	out.append_array([row & 255, (row >> 8) & 255, row >> 16])
	if runs.size() < cells.size():
		out.append(runs.size() / 2)
		out.append_array(runs)
	else:
		out.append(0)
		out.append_array(cells)


## Row -> its cells. Empty if any of it is broken.
static func read_snow(packet: PackedByteArray) -> Dictionary:
	var found := {}
	var i := 1
	while i < packet.size():
		if i + 4 > packet.size():
			return {}
		var row := packet[i] | packet[i + 1] << 8 | packet[i + 2] << 16
		var runs := packet[i + 3]
		i += 4
		var long := runs * 2 if runs else Snow.ACROSS
		if i + long > packet.size() or long > Snow.ACROSS:
			return {}
		var cells := packet.slice(i, i + long)
		if runs:
			cells = PackedByteArray()
			for k in runs:
				var many := packet[i + k * 2]
				if many == 0 or cells.size() + many > Snow.ACROSS:
					return {}
				for n in many:
					cells.append(packet[i + k * 2 + 1])
			if cells.size() != Snow.ACROSS:
				return {}
		found[row] = cells
		i += long
	return found


static func ping(mine: int) -> PackedByteArray:
	var out := PackedByteArray([PING, 0, 0, 0, 0])
	out.encode_u32(1, mine)
	return out


## A hit: to the server with the id of who was hit, from the server with the id of who did it.
static func hit(id: int, impulse: Vector2, spin: float) -> PackedByteArray:
	var out := PackedByteArray([HIT, id])
	out.resize(14)
	out.encode_float(2, impulse.x)
	out.encode_float(6, impulse.y)
	out.encode_float(10, spin)
	return out


## [id, impulse, spin], or nothing if it makes no sense.
static func read_hit(packet: PackedByteArray) -> Array:
	if packet.size() != 14:
		return []
	var impulse := Vector2(packet.decode_float(2), packet.decode_float(6))
	var spin := packet.decode_float(10)
	if not impulse.is_finite() or not is_finite(spin) or impulse.length() > 1e6 or absf(spin) > 1e7:
		return []
	return [packet[1], impulse, spin]


## How the chase after a street racer goes: who, a state of Pursuit, metres that they are ahead, and how far it
## is settled, from 0 to 1.
static func chase(who: int, state_now: int, gap: float, progress: float) -> PackedByteArray:
	var out := PackedByteArray([CHASE, who, state_now, 0, 0, roundi(clampf(progress, 0.0, 1.0) * 255.0)])
	out.encode_s16(3, clampi(roundi(gap * 10.0), -32767, 32767))
	return out


## The same as a list, or nothing if it makes no sense.
static func read_chase(packet: PackedByteArray) -> Array:
	if packet.size() != 6 or packet[1] >= Racer.CAST.size() or packet[2] > Pursuit.OFF:
		return []
	return [packet[1], packet[2], packet.decode_s16(3) / 10.0, packet[5] / 255.0]


## How somebody is doing in a race: their place, of how many, whether they are off the way, and which gathering it came from.
static func places(place: int, of: int, off: bool, meet: int) -> PackedByteArray:
	return PackedByteArray([PLACES, clampi(place, 1, 255), clampi(of, 1, 255), int(off), clampi(meet, 0, 255)])


## The same as [place, of, off, meet], or nothing if it makes no sense.
static func read_places(packet: PackedByteArray) -> Array:
	return [packet[1], packet[2], packet[3] == 1, packet[4]] if packet.size() == 5 and packet[1] > 0 and packet[1] <= packet[2] and packet[3] < 2 else []


static func pong(theirs: int, time: float) -> PackedByteArray:
	var out := PackedByteArray([PONG, 0, 0, 0, 0, 0, 0, 0, 0])
	out.encode_u32(1, theirs)
	out.encode_u32(5, int(time * 1000.0))
	return out


## Tells whether two computers have the same map: a word made from its files. Events are left
## out, because they do not matter for driving around together.
static func chart_of(map: GameMap) -> String:
	var all := HashingContext.new()
	all.start(HashingContext.HASH_SHA256)
	var files := Array(DirAccess.get_files_at(map.folder)).filter(func(file: String) -> bool: return file.get_extension() == "json")
	files.sort()
	for file: String in files:
		# Line ends differ between systems.
		all.update((file + "\n" + FileAccess.get_file_as_string(map.folder.path_join(file)).replace("\r", "")).to_utf8_buffer())
	return all.finish().hex_encode().left(16)
