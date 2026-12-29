class_name WordRules
extends RefCounted
## The game rules and word data. Knows nothing about the screen.
## Each word must be one letter shorter than the last and close to it in meaning.
## Starting with the last letter of the word above is a bonus, not a rule.

const FINAL_LENGTH := 3
const NO_WORD := 65535
const ENDINGS := ["", "s", "es", "d", "ed", "r", "er", "ers", "ing", "ings"]

var pass_score: int
var starting_words: Array
var log_rejected: bool
var _extra: Dictionary
var _words: PackedStringArray
var _index := {}               # word -> its position in _words
var _groups := {}              # "t6" -> words starting with t that have 6 letters
var _gold := {}                # remembered answers for count_bonus_words()
var _size: int                 # how many numbers describe each word
var _vectors: PackedByteArray  # the embeddings, one after another
var _lengths := {}             # remembered answers for _vector_length()
var _reach: PackedByteArray
var _suggestions: PackedByteArray


func _init() -> void:
	var settings: Dictionary = load("res://data/settings.json").data
	pass_score = int(settings.pass_score)
	log_rejected = settings.get("log_rejected", false)
	_extra = settings.extra_links

	var data: Dictionary = load("res://data/words.json").data
	_words = data.words.split(" ")
	_size = int(data.size)
	_vectors = Marshalls.base64_to_raw(data.vectors)
	_reach = Marshalls.base64_to_raw(data.reach)
	_suggestions = Marshalls.base64_to_raw(data.suggestions)
	assert(_vectors.size() == _words.size() * _size, "words.json is damaged: run tools/build_words.py again.")
	for i in _words.size():
		_index[_words[i]] = i
		var key := _words[i][0] + str(_words[i].length())
		if not _groups.has(key):
			_groups[key] = PackedStringArray()
		_groups[key].append(_words[i])

	starting_words = settings.starting_words.filter(
		func(word: String) -> bool:
			var ok := word.length() > FINAL_LENGTH and knows(word) and can_finish(word)
			if not ok:
				push_warning("Skipped starting word without a solution: " + word)
			return ok)


func knows(word: String) -> bool:
	return _index.has(word)


## Cosine similarity between two words' embeddings, from 0 (unrelated) to 100.
func closeness(a: String, b: String) -> int:
	var start_a: int = _index[a] * _size
	var start_b: int = _index[b] * _size
	var dot := 0
	for i in _size:
		dot += _vectors.decode_s8(start_a + i) * _vectors.decode_s8(start_b + i)
	return clampi(floori(100.0 * dot / (_vector_length(a) * _vector_length(b))), 0, 100)


func _vector_length(word: String) -> float:
	if not _lengths.has(word):
		var start: int = _index[word] * _size
		var sum := 0
		for i in _size:
			var x := _vectors.decode_s8(start + i)
			sum += x * x
		_lengths[word] = sqrt(sum)
	return _lengths[word]


## True if a 3-letter word can still be reached from here.
func can_finish(word: String) -> bool:
	if word.length() == FINAL_LENGTH or _reach[_index[word]] >= pass_score:
		return true
	return _extra.get(word, []).any(func(next: String) -> bool: return knows(next) and can_finish(next))


## True for TREES and TREE, or PLAYING and PLAYED: too alike to count as a new word.
## Keep in step with same_word() in tools/build_words.py.
func is_same_word(longer: String, shorter: String) -> bool:
	var shared := 0
	while shared < shorter.length() and longer[shared] == shorter[shared]:
		shared += 1
	if shared == shorter.length() or (shorter.length() >= 5 and shared >= shorter.length() - 1):
		return true
	return shared >= 3 and longer.substr(shared) in ENDINGS and shorter.substr(shared) in ENDINGS


func has_bonus(previous: String, guess: String) -> bool:
	return guess.begins_with(previous[-1])


## How many accepted words would earn the gold bonus.
func count_bonus_words(previous: String) -> int:
	if not _gold.has(previous):
		_gold[previous] = 0
		for word: String in _groups.get(previous[-1] + str(previous.length() - 1), []):
			if check(previous, word).ok:
				_gold[previous] += 1
	return _gold[previous]


## Returns { ok, message, score, reason }. The score is -1 when there is none to show.
## The reason is only set for refused guesses worth logging.
func check(previous: String, guess: String) -> Dictionary:
	var needed := previous.length() - 1
	if guess.length() != needed:
		return _no("You need %d letters." % needed)
	if not knows(guess):
		return _no("%s isn't in the word list." % guess.to_upper(), -1, "unknown word")
	if is_same_word(previous, guess):
		return _no("%s is too much like %s. Try a new word." % [guess.to_upper(), previous.to_upper()])
	var score := closeness(previous, guess)
	if score < pass_score:
		if not guess in _extra.get(previous, []):
			return _no(_distance_message(previous, guess, score), score, "too far")
		score = pass_score
	if not can_finish(guess):
		return _no("%s fits, but nothing follows it. Try another." % guess.to_upper(), -1, "dead end")
	return { ok = true, message = "", score = score, reason = "" }


## Returns what the player should have typed after one hint: the longest useful
## part of "typed" plus the next letter.
func hint(previous: String, typed: String) -> String:
	var needed := previous.length() - 1
	if typed.length() == needed and check(previous, typed).ok:
		return typed
	var options := _hint_words(previous)
	for kept in range(mini(typed.length(), needed - 1), -1, -1):
		for word in options:
			if word.begins_with(typed.left(kept)):
				return word.left(kept + 1)
	return typed


func _hint_words(previous: String) -> Array[String]:
	var options: Array[String] = []
	var row: int = _index[previous] * (_suggestions.size() / _words.size())
	for i in range(row, row + _suggestions.size() / _words.size(), 2):
		var n := _suggestions.decode_u16(i)
		if n != NO_WORD:
			options.append(_words[n])
	options.append_array(_extra.get(previous, []))
	return options.filter(func(word: String) -> bool: return check(previous, word).ok)


## Says how near a refused guess was, compared with the score it needed.
func _distance_message(previous: String, guess: String, score: int) -> String:
	var text := "%s is too far from %s."
	if score >= pass_score * 0.8:
		text = "So close! %s is almost near enough to %s."
	elif score >= pass_score * 0.5:
		text = "%s is a little far from %s."
	return text % [guess.to_upper(), previous.to_upper()]


func _no(message: String, score := -1, reason := "") -> Dictionary:
	return { ok = false, message = message, score = score, reason = reason }
