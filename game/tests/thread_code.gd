class_name ThreadCode
extends Logger
## Reads the game's code and finds what could crash it on a thread; memory/godot-threads.md says why.
##
## 1. What is handed to WorkerThreadPool or to a Thread runs on threads, and so does all that it calls.
## 2. For each operator in that code it asks Godot itself for the types on both sides: it hands them to a
##    function that wants something nobody has, has the file compiled, and reads the complaints, which
##    name the type. Where Godot does not complain it does not know the type either, and must find out
##    while the game runs. That is what crashes.
##
## So it needs no luck. It does not see code that a thread reaches through signals, setters, getters,
## call("name") or a method that Godot itself calls, nor maths in the first values of a class's members
## or of parameters.

enum { NAME, NUMBER, TEXT, SIGN, LINE }

const HOLDS := {"in": 6, "==": 7, "!=": 7, "<": 7, ">": 7, "<=": 7, ">=": 7, "|": 8, "^": 9, "&": 10, "<<": 11, ">>": 11, "+": 12, "-": 12, "*": 13, "/": 13, "%": 13, "**": 16} # the higher, the closer an operator holds its sides
const HOLDS_ONE := {"not": 5, "!": 5, "-": 14, "+": 14, "~": 15} # those with one side
const CHANGES := ["+=", "-=", "*=", "/=", "%=", "**=", "&=", "|=", "^=", "<<=", ">>="]
const WORDS := ["if", "elif", "else", "while", "for", "match", "when", "return", "and", "or", "not", "as", "in", "is", "var", "const", "await"]
const STARTS := ["add_task", "add_group_task", "start"]
const WHOLE := ["int", "Vector2i", "Vector3i", "Vector4i"]


## A function, or a lambda.
class Piece:
	var file: Source
	var owner: String # the class it belongs to
	var name: String
	var takes: PackedStringArray
	var from: int # its words, without the head
	var to: int


## Something whose type Godot is asked for: a side of an operator, or what a method is called on.
class Question:
	var file: Source
	var at: int # the word it is about
	var span: Vector2i # words, from and to
	var type := ""
	var is_object := false


class Maths:
	var piece: Piece
	var at: int
	var sides: Array[Question] = []

	func fault() -> String:
		var sign := piece.file.words[at]
		for side in sides:
			if side.type.is_empty():
				return "`%s`: nothing says what `%s` is" % [sign, side.file.between(side.span)]
			if side.is_object:
				return "`%s` with an object: `%s` is %s" % [sign, side.file.between(side.span), side.type]
		if sign.trim_suffix("=") in ["/", "%"] and sides[0].type in WHOLE and sides[1].type in ["int", sides[0].type]:
			return "`%s` with whole numbers on both sides: `%s` and `%s`" % [sign, sides[0].file.between(sides[0].span), sides[1].file.between(sides[1].span)]
		return ""


## A file in words.
class Source:
	var path: String
	var text: String
	var own: String # the name of the class that the file is
	var words: PackedStringArray
	var sorts: PackedByteArray
	var starts: PackedInt32Array # where each word is in the text
	var mate: PackedInt32Array # the bracket that belongs to this one, or -1
	var begins: PackedByteArray # 1 for the first word of a statement
	var pieces: Array[Piece] = []
	var bases := {} # class -> what it extends
	var short := {} # name of a constant that holds a script -> that script's class

	func _init(where: String, code: String) -> void:
		path = where
		text = code
		own = where
		_cut()
		_find_begins()
		_find_pieces()

	func line_of(word: int) -> int:
		return text.count("\n", 0, starts[word]) + 1

	func between(span: Vector2i) -> String:
		return text.substr(starts[span.x], starts[span.y - 1] + words[span.y - 1].length() - starts[span.x])

	func is_sign(i: int, any: Array) -> bool:
		return i >= 0 and i < words.size() and sorts[i] == SIGN and words[i] in any

	func is_word(i: int, any: Array) -> bool:
		return i >= 0 and i < words.size() and sorts[i] == NAME and words[i] in any

	func _cut() -> void:
		var cutter := RegEx.create_from_string("(?<gap>[ \\t]+|#[^\\n]*|\\\\\\n)|(?<line>\\n[ \\t]*)|(?<text>[&^r]?(?:\"\"\"[\\s\\S]*?\"\"\"|\"(?:\\\\[\\s\\S]|[^\"\\\\])*\"|'(?:\\\\[\\s\\S]|[^'\\\\])*'))"
			+ "|(?<number>0[xb][0-9a-fA-F_]+|(?:\\d[\\d_]*(?:\\.\\d*)?|\\.\\d+)(?:[eE][+-]?\\d+)?)|(?<name>@?[A-Za-z_]\\w*)|(?<sign>\\*\\*=|<<=|>>=|\\*\\*|<<|>>|:=|->|&&|\\|\\||[-+*/%&|^<>=!]=|[^\\s\\w])")
		var open: Array[Vector2i] = [] # brackets, by number; and as (-1, how far it is set in) lambdas of several lines within them
		var indent := 0
		for found in cutter.search_all(text):
			if found.get_start("gap") >= 0:
				continue
			var word := found.get_string()
			var sort: int = LINE
			for one: String in ["name", "number", "text", "sign"]:
				if found.get_start(one) >= 0:
					sort = {"name": NAME, "number": NUMBER, "text": TEXT, "sign": SIGN}[one]
			if sort == LINE:
				if text.substr(found.get_end(), 1) in ["", "\n", "#"]:
					continue
				if open and open[-1].x >= 0 and words[-1] == ":" and words[open[-1].x] != "{":
					open.append(Vector2i(-1, indent))
				indent = word.length() - 1
				while open and open[-1].x < 0 and indent <= open[-1].y:
					open.pop_back()
				if open and open[-1].x >= 0:
					continue
			words.append(word)
			sorts.append(sort)
			starts.append(found.get_start())
			mate.append(-1)
			if sort == SIGN and word in ["(", "[", "{"]:
				open.append(Vector2i(words.size() - 1, 0))
			elif sort == SIGN and word in [")", "]", "}"]:
				while open[-1].x < 0:
					open.pop_back()
				mate[-1] = open.pop_back().x
				mate[mate[-1]] = words.size() - 1

	## The next of these signs or words that is not in a bracket.
	func after(from: int, any: Array) -> int:
		var i := from
		while i < words.size() and not (sorts[i] in [NAME, SIGN] and words[i] in any):
			i = maxi(mate[i], i) + 1
		return i

	func _find_begins() -> void:
		begins.resize(words.size() + 2)
		begins[0] = 1
		var choices := [] # how far each `match` that we are in is set in
		for i in words.size():
			if sorts[i] == LINE:
				while choices and words[i].length() - 1 <= choices[-1]:
					choices.pop_back()
				if choices and words[i].length() - 2 == choices[-1]:
					begins[after(i, [":"]) + 1] = 1
				if is_word(i + 1, ["match"]):
					choices.append(words[i].length() - 1)
			if sorts[i] == LINE or is_sign(i, [";"]):
				begins[i + 1] = 1
			elif is_word(i, ["func"]) or begins[i] and is_word(i, ["if", "elif", "else", "while", "for", "match"]):
				begins[after(after(i, ["in"]) if words[i] == "for" else i, [":"]) + 1] = 1

	func _find_pieces() -> void:
		var inside := [] # classes: [name, how far it is set in]
		for i in words.size():
			if sorts[i] == LINE:
				while inside and words[i].length() - 1 <= inside[-1][1]:
					inside.pop_back()
			elif is_word(i, ["func"]) and sorts[i + 1] == NAME:
				var made := piece_at(i)
				made.name = words[i + 1]
				made.owner = inside[-1][0] if inside else own
				pieces.append(made)
			elif begins[i] and is_word(i, ["class_name"]):
				own = words[i + 1]
			elif begins[i] and is_word(i, ["class"]):
				inside.append([words[i + 1], _set_in(i)])
				if words[i + 2] == "extends":
					bases[words[i + 1]] = words[i + 3]
			elif begins[i] and is_word(i, ["extends"]):
				bases[own] = words[i + 1]

	func _set_in(i: int) -> int:
		var line := text.rfind("\n", starts[i]) + 1
		return text.substr(line, starts[i] - line).length() - text.substr(line, starts[i] - line).lstrip("\t").length()

	## The function or lambda that starts with this `func`.
	func piece_at(start: int) -> Piece:
		var made := Piece.new()
		made.file = self
		var head := after(start, ["("])
		for i in range(head + 1, mate[head]):
			if sorts[i] == NAME and is_sign(i - 1, ["(", ","]) and is_sign(i + 1, [":", ":=", "=", ",", ")"]):
				made.takes.append(words[i])
		made.from = after(head, [":"]) + 1
		made.to = made.from
		while made.to < words.size() and not is_sign(made.to, [")", "]", "}"]) and not (sorts[made.to] == LINE and words[made.to].length() - 1 <= _set_in(start)) and not (sorts[start + 1] != NAME and is_sign(made.to, [","])):
			made.to = maxi(mate[made.to], made.to) + 1
		return made

	## The function that a word is in, or null.
	func around(i: int) -> Piece:
		for piece in pieces:
			if i >= piece.from and i < piece.to:
				return piece
		return null

	func ends_value(i: int) -> bool:
		return i >= 0 and (sorts[i] in [NUMBER, TEXT] or sorts[i] == NAME and not words[i] in WORDS or is_sign(i, [")", "]", "}"]))

	## How closely a word holds what is beside it: 0 for the end of a value, -1 for a part of one.
	func hold(i: int) -> int:
		var word := words[i]
		if sorts[i] == LINE or is_sign(i, [",", ";", ":", "=", ":=", "->", "&&", "||"] + CHANGES):
			return 0
		if sorts[i] in [NUMBER, TEXT] or word == "is" or word == "not" and words[i - 1] == "is" or word == "await":
			return -1
		if word == "not" and words[i + 1] == "in":
			return HOLDS["in"]
		if HOLDS_ONE.has(word) and not ends_value(i - 1):
			return HOLDS_ONE[word]
		return HOLDS.get(word, 0 if sorts[i] == NAME and word in WORDS else -1)

	func left_of(i: int, holds: int) -> Vector2i:
		var from := i
		while from > 0 and mate[from - 1] < from and (mate[from - 1] >= 0 or not (hold(from - 1) >= 0 and hold(from - 1) < holds)):
			from = mate[from - 1] if mate[from - 1] >= 0 else from - 1
		return Vector2i(from, i)

	func right_of(i: int, holds: int) -> Vector2i:
		var to := i + 1
		while hold(to) > 0 and not ends_value(to): # signs of its own
			to += 1
		while to < words.size() and (mate[to] < 0 or mate[to] > to) and (mate[to] >= 0 or hold(to) < 0 or hold(to) > holds):
			to = maxi(mate[to], to) + 1
		return Vector2i(i + 1, to)

	## The first word of the statement that a word is in.
	func statement(i: int) -> int:
		while i > 0 and not begins[i]:
			i = mate[i - 1] if mate[i - 1] >= 0 and mate[i - 1] < i else i - 1
		return i

	## What stands before the dot at `i`.
	func before_dot(i: int) -> Vector2i:
		var from := i - 1
		while true:
			while mate[from] >= 0 and mate[from] < from:
				from = mate[from]
				if not ends_value(from - 1):
					return Vector2i(from, i)
				from -= 1
			if not is_sign(from - 1, ["."]):
				return Vector2i(from, i)
			from -= 2
		return Vector2i.ZERO

	## Worked out by the compiler, so that nothing is left to do while the game runs?
	func is_fixed(span: Vector2i) -> bool:
		for i in range(span.x, span.y):
			if is_sign(i, ["[", "{"]) or sorts[i] == NAME and words[i] != words[i].to_upper() and not is_sign(i + 1, ["."]):
				return false
		return true


var files: Array[Source] = []
var on_threads: Array[Piece] = []
var maths: Array[Maths] = []
var lost: Array[String] = [] # what it could not follow
var _classes := {} # name -> is it one of the game's
var _heard := PackedStringArray()


func _init(some: Array[Source]) -> void:
	files = some
	for file in files:
		_classes[file.own] = true
		for piece in file.pieces:
			_classes[piece.owner] = true
		for found in RegEx.create_from_string("const (\\w+) :?= preload\\(\"(.+\\.gd)\"\\)").search_all(file.text):
			for other in files:
				if other.path == found.get_string(2):
					file.short[found.get_string(1)] = other.own
	OS.add_logger(self)
	var next := _first()
	while next:
		on_threads.append_array(next)
		next = _called_by(next)
	OS.remove_logger(self)


## Every script of the game, without the tests.
static func game() -> Array[Source]:
	var found: Array[Source] = []
	var folders := ["res://"]
	while folders:
		var folder: String = folders.pop_back()
		for name in DirAccess.get_files_at(folder):
			if name.ends_with(".gd"):
				found.append(Source.new(folder.path_join(name), FileAccess.get_file_as_string(folder.path_join(name))))
		for name in DirAccess.get_directories_at(folder):
			if not name.begins_with(".") and name != "tests":
				folders.append(folder.path_join(name))
	return found


# --- What runs on threads ---------------------------------------------------------------

func _first() -> Array[Piece]:
	var found: Array[Piece] = []
	for file in files:
		for i in file.words.size() - 1:
			if file.is_word(i, STARTS) and file.is_sign(i - 1, ["."]) and file.is_sign(i + 1, ["("]):
				if file.words[i] != "start" or RegEx.create_from_string("var %s(: Thread)? :?= Thread\\.new\\(\\)" % file.words[i - 2]).search(file.text):
					_add(found, _handed(file, i + 2))
	return found


func _add(to: Array[Piece], some: Array[Piece]) -> void:
	for piece in some:
		var is_new := func(one: Piece) -> bool: return one.file == piece.file and one.from <= piece.from and one.to >= piece.to
		if not to.any(is_new) and not on_threads.any(is_new):
			to.append(piece)


## The function or lambda that is handed over there.
func _handed(file: Source, i: int) -> Array[Piece]:
	if file.is_word(i, ["func"]):
		return [file.piece_at(i)]
	var name := file.words[i]
	var around := file.around(i)
	if around and name in around.takes: # whoever calls this function hands it over
		var found: Array[Piece] = []
		for k in file.words.size() - 1:
			if file.is_word(k, [around.name]) and file.is_sign(k + 1, ["("]) and file.words[k - 1] != "func":
				var at := k + 2
				for n in around.takes.find(name):
					at = file.after(at, [","]) + 1
				found.append_array(_handed(file, at))
		return found
	for k in range(around.from if around else 0, i): # a lambda with a name
		if file.is_word(k, [name]) and file.is_sign(k + 1, [":=", "="]) and file.is_word(k + 2, ["func"]):
			return [file.piece_at(k + 2)]
	var known := _methods(around.owner if around else file.own, name)
	if known.is_empty():
		lost.append("%s:%d: what runs there on a thread? `%s`" % [file.path, file.line_of(i), name])
	return known


## Vector2, Image, OS and the like?
static func _is_godots(name: String) -> bool:
	return ClassDB.class_exists(name) or Engine.has_singleton(name) or range(TYPE_MAX).any(func(type: int) -> bool: return type_string(type) == name)


## Functions of a class with this name, also those it has from another, and those of others that extend it.
func _methods(owner: String, name: String) -> Array[Piece]:
	var found: Array[Piece] = []
	for file in files:
		for piece in file.pieces:
			if piece.name == name and (piece.owner == owner or _comes_from(owner, piece.owner) or _comes_from(piece.owner, owner)):
				found.append(piece)
	return found


func _comes_from(one: String, other: String) -> bool:
	for file in files:
		if file.bases.has(one):
			return file.bases[one] == other or _comes_from(file.bases[one], other)
	return false


## Asks about everything in these pieces, notes the maths, and returns what else they call.
func _called_by(some: Array[Piece]) -> Array[Piece]:
	var found: Array[Piece] = []
	var questions: Array[Question] = []
	var calls := [] # [the question what it is called on, the name]
	for piece in some:
		var file := piece.file
		for i in range(piece.from, piece.to):
			var one := _maths_at(piece, i)
			if one:
				maths.append(one)
				questions.append_array(one.sides)
			if file.sorts[i] != NAME or file.words[i] in WORDS:
				continue
			var name := file.words[i]
			if file.is_sign(i - 1, ["."]) and file.is_sign(i + 1, ["("]):
				var on := file.before_dot(i - 1)
				var what: String = file.short.get(file.words[on.y - 1], file.words[on.y - 1]) # a class, perhaps
				if _classes.has(what):
					_add(found, _methods(what, "_init" if name == "new" else name))
				elif what == "self" or what == "super":
					_add(found, _methods(piece.owner, name))
				elif name == "call" or name == "callv":
					_add(found, _handed(file, on.x))
				elif on.y - on.x > 1 or not _is_godots(what):
					calls.append([_question(file, i, on), name])
					questions.append(calls[-1][0])
			elif not file.is_sign(i - 1, ["."]) and (file.is_sign(i + 1, ["("]) or file.is_sign(i - 1, ["(", ","]) and file.is_sign(i + 1, [")", ","])):
				var own := _methods(piece.owner, name)
				_add(found, own if own else _methods(file.own, name))
	_ask(questions)
	for call: Array in calls:
		var type: String = call[0].type
		if type.is_empty(): # then it may be any with that name
			for file in files:
				_add(found, file.pieces.filter(func(one: Piece) -> bool: return one.name == call[1]))
		elif _classes.has(type):
			_add(found, _methods(type, call[1]))
	return found


# --- The maths in it -----------------------------------------------------------------------

func _question(file: Source, at: int, span: Vector2i) -> Question:
	var made := Question.new()
	made.file = file
	made.at = at
	made.span = span
	return made


func _maths_at(piece: Piece, i: int) -> Maths:
	var file := piece.file
	var word := file.words[i]
	var spans: Array[Vector2i] = []
	if file.is_sign(i, CHANGES):
		spans = [file.left_of(i, 1), file.right_of(i, 0)]
	elif file.begins[i] and file.is_word(i, ["match"]):
		spans = [Vector2i(i + 1, file.after(i, [":"]))]
	elif file.sorts[i] in [NAME, SIGN] and (HOLDS.has(word) or HOLDS_ONE.has(word)):
		if word == "not" and (file.words[i + 1] == "in" or file.words[i - 1] == "is"):
			return null
		if HOLDS_ONE.has(word) and not file.ends_value(i - 1):
			spans = [file.right_of(i, HOLDS_ONE[word])]
		elif word == "in" and file.is_word(file.statement(i), ["for"]) and file.after(file.statement(i), ["in"]) == i:
			return null
		else:
			spans = [file.left_of(i - 1 if file.is_word(i - 1, ["not"]) else i, HOLDS[word]), file.right_of(i, HOLDS[word])]
	if spans.is_empty() or spans.all(file.is_fixed):
		return null
	var made := Maths.new()
	made.piece = piece
	made.at = i
	for span in spans:
		made.sides.append(_question(file, i, span))
	return made


# --- Asking Godot -----------------------------------------------------------------------------

func _ask(questions: Array[Question]) -> void:
	for file in files:
		var own := questions.filter(func(one: Question) -> bool: return one.file == file)
		if own:
			_ask_about(file, own)


## Each question is a call right before the statement, where all that the statement knows is known too.
func _ask_about(file: Source, questions: Array) -> void:
	var asked := {} # letter in the text -> what goes in there
	var end := "\nclass Ask_:\n\tstatic func all() -> void:\n\t\task_x(1)\n\tstatic func ask_x(_is: Ask_) -> bool:\n\t\treturn true\n"
	for n in questions.size():
		var one: Question = questions[n]
		var start := file.statement(one.at)
		var is_elif := file.is_word(start, ["elif"])
		var at := file.starts[start + int(is_elif)]
		asked[at] = asked.get(at, "") + "Ask_.ask_%d(%s)%s " % [n, file.between(one.span), " and" if is_elif else ";"]
		end += "\tstatic func ask_%d(_is: Ask_) -> bool:\n\t\treturn true\n" % n
	var places := asked.keys()
	places.sort()
	var code := ""
	var done := 0
	for at: int in places:
		code += file.text.substr(done, at - done) + asked[at]
		done = at
	var script: GDScript = load(file.path) if ResourceLoader.exists(file.path) else GDScript.new()
	script.source_code = code + file.text.substr(done) + end
	_heard.clear()
	script.reload(true)
	var reader := RegEx.create_from_string("\"ask_(\\w+)\\(\\)\" function.* but is \"(.*)\"")
	var answered := false
	for line in _heard:
		var found := reader.search(line)
		if found and found.get_string(1) == "x":
			answered = true
		elif found:
			var one: Question = questions[found.get_string(1).to_int()]
			one.type = found.get_string(2)
			one.is_object = ClassDB.class_exists(one.type) or _classes.has(one.type)
	for one: Question in questions:
		if file.between(one.span) == "null":
			one.type = "null"
	if not answered:
		lost.append("%s: Godot cannot read it with the questions in it: %s" % [file.path, "; ".join(_heard)])


func _log_error(_function: String, _file: String, _line: int, code: String, _why: String, _notify: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
	_heard.append(code)
