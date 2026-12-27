class_name HttpStream
extends RefCounted
## One answer from a web server that may go on for ever, such as an internet radio station.
## Nothing in here waits: call `poll()` again and again, always from the same thread, and take the
## bytes it returns. The server is not trusted: headers, redirects, chunks and silences have limits.
## (Godot's own HTTPClient reads headers of any length, and leaves redirects to others.)
##
## Nothing in this folder knows the game, so any other project could use it.

enum { IDLE, LOOKING_UP, CONNECTING, SECURING, WAITING, READING, ENDED, FAILED }

const HEADERS_MOST := 16384 # bytes
const ADDRESS_MOST := 2000 # letters
const REDIRECTS_MOST := 5
const PATIENCE := 7.0 # seconds for each step on the way to the first byte
const SILENCE := 12.0 # seconds without a byte after that
const AT_ONCE := 65536 # bytes from one poll

var state := IDLE
var problem := "" # why it failed, in plain words
var code := 0 # 200 is fine
var headers := {} # by name in small letters
var ask := {"User-Agent": "Godot", "Accept": "*/*"} # sent with the request
var security: TLSOptions # how to check a server's certificate; null for the usual way

var _secure := false
var _host := ""
var _port := 80
var _path := "/"
var _ways: Array = [] # IP addresses not tried yet
var _question := -1 # to the name server
var _tcp: StreamPeerTCP
var _tls: StreamPeerTLS
var _since := 0 # when this step began, or the last byte came
var _hops := 0
var _abroad := false # it has been outside the home network
var _raw := PackedByteArray() # received, not looked at yet
var _chunked := false
var _left := -1 # bytes of the body, or of this chunk, still to come; -1 if nobody knows
var _seam := false # the line break after a chunk is still to come


func open(address: String) -> void:
	close()
	problem = ""
	_hops = 0
	_abroad = false
	_go(address)


func close() -> void:
	if _question >= 0:
		IP.erase_resolve_item(_question)
		_question = -1
	if _tls:
		_tls.disconnect_from_stream()
	if _tcp:
		_tcp.disconnect_from_host()
	_tls = null
	_tcp = null
	_raw.clear()
	state = IDLE


## Do the next small step. Returns bytes of the body, if there are any.
func poll() -> PackedByteArray:
	var body := PackedByteArray()
	match state:
		LOOKING_UP:
			_look_up()
		CONNECTING:
			_connect()
		SECURING:
			_shake_hands()
		WAITING:
			_read_headers()
		READING:
			body = _read_body()
	if state > IDLE and state < READING and _waited() > PATIENCE:
		_next_way("no answer from %s" % _host)
	elif state == READING and _waited() > SILENCE:
		_fail("%s went silent" % _host)
	return body


## Scheme, host, port and path. Empty if it is not an address on the web.
static func parts(address: String) -> Array:
	if address.length() > ADDRESS_MOST:
		return []
	var form := RegEx.create_from_string("^(?i)(https?)://([a-z0-9._-]+|\\[[0-9a-f:.]+\\])(?::([0-9]{1,5}))?([/?][^\\s#\\x00-\\x1f]*)?(?:#.*)?$")
	var found := form.search(address)
	if not is_instance_valid(found):
		return []
	var secure := found.get_string(1).to_lower() == "https"
	var port := found.get_string(3).to_int() if found.get_string(3) else 443 if secure else 80
	if port < 1 or port > 65535:
		return []
	var path := ""
	for letter in found.get_string(4): # other alphabets travel in code
		path += letter if letter.unicode_at(0) < 128 else letter.uri_encode()
	return ["https" if secure else "http", found.get_string(2).trim_prefix("[").trim_suffix("]"), port, path if path.begins_with("/") else "/" + path]


## Whether an IP address belongs to this computer or the network at home.
static func at_home(ip: String) -> bool:
	var low := ip.to_lower().trim_prefix("::ffff:").trim_prefix("0:0:0:0:0:ffff:")
	if ":" in low:
		return low in ["::", "::1", "0:0:0:0:0:0:0:0", "0:0:0:0:0:0:0:1"] or low.begins_with("fc") or low.begins_with("fd") or low.begins_with("fe8")
	var numbers := low.split(".")
	var first := numbers[0].to_int()
	var second := numbers[1].to_int() if numbers.size() > 1 else 0
	return first in [0, 10, 127] or (first == 192 and second == 168) or (first == 172 and second in range(16, 32)) or (first == 169 and second == 254)


# --- On the way there ---------------------------------------------------------------

func _go(address: String) -> void:
	var to := parts(address)
	if to.is_empty():
		_fail("that is not an address")
		return
	_secure = str(to[0]) == "https"
	_host = to[1]
	_port = to[2]
	_path = to[3]
	_since = Time.get_ticks_msec()
	if _host.is_valid_ip_address():
		_ways = [_host]
		_next_way("")
		return
	IP.clear_cache(_host) # the network may have come back since
	_question = IP.resolve_hostname_queue_item(_host)
	state = LOOKING_UP
	if _question < 0:
		_fail("too many names to look up")


func _look_up() -> void:
	var status := IP.get_resolve_item_status(_question)
	if status == IP.RESOLVER_STATUS_WAITING:
		return
	_ways = Array(IP.get_resolve_item_addresses(_question)) if status == IP.RESOLVER_STATUS_DONE else []
	IP.erase_resolve_item(_question)
	_question = -1
	_ways.sort_custom(func(a: String, b: String) -> bool: return not ":" in a and ":" in b) # the old kind works in more places
	_next_way("%s cannot be found" % _host)


## Try the next IP address of this host; if there is none, that was it.
func _next_way(why: String) -> void:
	if _ways.is_empty():
		_fail(why)
		return
	var ip: String = _ways.pop_front()
	if not at_home(ip):
		_abroad = true
	elif _abroad: # nobody outside may send us to a router or printer at home
		_fail("%s points into the home network" % _host)
		return
	_tls = null
	_tcp = StreamPeerTCP.new()
	_since = Time.get_ticks_msec()
	state = CONNECTING
	if _tcp.connect_to_host(ip, _port) != OK:
		_next_way("no way to %s" % _host)


func _connect() -> void:
	_tcp.poll()
	match _tcp.get_status():
		StreamPeerTCP.STATUS_CONNECTED:
			_since = Time.get_ticks_msec()
			if not _secure:
				_send()
				return
			_tls = StreamPeerTLS.new()
			state = SECURING
			if _tls.connect_to_stream(_tcp, _host, security if security else TLSOptions.client()) != OK:
				_next_way("no secure line to %s" % _host)
		StreamPeerTCP.STATUS_ERROR, StreamPeerTCP.STATUS_NONE:
			_next_way("%s does not answer" % _host)


func _shake_hands() -> void:
	_tls.poll()
	match _tls.get_status():
		StreamPeerTLS.STATUS_CONNECTED:
			_since = Time.get_ticks_msec()
			_send()
		StreamPeerTLS.STATUS_HANDSHAKING:
			pass
		_:
			_next_way("no secure line to %s" % _host)


func _send() -> void:
	var name := "[%s]" % _host if ":" in _host else _host
	var lines := ["GET %s HTTP/1.1" % _path, "Host: " + (name if _port == (443 if _secure else 80) else "%s:%d" % [name, _port]), "Connection: close"]
	for what: String in ask:
		lines.append("%s: %s" % [what, ask[what]])
	_line().put_data(("\r\n".join(lines) + "\r\n\r\n").to_utf8_buffer())
	_raw.clear()
	headers = {}
	code = 0
	state = WAITING


func _line() -> StreamPeer:
	return _tls if _tls else _tcp


func _is_there() -> bool:
	return _tls.get_status() == StreamPeerTLS.STATUS_CONNECTED if _tls else _tcp.get_status() == StreamPeerTCP.STATUS_CONNECTED


# --- The answer -----------------------------------------------------------------------

## Everything that has arrived, up to a limit. Ends the state if the other side has gone.
func _receive() -> PackedByteArray:
	var got := PackedByteArray()
	while got.size() < AT_ONCE:
		_line().poll()
		if not _is_there():
			break
		var many := mini(_line().get_available_bytes(), AT_ONCE - got.size())
		if many <= 0:
			break
		var part := _line().get_partial_data(many)
		if int(part[0]) != OK or part[1].is_empty():
			break
		got.append_array(part[1])
	if got:
		_since = Time.get_ticks_msec()
	elif not _is_there():
		if state == READING and _left <= 0 and not _chunked:
			state = ENDED
		else:
			_fail("%s hung up" % _host)
	return got


func _read_headers() -> void:
	var waited := _since
	_raw.append_array(_receive())
	_since = waited # a server that sends a letter now and then does not get more time
	if state != WAITING:
		return
	var end := _end_of_headers()
	if end < 0:
		if _raw.size() > HEADERS_MOST:
			_fail("%s talks too much" % _host)
		return
	var lines := _raw.slice(0, end).get_string_from_ascii().split("\n")
	_raw = _raw.slice(end)
	code = lines[0].get_slice(" ", 1).to_int() # "HTTP/1.1 200 OK", and "ICY 200 OK" from old stations
	if not (lines[0].begins_with("HTTP/") or lines[0].begins_with("ICY ")):
		_fail("%s does not speak HTTP" % _host)
		return
	for line in lines.slice(1):
		var cut := line.find(":")
		if cut > 0:
			headers[line.left(cut).strip_edges().to_lower()] = line.substr(cut + 1).strip_edges()
	if code in [301, 302, 303, 307, 308]:
		_follow(headers.get("location", ""))
		return
	_chunked = "chunked" in str(headers.get("transfer-encoding", "")).to_lower()
	_seam = false
	_left = 0 if _chunked else str(headers["content-length"]).to_int() if headers.has("content-length") else -1
	_since = Time.get_ticks_msec()
	state = READING


## Where the body starts: after the first empty line. -1 if it has not come yet.
func _end_of_headers() -> int:
	var at := _raw.find(10)
	while at >= 0 and at < HEADERS_MOST:
		if at + 1 < _raw.size() and _raw[at + 1] == 10:
			return at + 2
		if at + 2 < _raw.size() and _raw[at + 1] == 13 and _raw[at + 2] == 10:
			return at + 3
		at = _raw.find(10, at + 1)
	return -1


func _follow(to: String) -> void:
	_hops += 1
	if _hops > REDIRECTS_MOST:
		_fail("%s sends us round in circles" % _host)
		return
	var here := "%s://%s:%d" % ["https" if _secure else "http", "[%s]" % _host if ":" in _host else _host, _port]
	if to.begins_with("//"):
		to = ("https:" if _secure else "http:") + to
	elif to.begins_with("/"):
		to = here + to
	elif not "://" in to:
		to = here + _path.get_slice("?", 0).get_base_dir().path_join(to)
	var hops := _hops
	close()
	_hops = hops
	_go(to)


func _read_body() -> PackedByteArray:
	_raw.append_array(_receive())
	if state != READING and _raw.is_empty():
		return PackedByteArray()
	if _chunked:
		return _join_chunks()
	var body := _raw
	_raw = PackedByteArray()
	if _left >= 0:
		body = body.slice(0, _left)
		_left -= body.size()
		if _left == 0:
			state = ENDED
	return body


func _join_chunks() -> PackedByteArray:
	var body := PackedByteArray()
	var at := 0
	while at < _raw.size():
		if _left > 0:
			var many := mini(_left, _raw.size() - at)
			body.append_array(_raw.slice(at, at + many))
			at += many
			_left -= many
			_seam = _left == 0
			continue
		var end := _raw.find(10, at)
		if end < 0:
			if _raw.size() - at > 1024:
				_fail("%s cuts its chunks wrongly" % _host)
			break
		var line := _raw.slice(at, end).get_string_from_ascii().strip_edges()
		at = end + 1
		if _seam and line.is_empty():
			_seam = false
			continue
		var size := line.get_slice(";", 0).strip_edges()
		if _seam or size.length() > 7 or not size.is_valid_hex_number():
			_fail("%s cuts its chunks wrongly" % _host)
			break
		_left = size.hex_to_int()
		if _left == 0:
			state = ENDED
			break
	_raw = _raw.slice(at)
	return body


func _waited() -> float:
	return (Time.get_ticks_msec() - _since) / 1000.0


func _fail(why: String) -> void:
	close()
	problem = why
	state = FAILED
