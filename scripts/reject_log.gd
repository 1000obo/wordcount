class_name RejectLog
extends RefCounted
## Remembers refused guesses during testing, so fair ones can be added later.
## Saved only on this device. Turn it off with "log_rejected" in data/settings.json.

const PATH := "user://rejected_guesses.csv"
const HEADER := "word,guess,score,reason,times"

var _times := {}  # "witch,hand,30,too far" -> how often it was refused


func _init() -> void:
	if not FileAccess.file_exists(PATH):
		return
	for line in FileAccess.get_file_as_string(PATH).split("\n", false):
		var cut := line.rfind(",")
		if line != HEADER and cut > 0:
			_times[line.left(cut)] = int(line.substr(cut + 1))


func add(word: String, guess: String, score: int, reason: String) -> void:
	var key := "%s,%s,%s,%s" % [word, guess, str(score) if score >= 0 else "", reason]
	_times[key] = _times.get(key, 0) + 1
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(as_text())
	else:
		push_warning("Could not save the rejected guesses.")


func size() -> int:
	return _times.size()


func as_text() -> String:
	var lines := PackedStringArray([HEADER])
	for key: String in _times:
		lines.append("%s,%d" % [key, _times[key]])
	return "\n".join(lines) + "\n"
