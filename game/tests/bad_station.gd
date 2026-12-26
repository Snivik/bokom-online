class_name BadStation
extends RefCounted
## A radio station for the tests, on this computer and on a thread of its own. What it does depends
## on the path that is asked for: /good is fine, the others do what real ones do on bad days. With a
## key and a certificate it speaks HTTPS.

const EVERY := 4000 # bytes of music between two titles
const SPEED := 16000.0 * 1.0009 # bytes a second, about 128 kbit/s

var port := 0
var asked := {} # path -> how often
var requests := PackedStringArray()

var _music: PackedByteArray
var _server := TCPServer.new()
var _thread := Thread.new()
var _over := false
var _guests: Array[Guest] = []
var _titles := [] # as bytes
var _secret: TLSOptions


class Guest:
	var tcp: StreamPeerTCP
	var line: StreamPeer # the same, or TLS on top of it
	var words := "" # its request
	var path := ""
	var began := 0
	var at := 0 # in the music
	var left := 0.0 # bytes sent
	var until_title := EVERY
	var turn := 0


func _init(music: PackedByteArray, titles: Array, secret: TLSOptions = null) -> void:
	_music = music
	_secret = secret
	_titles = titles
	_server.listen(0, "127.0.0.1")
	port = _server.get_local_port()
	_thread.start(_run)


func at(path: String) -> String:
	return "%s://127.0.0.1:%d%s" % ["https" if _secret else "http", port, path]


func close() -> void:
	_over = true
	_thread.wait_to_finish()
	_server.stop()


func _run() -> void:
	while not _over:
		if _server.is_connection_available():
			var guest := Guest.new()
			guest.tcp = _server.take_connection()
			guest.line = guest.tcp
			if _secret:
				guest.line = StreamPeerTLS.new()
				guest.line.accept_stream(guest.tcp, _secret)
			_guests.append(guest)
		for guest: Guest in _guests.duplicate():
			guest.tcp.poll()
			if guest.line is StreamPeerTLS:
				guest.line.poll()
				if guest.line.get_status() == StreamPeerTLS.STATUS_HANDSHAKING:
					continue
			if guest.tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED or (guest.line is StreamPeerTLS and guest.line.get_status() != StreamPeerTLS.STATUS_CONNECTED):
				_guests.erase(guest)
			elif guest.path.is_empty():
				_hear(guest)
			else:
				_serve(guest)
		OS.delay_msec(3)


func _hear(guest: Guest) -> void:
	var many := guest.line.get_available_bytes()
	if many:
		guest.words += guest.line.get_partial_data(many)[1].get_string_from_ascii()
	if not guest.words.ends_with("\r\n\r\n"):
		return
	guest.path = guest.words.get_slice(" ", 1)
	guest.began = Time.get_ticks_msec()
	requests.append(guest.words)
	asked[guest.path] = asked.get(guest.path, 0) + 1
	match guest.path:
		"/moved":
			_say(guest, "HTTP/1.1 302 Found\r\nLocation: /good\r\n\r\n", true)
		"/circle":
			_say(guest, "HTTP/1.1 302 Found\r\nLocation: circle?again\r\n\r\n", true)
		"/circle?again":
			_say(guest, "HTTP/1.1 301 Moved\r\nLocation: http://127.0.0.1:%d/circle\r\n\r\n" % port, true)
		"/elsewhere":
			_say(guest, "HTTP/1.1 302 Found\r\nLocation: file:///etc/hosts\r\n\r\n", true)
		"/gone":
			_say(guest, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\n\r\n", true)
		"/page":
			_say(guest, "HTTP/1.1 200 OK\r\nContent-Type: text/html\r\n\r\n<h1>Buy now</h1>", true)
		"/nonsense":
			_say(guest, "SSH-2.0-hello\r\n\r\n", true)
		"/list":
			_say(guest, "HTTP/1.1 200 OK\r\nContent-Type: audio/x-mpegurl; charset=utf-8\r\n\r\n#EXTM3U\r\n#EXTINF:-1,Good\r\n%s\r\n" % at("/good"), true)
		"/talks", "/silent":
			pass
		"/old": # as stations answered twenty years ago
			_say(guest, "ICY 200 OK\r\nicy-notice1: <BR>hello\r\nicy-metaint:%d\r\ncontent-type:audio/mpeg\r\n\r\n" % EVERY)
		"/chunks":
			_say(guest, "HTTP/1.1 200 OK\r\nContent-Type: audio/mpeg\r\nTransfer-Encoding: chunked\r\n\r\n")
		_:
			_say(guest, "HTTP/1.1 200 OK\r\nContent-Type: audio/mpeg\r\nicy-metaint: %d\r\n\r\n" % EVERY)


func _say(guest: Guest, words: String, and_leave := false) -> void:
	guest.line.put_data(words.to_ascii_buffer())
	if and_leave:
		guest.tcp.disconnect_from_host()


func _serve(guest: Guest) -> void:
	var seconds := (Time.get_ticks_msec() - guest.began) / 1000.0
	match guest.path:
		"/silent":
			return
		"/talks":
			guest.line.put_partial_data("X-More: and more and more and more\r\n".repeat(20).to_ascii_buffer())
			return
		"/rubbish":
			var lot := PackedByteArray()
			for i in 4000:
				lot.append(randi() & 255)
			guest.line.put_partial_data(lot)
			return
		"/drops": # hangs up after a while, every time
			if seconds > 1.0:
				guest.tcp.disconnect_from_host()
				return
		"/stops": # falls silent for a while, with the line still open, and goes on where it was
			if seconds > 0.5 and seconds < 5.0:
				return
			if seconds >= 5.0:
				seconds -= 4.5
	# Like real ones: a few seconds at once, then as fast as it is played.
	var owed := int(SPEED * (seconds + 3.0) - guest.left)
	if owed < 200:
		return
	var piece := PackedByteArray()
	while owed > 0:
		if guest.path == "/chunks":
			var bit := _next(guest, 700)
			piece.append_array(("%x;note=1\r\n" % bit.size()).to_ascii_buffer() + bit + "\r\n".to_ascii_buffer())
			owed -= 700
			continue
		var some := mini(owed, guest.until_title)
		piece.append_array(_next(guest, some))
		owed -= some
		guest.until_title -= some
		if guest.until_title == 0:
			guest.until_title = EVERY
			piece.append_array(_title(guest))
	guest.line.put_data(piece)


func _next(guest: Guest, many: int) -> PackedByteArray:
	var out := PackedByteArray()
	while many > 0:
		var some := _music.slice(guest.at, guest.at + many)
		guest.at = (guest.at + some.size()) % _music.size()
		out.append_array(some)
		many -= some.size()
		guest.left += some.size()
	return out


## Every title is said twice, with an empty one between, as real stations do.
func _title(guest: Guest) -> PackedByteArray:
	guest.turn += 1
	if guest.turn % 2 == 0:
		return PackedByteArray([0])
	var words := "StreamTitle='".to_ascii_buffer()
	words.append_array(_titles[guest.turn / 8 % _titles.size()])
	words.append_array("';StreamUrl='http://nobody.example';".to_ascii_buffer())
	while words.size() % 16:
		words.append(0)
	return PackedByteArray([words.size() / 16]) + words
