class_name Lobby
extends Node
## Asks the lobby which servers are open. Runs only while the menu shows them.

## Where the lobby is, unless --lobby= says otherwise.
const HOME := "http://45.151.74.128:24650"
const EVERY := 4.0

signal changed

var servers: Array[Dictionary] = []
var said := "Looking for servers" # empty when there are some
var asking := false:
	set(on):
		asking = on
		_due = 0.0
var _due := 0.0
var _call := HTTPRequest.new()


static func address() -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--lobby="):
			return arg.trim_prefix("--lobby=").trim_suffix("/")
	return HOME


func _ready() -> void:
	_call.timeout = 6.0
	_call.body_size_limit = 262144
	_call.request_completed.connect(_answered)
	add_child(_call)


func _process(delta: float) -> void:
	if not asking:
		return
	_due -= delta
	if _due <= 0.0 and _call.get_http_client_status() == HTTPClient.STATUS_DISCONNECTED:
		_due = EVERY
		_call.request(address() + "/servers")


func _answered(_result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var before := [servers.duplicate(), said]
	var reader := JSON.new()
	if code != 200 or reader.parse(body.get_string_from_utf8()) != OK or not reader.data is Dictionary or not reader.data.get("servers") is Array:
		servers.clear()
		said = "The lobby does not answer"
	else:
		servers = read(reader.data.servers)
		said = "" if servers else "Nobody has a server open"
	if before != [servers, said]:
		changed.emit()


## What the lobby lists, checked again: it is a stranger too.
static func read(rows: Array) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for row: Variant in rows.slice(0, 50):
		if not row is Dictionary:
			continue
		var one := {"name": Wire.line(row.get("name"), 40), "map": Wire.line(row.get("map"), 40), "map_name": Wire.line(row.get("map_name"), 60), "address": Wire.line(row.get("address"), 80),
			"port": Wire.whole(row, "port"), "players": Wire.whole(row, "players"), "max": Wire.whole(row, "max"), "protocol": Wire.whole(row, "protocol")}
		if one.name and is_address(one.address) and one.port > 0 and one.port < 65536:
			found.append(one)
	return found


static func is_address(text: String) -> bool:
	return text.is_valid_ip_address() or RegEx.create_from_string("^[A-Za-z0-9]([A-Za-z0-9.-]{0,250}[A-Za-z0-9])?$").search(text) != null


## "address" or "address:port" as a player types it. Empty if it is neither.
static func typed(text: String) -> Array:
	var to := text.strip_edges()
	var port := Wire.PORT
	if to.begins_with("[") and "]" in to:
		var end := to.find("]")
		if to.substr(end + 1).begins_with(":"):
			port = int(to.substr(end + 2))
		to = to.substr(1, end - 1)
	elif to.count(":") == 1:
		port = int(to.get_slice(":", 1))
		to = to.get_slice(":", 0)
	return [to, port] if is_address(to) and port > 0 and port < 65536 else []
