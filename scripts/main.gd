extends Control
## Connects the screens, the keyboard and the rules.

const STAR := preload("res://art/star.png")
const STAR_EMPTY := preload("res://art/star_empty.png")
const KEY_ROWS := ["qwertyuiop", "asdfghjkl", "zxcvbnm"]

var rules := WordRules.new()
var progress := Progress.new()
var reject_log: RejectLog
var chain: Array[String] = []
var typed := ""
var playing := false
var chapter := 0
var level := 0
var gold_links := 0  # made in this round
var hints_used := 0
var hinted_word := ""  # a word from an earlier hint that was played in this round

@onready var start_screen: Control = %StartScreen
@onready var map_screen: Control = %MapScreen
@onready var map: LevelMap = %LevelMap
@onready var map_scroll: ScrollContainer = %MapScroll
@onready var game_screen: Control = %GameScreen
@onready var level_text: Label = %LevelText
@onready var board: Board = %Board
@onready var message: Label = %Message
@onready var bonus_text: Label = %BonusText
@onready var star_count: Label = %StarCount
@onready var meter_row: Control = %MeterRow
@onready var meter: Meter = %Meter
@onready var info: Control = %Info
@onready var keyboard: Control = %Keyboard
@onready var hint_button: Button = %HintButton
@onready var copy_button: Button = %CopyLogButton
@onready var win_panel: Control = %WinPanel
@onready var win_text: Label = %WinText


func _ready() -> void:
	_build_keyboard()
	_fit_safe_area()
	%PlayButton.pressed.connect(show_map)
	%MapBackButton.pressed.connect(go_home)
	map.level_chosen.connect(start_level)
	%RestartButton.pressed.connect(restart)
	%NextButton.pressed.connect(next_level)
	%LevelsButton.pressed.connect(show_map)
	if rules.log_rejected:
		reject_log = RejectLog.new()
	copy_button.pressed.connect(_copy_log)
	hint_button.pressed.connect(use_hint)
	%HomeButton.pressed.connect(show_map)
	%Example.setup(4)
	%Example.display(["soup", "pot"] as Array[String], "")
	chapter = progress.last_open_chapter()
	go_home()


func go_home() -> void:
	_show_screen(start_screen)
	copy_button.visible = reject_log != null and reject_log.size() > 0
	if copy_button.visible:
		copy_button.text = "Copy rejected guesses (%d)" % reject_log.size()


func show_map() -> void:
	progress.give_daily_hint()
	map.show_progress(progress)
	%MapStarCount.text = str(progress.total_stars())
	_show_screen(map_screen)
	await get_tree().process_frame  # The list needs a frame to work out its size.
	if map.get_child_count() > chapter:
		map_scroll.scroll_vertical = int(map.get_child(chapter).position.y)


func start_level(new_chapter: int, new_level: int) -> void:
	chapter = new_chapter
	level = new_level
	restart()


func restart() -> void:
	chain = [_level_word()]
	gold_links = 0
	hints_used = 0
	hinted_word = ""
	typed = ""
	_show_screen(game_screen)
	playing = true
	win_panel.hide()
	keyboard.show()
	info.show()
	board.setup(chain[0].length())
	_refresh()


## Goes on to the next level, or to the map if the next chapter is still locked.
func next_level() -> void:
	if level + 1 < progress.chapters[chapter].words.size():
		start_level(chapter, level + 1)
	elif chapter + 1 < progress.chapters.size() and progress.is_open(chapter + 1):
		start_level(chapter + 1, 0)
	else:
		show_map()


func _level_word() -> String:
	return progress.chapters[chapter].words[level]


func _show_screen(screen: Control) -> void:
	playing = false
	for other: Control in [start_screen, map_screen, game_screen]:
		other.visible = other == screen


func type_letter(letter: String) -> void:
	if playing and typed.length() < chain[-1].length() - 1:
		typed += letter
		_refresh()


func erase_letter() -> void:
	if playing and not typed.is_empty():
		typed = typed.left(-1)
		_refresh()


## Reveals the next letter, and clears any typed letters that lead nowhere.
func use_hint() -> void:
	if not playing or progress.hints == 0:
		return
	var word := rules.hint_word(chain[-1], typed)
	if word == typed:
		_refresh("This word works. Press Enter.")  # Doesn't cost a hint.
		return
	progress.spend_hint(_level_word(), word)
	hints_used += 1
	var same := 0
	while same < typed.length() and typed[same] == word[same]:
		same += 1
	typed = word.left(same + 1)
	_refresh()


func submit() -> void:
	if not playing:
		return
	var guess := typed
	var result := rules.check(chain[-1], guess)
	if not result.ok:
		if reject_log and result.reason:
			reject_log.add(chain[-1], guess, result.score, result.reason)
		_refresh(result.message, result.score)
		board.shake_row(chain.size())
		return
	if rules.has_bonus(chain[-1], guess):
		gold_links += 1
	chain.append(guess)
	typed = ""
	var notice := ""
	if hints_used == 0 and not hinted_word and progress.was_hinted(_level_word(), guess):
		hinted_word = guess
		if progress.stars(_level_word()) < Progress.STARS_PER_LEVEL:
			notice = "%s was a hint, so you won't get the \"No hints\" star this time." % guess.to_upper()
	if guess.length() == WordRules.FINAL_LENGTH:
		_win()
	else:
		_refresh(notice)


## One star each for finishing, using no hints, and reaching the level's gold target.
func _win() -> void:
	playing = false
	var target: int = progress.chapters[chapter].gold
	var no_hints := hints_used == 0 and not hinted_word
	var gold := gold_links >= target
	var earned := 1 + int(no_hints) + int(gold)
	var chapter_was_open := _next_chapter_open()
	var hints_before := progress.hints
	var new_stars := progress.finish(_level_word(), earned)

	board.display(chain, "")
	board.celebrate()
	_update_header()
	bonus_text.hide()
	meter_row.hide()
	message.text = "You made it!"
	%WinTitle.text = "%d %s" % [earned, "star" if earned == 1 else "stars"]
	_show_star(%Star1, true, "Finished")
	_show_star(%Star2, no_hints, "%s was a hint" % hinted_word.to_upper() if hinted_word else "No hints")
	_show_star(%Star3, gold, "Gold %d/%d" % [mini(gold_links, target), target])
	var refilled := progress.hints - hints_before
	if _next_chapter_open() and not chapter_was_open:
		win_text.text = "Chapter %d is open!" % (chapter + 2)
	elif refilled > 0:
		win_text.text = "You got %d %s back." % [refilled, "hint" if refilled == 1 else "hints"]
	elif new_stars > 0:
		win_text.text = "Your hints are full."
	else:
		win_text.text = "Your best here is %d %s." % [
			progress.stars(_level_word()), "star" if progress.stars(_level_word()) == 1 else "stars"]

	var finished := chain
	await get_tree().create_timer(1.0).timeout
	if chain == finished and not playing:  # The player may have moved on already.
		info.hide()
		keyboard.hide()
		win_panel.show()
		_pop_stars()


func _next_chapter_open() -> bool:
	return chapter + 1 < progress.chapters.size() and progress.is_open(chapter + 1)


func _show_star(slot: Control, earned: bool, caption: String) -> void:
	slot.get_node("Picture").texture = STAR if earned else STAR_EMPTY
	slot.get_node("Caption").text = caption
	slot.modulate.a = 1.0 if earned else 0.6


func _pop_stars() -> void:
	for i in 3:
		var picture: Control = [%Star1, %Star2, %Star3][i].get_node("Picture")
		picture.pivot_offset = Vector2(picture.size.x / 2, 32)
		picture.scale = Vector2.ZERO
		var tween := create_tween()
		tween.tween_interval(0.1 + i * 0.18)
		tween.tween_property(picture, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _refresh(text := "", score := -1) -> void:
	board.display(chain, typed)
	_update_header()
	message.text = text if text else "%d letters, close in meaning to %s" % [chain[-1].length() - 1, chain[-1].to_upper()]
	var gold_words := rules.count_bonus_words(chain[-1])
	if gold_words > 0:
		bonus_text.text = "Start with %s for a gold link (%d %s)" % [
			chain[-1][-1].to_upper(), gold_words, "word" if gold_words == 1 else "words"]
	else:
		bonus_text.text = "No gold word here, so use any letter"
	bonus_text.visible = score < 0  # The far-to-close bar takes its place.
	meter_row.visible = score >= 0
	if score >= 0:
		meter.show_score(score, rules.pass_score)


func _copy_log() -> void:
	DisplayServer.clipboard_set(reject_log.as_text())
	copy_button.text = "Copied. Paste it in a message."


func _update_header() -> void:
	var target: int = progress.chapters[chapter].gold
	level_text.text = "Level %d-%d  ·  Gold links %d/%d" % [
		chapter + 1, level + 1, mini(gold_links, target), target]
	star_count.text = str(progress.total_stars())
	hint_button.text = "Hint (%d)" % progress.hints
	hint_button.disabled = not playing or progress.hints == 0


func _build_keyboard() -> void:
	for r in KEY_ROWS.size():
		var row: HBoxContainer = %KeyRows.get_child(r)
		for letter: String in KEY_ROWS[r]:
			var key := _make_key(letter.to_upper(), type_letter.bind(letter))
			key.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(key)
	# Enter on the left and delete on the right, on either side of the last row.
	var last_row: HBoxContainer = %KeyRows.get_child(KEY_ROWS.size() - 1)
	var enter := _make_key("Enter", submit)
	enter.theme_type_variation = "EnterKey"
	enter.custom_minimum_size.x = 62
	last_row.add_child(enter)
	last_row.move_child(enter, 0)
	var erase := _make_key("", erase_letter)
	erase.icon = preload("res://art/erase.svg")
	erase.expand_icon = true
	erase.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	erase.custom_minimum_size.x = 48
	erase.tooltip_text = "Delete letter"
	last_row.add_child(erase)


func _make_key(text: String, action: Callable) -> Button:
	var key := Button.new()
	key.text = text
	key.theme_type_variation = "Key"
	key.custom_minimum_size.y = 58
	key.focus_mode = FOCUS_NONE
	key.pressed.connect(action)
	return key


## Keeps buttons clear of notches and the home bar on phones.
func _fit_safe_area() -> void:
	if not OS.has_feature("mobile"):
		return
	var window := Vector2(DisplayServer.window_get_size())
	var safe := DisplayServer.get_display_safe_area()
	var ratio := get_viewport_rect().size.y / window.y
	var top := int(safe.position.y * ratio)
	var bottom := int(maxf(0, window.y - safe.end.y) * ratio)
	for node: MarginContainer in [%StartScreen, %MapHeader, %Header]:
		node.add_theme_constant_override("margin_top", node.get_theme_constant("margin_top") + top)
	for node: MarginContainer in [%StartScreen, %MapMargin, %KeyMargin, %WinMargin]:
		node.add_theme_constant_override("margin_bottom", node.get_theme_constant("margin_bottom") + bottom)


## Lets you play with a real keyboard while testing on a computer.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not event.is_echo():
				submit()
		KEY_BACKSPACE:
			erase_letter()
		_:
			var letter := String.chr(event.unicode).to_lower() if event.unicode else ""
			if letter >= "a" and letter <= "z":
				type_letter(letter)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:  # Android back button
		if game_screen.visible:
			show_map()
		elif map_screen.visible:
			go_home()
		else:
			get_tree().quit()
