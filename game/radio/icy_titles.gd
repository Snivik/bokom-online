class_name IcyTitles
extends RefCounted
## Takes the words out of a station's bytes. A station that is asked with "Icy-MetaData: 1" says in
## its header "icy-metaint" after how many bytes of music they come: one byte with their length
## (times 16), then for example StreamTitle='Artist - Title';

var every := 0 # bytes of music between two of them, 0 for none
var title := ""

var _music := 0 # bytes until the next words
var _words_left := 0
var _words := PackedByteArray()


func start(header: String) -> void:
	every = clampi(header.to_int(), 0, 10_000_000)
	_music = every
	_words_left = 0
	_words.clear()


## Returns the music only.
func feed(bytes: PackedByteArray) -> PackedByteArray:
	if every == 0:
		return bytes
	var music := PackedByteArray()
	var at := 0
	while at < bytes.size():
		if _words_left > 0:
			var some := bytes.slice(at, at + _words_left)
			_words.append_array(some)
			_words_left -= some.size()
			at += some.size()
			if _words_left == 0:
				title = title_in(_words, title)
				_words.clear()
				_music = every
		elif _music > 0:
			var some := bytes.slice(at, at + _music)
			music.append_array(some)
			_music -= some.size()
			at += some.size()
		else:
			_words_left = bytes[at] * 16
			_music = 0 if _words_left else every
			at += 1
	return music


## The title in such words, or `otherwise` if they are about something else.
static func title_in(words: PackedByteArray, otherwise := "") -> String:
	const HEAD := "StreamTitle='"
	var from := 0
	var head := HEAD.to_ascii_buffer()
	while from + head.size() <= words.size() and words.slice(from, from + head.size()) != head:
		from = words.find(head[0], from + 1)
		if from < 0:
			return otherwise
	from += head.size()
	if from > words.size():
		return otherwise
	var to := from # titles may hold apostrophes themselves, so look for the semicolon as well
	while to < words.size() and words[to] != 0 and not (words[to] == 0x27 and (to + 1 == words.size() or words[to + 1] in [0x3b, 0])):
		to += 1
	return OldText.clean(OldText.read(words.slice(from, to)).xml_unescape())
