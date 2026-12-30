class_name Progress
extends RefCounted
## Levels, stars and hints: what the player has done and what is unlocked. Saved on the device.

const MAX_HINTS := 3
const STARS_PER_LEVEL := 3
const SAVE_PATH := "user://progress.json"

var chapters: Array      # each has letters, gold (links needed for the third star) and words
var hints := MAX_HINTS
var _best := {}          # starting word -> most stars earned in one try
var _hinted := {}        # starting word -> words that hints have pointed to on that level
var _last_day := ""      # when the daily hint was last given


func _init() -> void:
	chapters = load("res://data/levels.json").data
	_load()


func stars(word: String) -> int:
	return _best.get(word, 0)


func chapter_stars(chapter: int) -> int:
	var sum := 0
	for word: String in chapters[chapter].words:
		sum += stars(word)
	return sum


func total_stars() -> int:
	var sum := 0
	for i in chapters.size():
		sum += chapter_stars(i)
	return sum


## A chapter opens once you have half of all the stars in the chapters before it.
func stars_needed(chapter: int) -> int:
	var levels := 0
	for i in chapter:
		levels += chapters[i].words.size()
	@warning_ignore("integer_division")
	return levels * STARS_PER_LEVEL / 2


func is_open(chapter: int) -> bool:
	return total_stars() >= stars_needed(chapter)


func last_open_chapter() -> int:
	var last := 0
	for i in chapters.size():
		if is_open(i):
			last = i
	return last


## Saves a finished level. Returns how many of its stars are new.
## Each new star gives back a hint, so replaying a level can't be used to collect hints.
func finish(word: String, earned: int) -> int:
	var new_stars := maxi(0, earned - stars(word))
	_best[word] = maxi(earned, stars(word))
	hints = mini(MAX_HINTS, hints + new_stars)
	_save()
	return new_stars


## Uses up a hint and remembers the word it pointed to.
func spend_hint(level_word: String, hinted: String) -> void:
	hints -= 1
	if not _hinted.has(level_word):
		_hinted[level_word] = []
	if not hinted in _hinted[level_word]:
		_hinted[level_word].append(hinted)
	_save()


## True if a hint has ever pointed to this word on this level. Such words don't count
## towards the "No hints" star, so replaying with the same answers doesn't earn it.
func was_hinted(level_word: String, word: String) -> bool:
	return word in _hinted.get(level_word, [])


## Gives one free hint each new day, so running out never blocks the player for long.
func give_daily_hint() -> void:
	var today := Time.get_date_string_from_system()
	if today == _last_day:
		return
	if _last_day:
		hints = mini(MAX_HINTS, hints + 1)
	_last_day = today
	_save()


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if saved is Dictionary:
		hints = clampi(int(saved.get("hints", MAX_HINTS)), 0, MAX_HINTS)
		_last_day = str(saved.get("last_day", ""))
		var best: Variant = saved.get("best", {})
		if best is Dictionary:
			for word: String in best:
				_best[word] = clampi(int(best[word]), 0, STARS_PER_LEVEL)
		var hinted: Variant = saved.get("hinted", {})
		if hinted is Dictionary:
			_hinted = hinted


func _save() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({ best = _best, hints = hints, hinted = _hinted, last_day = _last_day }))
	else:
		push_warning("Could not save progress.")
