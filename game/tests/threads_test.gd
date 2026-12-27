extends Check
## Could a line crash the game when several threads are the first to run it? Read from the code itself, so
## it takes no luck to find one: see thread_code.gd, and memory/godot-threads.md for what goes wrong.
##   godot --headless --path game -s res://tests/threads_test.gd

## What the reader has to find in a script, and what it must leave alone.
const SAMPLE := """
const SIZES := [1.0, 2.0]
const REACH: Array[float] = [1.0, 2.0]
const STEP := 8
var things := []
var thing: RefCounted
class Heap:
	var high := 0.0
	func add(some: Array) -> void:
		high += some[0] # bad
func begin() -> void:
	WorkerThreadPool.add_group_task(func(i: int) -> void:
		var one: float = things[i]
		things[i] = one * 2.0
		things[i] = things[i] * 2.0 # bad
		_far(i, one), 4)
	WorkerThreadPool.add_task(_near)
	_each([1, 2], func(some: Variant) -> bool: return some > 1) # bad
	var later := func(i: int) -> int: return i % 3 # bad
	WorkerThreadPool.add_task(later.bind(5))
	things[0] = things[1] * 2
func _each(jobs: Array, how: Callable) -> void:
	WorkerThreadPool.add_group_task(func(i: int) -> void: how.call(jobs[i]), jobs.size())
func _far(i: int, one: float) -> float:
	var weak = 5
	if i > 3 and one < 2.0 or not things:
		return -one
	elif weak > i: # bad
		return REACH[i] * STEP + float(SIZES[i]) * (STEP / 2)
	for k in range(i) if one > 1.0 else []:
		one += k # bad
	for k: int in range(i) if one > 1.0 else []:
		one += k
	match i:
		1: return one * SIZES[i] # bad
		2, 3: return one * REACH[i]
	match things[i]: # bad
		1: return 0.0
	return one / i + posmod(i, STEP) + (i >> 2) + (i & 3)
func _near() -> void:
	var heap := Heap.new()
	heap.add([1.0])
	var on := Vector2i(3, 4) / 2 # bad
	on.x /= 2 # bad
	if not thing or thing == null: # bad
		return
	if thing and not is_instance_valid(thing) and not 3 in things and on.x not in things:
		return
	print("%d of 3" % on.x, "a" if thing else "b", things.filter(func(one: Array) -> bool: return -one[0] < 3)) # bad
func alone() -> void:
	things[0] = things[1] / things[2]
"""


func _init() -> void:
	if not "read" in OS.get_cmdline_user_args():
		_ask_another()
		return
	_try_sample()
	var code := ThreadCode.new(ThreadCode.game())
	var names := code.on_threads.map(func(one: ThreadCode.Piece) -> String: return one.name)
	check(["_bake_block", "_relief_row", "_in_cells", "_flush", "_strew", "_line_far", "_grow", "_draw", "_run", "_frame", "_open", "make"].all(func(one: String) -> bool: return one in names) and code.maths.size() > 1500,
		"found %d functions that run on threads, with %d operators in them" % [names.size(), code.maths.size()])
	check(code.lost.is_empty(), "and could follow all of them" if code.lost.is_empty() else "; ".join(code.lost))
	var faults := code.maths.filter(func(one: ThreadCode.Maths) -> bool: return not one.fault().is_empty())
	for one: ThreadCode.Maths in faults:
		check(false, "%s:%d: %s" % [one.piece.file.path.trim_prefix("res://"), one.piece.file.line_of(one.at), one.fault()])
	check(faults.is_empty(), "each of these knows its types before it runs, and none divides whole numbers")
	done()


## Reading makes Godot complain a thousand times, which is what is read. So that happens in a Godot of its own.
func _ask_another() -> void:
	var said := []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://tests/threads_test.gd", "--", "read"], said, true)
	for line: String in str(said[0]).split("\n"):
		if line.begins_with("PASS") or line.begins_with("FAIL") or line.ends_with(" failed"):
			print(line)
	if not " failed" in str(said[0]):
		check(false, "the reader did not get to its end: %s" % str(said[0]).right(600))
	quit(1 if code or failed else 0)


func _try_sample() -> void:
	var code := ThreadCode.new([ThreadCode.Source.new("a sample", SAMPLE)] as Array[ThreadCode.Source])
	var found := {}
	for one in code.maths:
		if one.fault():
			found[one.piece.file.line_of(one.at)] = one.fault()
	var wanted := {}
	var lines := SAMPLE.split("\n")
	for i in lines.size():
		if lines[i].ends_with("# bad"):
			wanted[i + 1] = lines[i].strip_edges()
	var missed := wanted.keys().filter(func(i: int) -> bool: return not found.has(i)).map(func(i: int) -> String: return wanted[i])
	var wrong := found.keys().filter(func(i: int) -> bool: return not wanted.has(i)).map(func(i: int) -> String: return "%s (%s)" % [lines[i - 1].strip_edges(), found[i]])
	check(missed.is_empty() and wrong.is_empty() and code.lost.is_empty(), "the reader finds each of %d bad lines in a sample, and no good one" % wanted.size() if missed.is_empty() and wrong.is_empty() and code.lost.is_empty() else "in the sample the reader missed %s, took for bad %s and lost %s" % [missed, wrong, code.lost])
