class_name Link
extends RefCounted
## The line between a game and a server. UDP is best for driving, because a lost packet
## holds nothing up. Some providers cut UDP to other countries, so the server also listens
## for web sockets at the same port number, and a game changes to those by itself.

signal opened(who: int) # on the server: a line, not yet a player
signal closed(who: int)
signal message(who: int, packet: PackedByteArray)

const PATIENCE := 4.0 # seconds to try one way before trying the other
const LOOKS_UP := 3.0 # seconds for the number behind a name, if there is a spare one
const FULL := 12000 # bytes waiting for a slow line; positions are skipped then

var way := "" # "UDP" or "web", for a game that is through
var sent := 0 # bytes
var received := 0
var _ways: Array = [] # of [name, peer]
var _lines := {} # who -> [peer, id there]
var _names := {} # [peer, id there] -> who
var _next := 1
var _address := "" # as it was given: a number or a name
var _numbers: Array[String] = [] # behind it, once they are known: where the name leads, and then the spare one
var _question := IP.RESOLVER_INVALID_ID # being looked up
var _port := 0
var _tries := 0
var _dials := 0 # both ways to one number, then to the next
var _waited := 0.0
var _is_server := false
var _other: Link # the other end, if that is in this very game
var _as := 0 # who I am there
var _post: Array[PackedByteArray] = [] # from there, not read yet
var _said: Array[PackedByteArray] = [] # and what I said, that they have not read


## A line to a server in this very game: nothing in between, so nothing gets lost or late.
func call_here(server: Link) -> void:
	hang_up()
	_other = server
	server._is_server = true
	_as = server._next
	server._next += 1
	server._lines[_as] = [self, 0, "here"]
	server.opened.emit(_as)


## Listen on both. Returns OK if at least UDP works.
func serve(port: int, most: int) -> Error:
	_is_server = true
	var udp := ENetMultiplayerPeer.new()
	var failed := udp.create_server(port, most, 2)
	if failed:
		return failed
	_add("UDP", udp)
	var web := WebSocketMultiplayerPeer.new()
	web.handshake_timeout = 5.0
	web.inbound_buffer_size = 32768
	web.outbound_buffer_size = 131072
	if web.create_server(port) == OK:
		_add("web", web)
	else:
		push_warning("No web sockets: TCP port %d is taken" % port)
	return OK


## Call a server. `prefer` is the way to try first.
func call_up(address: String, port: int, prefer := "UDP") -> void:
	hang_up()
	_address = address
	_numbers.assign([address] if address.is_valid_ip_address() else [])
	_dials = 0
	_port = port
	_tries = 0 if prefer == "UDP" else 1
	_dial()


func _dial() -> void:
	_waited = 0.0
	if _numbers.is_empty(): # first of all. The peers would look it up too, but everything would stand still meanwhile
		IP.clear_cache(_address) # the computer may have moved since the last call
		_question = IP.resolve_hostname_queue_item(_address, IP.TYPE_IPV4)
		return
	var name := "UDP" if _tries % 2 == 0 else "web"
	_tries += 1
	var number := _numbers[_dials / 2 % _numbers.size()]
	_dials += 1
	var failed := OK
	if name == "UDP":
		var udp := ENetMultiplayerPeer.new()
		failed = udp.create_client(number, _port, 2)
		_ways = [[name, udp]]
	else:
		var web := WebSocketMultiplayerPeer.new()
		web.handshake_timeout = PATIENCE
		web.inbound_buffer_size = 131072
		failed = web.create_client("ws://%s:%d" % ["[%s]" % number if ":" in number else number, _port])
		_ways = [[name, web]]
	if failed:
		_ways = []


## The name is being looked up. Dials as soon as the number is there.
func _look_up() -> void:
	var state := IP.get_resolve_item_status(_question) if _question != IP.RESOLVER_INVALID_ID else IP.RESOLVER_STATUS_ERROR
	if state == IP.RESOLVER_STATUS_DONE and IP.get_resolve_item_address(_question):
		_numbers.append(IP.get_resolve_item_address(_question))
	var spare: String = Lobby.spares.get(_address.to_lower(), "")
	if spare and not spare in _numbers and (state != IP.RESOLVER_STATUS_WAITING or _waited > LOOKS_UP):
		_numbers.append(spare)
	if _numbers:
		_forget_question()
		_dial()
	elif state != IP.RESOLVER_STATUS_WAITING:
		_forget_question()
		if _waited > PATIENCE: # again
			_dial()


func _forget_question() -> void:
	if _question != IP.RESOLVER_INVALID_ID:
		IP.erase_resolve_item(_question)
	_question = IP.RESOLVER_INVALID_ID


func _add(name: String, peer: MultiplayerPeer) -> void:
	_ways.append([name, peer])
	peer.peer_connected.connect(func(id: int) -> void:
		var who := _next
		_next += 1
		_lines[who] = [peer, id, name]
		_names[[peer, id]] = who
		if peer is ENetMultiplayerPeer: # or after one slow moment it would leave out most positions for seconds
			(peer as ENetMultiplayerPeer).get_peer(id).throttle_configure(5000, 32, 0)
		opened.emit(who))
	peer.peer_disconnected.connect(func(id: int) -> void:
		var who: int = _names.get([peer, id], 0)
		_names.erase([peer, id])
		if _lines.erase(who):
			closed.emit(who))


## Which way somebody came in.
func way_of(who: int) -> String:
	return _lines[who][2] if _lines.has(who) else ""


## Read everything that has arrived.
func poll(delta: float) -> void:
	if _other:
		if way.is_empty():
			way = "here"
			opened.emit(1)
		var news := _post
		_post = []
		for packet in news:
			received += packet.size()
			message.emit(1, packet)
		return
	for who: int in _lines.keys():
		if _lines.has(who) and _lines[who][0] is Link:
			_read_here(who, _lines[who][0])
	if not _is_server and way.is_empty() and _address:
		_waited += delta
		if _numbers.is_empty():
			_look_up()
		elif _waited > PATIENCE:
			_dial()
	for one: Array in _ways.duplicate():
		var peer: MultiplayerPeer = one[1]
		peer.poll()
		var state := peer.get_connection_status()
		if not _is_server:
			if way.is_empty() and state == MultiplayerPeer.CONNECTION_CONNECTED:
				way = one[0]
				opened.emit(1)
			elif state == MultiplayerPeer.CONNECTION_DISCONNECTED:
				if way:
					hang_up()
					closed.emit(1)
				else:
					_waited = maxf(_waited, PATIENCE - 0.5) # refused at once: soon try the other way
				return
		if state != MultiplayerPeer.CONNECTION_CONNECTED:
			continue
		while peer.get_available_packet_count() > 0:
			var id := peer.get_packet_peer()
			var packet := peer.get_packet()
			received += packet.size()
			var who: int = _names.get([peer, id], 0) if _is_server else 1
			if who and packet.size() > 0 and packet.size() <= Wire.LONGEST:
				message.emit(who, packet)
			if not _ways.has(one): # hung up while reading
				return


func _read_here(who: int, from: Link) -> void:
	var news := from._said
	from._said = []
	for packet: PackedByteArray in news:
		received += packet.size()
		message.emit(who, packet)


## `sure`: it must arrive, and in order. Positions need not: the next one is better anyway.
func tell(who: int, packet: PackedByteArray, sure := false) -> void:
	var peer: MultiplayerPeer
	var id := MultiplayerPeer.TARGET_PEER_SERVER
	if _other:
		_said.append(packet)
		sent += packet.size()
		return
	if _is_server:
		if not _lines.has(who):
			return
		if _lines[who][0] is Link:
			_lines[who][0]._post.append(packet)
			sent += packet.size()
			return
		peer = _lines[who][0]
		id = _lines[who][1]
	elif way:
		peer = _ways[0][1]
	else:
		return
	if peer is WebSocketMultiplayerPeer:
		var socket := (peer as WebSocketMultiplayerPeer).get_peer(id)
		if not socket or socket.get_ready_state() != WebSocketPeer.STATE_OPEN or (not sure and socket.get_current_outbound_buffered_amount() > FULL):
			return
	else:
		var there := (peer as ENetMultiplayerPeer).get_peer(id)
		if not there or there.get_state() != ENetPacketPeer.STATE_CONNECTED:
			return
	peer.set_target_peer(id)
	peer.transfer_channel = 0
	peer.transfer_mode = MultiplayerPeer.TRANSFER_MODE_RELIABLE if sure else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE_ORDERED
	if peer.put_packet(packet) == OK:
		sent += packet.size()


func show_out(who: int) -> void:
	if not _lines.has(who):
		return
	var line: Array = _lines[who]
	_lines.erase(who)
	if line[0] is Link:
		line[0]._cut()
	else:
		_names.erase([line[0], line[1]])
		(line[0] as MultiplayerPeer).disconnect_peer(line[1])
	closed.emit(who)


## The server in this game has shown me out.
func _cut() -> void:
	_other = null
	_post = []
	_said = []
	way = ""
	closed.emit(1)


func hang_up() -> void:
	if _other:
		var there := _other
		_other = null
		_post = []
		_said = []
		if there._lines.erase(_as):
			there.closed.emit(_as)
	for one: Array in _ways:
		(one[1] as MultiplayerPeer).close()
	_ways = []
	_forget_question()
	_address = ""
	way = ""
