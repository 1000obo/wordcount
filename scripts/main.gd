extends Control
## Connects the screens, the keyboard and the rules.

const MAX_HINTS := 3
const SAVE_PATH := "user://progress.json"
const STAR := preload("res://art/star.png")
const STAR_EMPTY := preload("res://art/star_empty.png")
const KEY_ROWS := ["qwertyuiop", "asdfghjkl", "zxcvbnm"]

var rules := WordRules.new()
var reject_log: RejectLog
var chain: Array[String] = []
var typed := ""
var playing := false
var gold_links := 0         # made in this round
var gold_possible := false  # whether this round offered any
var hints_used := 0
var hints_left := MAX_HINTS  # carried over between rounds
var total_stars := 0
var _queue: Array = []

@onready var start_screen: Control = %StartScreen
@onready var game_screen: Control = %GameScreen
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
	_load_progress()
	_build_keyboard()
	_fit_safe_area()
	%PlayButton.pressed.connect(new_game)
	%NewWordButton.pressed.connect(new_game)
	%NextButton.pressed.connect(new_game)
	if rules.log_rejected:
		reject_log = RejectLog.new()
	copy_button.pressed.connect(_copy_log)
	hint_button.pressed.connect(use_hint)
	%HomeButton.pressed.connect(go_home)
	%Example.setup(4)
	%Example.display(["soup", "pot"] as Array[String], "")
	go_home()


func go_home() -> void:
	playing = false
	game_screen.hide()
	copy_button.visible = reject_log != null and reject_log.size() > 0
	if copy_button.visible:
		copy_button.text = "Copy rejected guesses (%d)" % reject_log.size()
	start_screen.show()


## Starts a round. Leave the word empty to get the next one from the list.
func new_game(word := "") -> void:
	if word.is_empty():
		if _queue.is_empty():
			_queue = rules.starting_words.duplicate()
			_queue.shuffle()
		word = _queue.pop_back()
	chain = [word]
	gold_links = 0
	gold_possible = false
	hints_used = 0
	typed = ""
	playing = true
	start_screen.hide()
	game_screen.show()
	win_panel.hide()
	keyboard.show()
	info.show()
	board.setup(word.length())
	_refresh()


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
	if not playing or hints_left == 0:
		return
	var hinted := rules.hint(chain[-1], typed)
	if hinted == typed:
		_refresh("This word works. Press Enter.")  # Doesn't cost a hint.
		return
	hints_left -= 1
	hints_used += 1
	_save_progress()
	typed = hinted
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
	if rules.count_bonus_words(chain[-1]) > 0:
		gold_possible = true
	if rules.has_bonus(chain[-1], guess):
		gold_links += 1
	chain.append(guess)
	typed = ""
	if guess.length() == WordRules.FINAL_LENGTH:
		_win()
	else:
		_refresh()


## One star each for finishing, using no hints, and making a gold link.
## Every star gives back one hint, up to MAX_HINTS.
func _win() -> void:
	playing = false
	var no_hints := hints_used == 0
	var gold := gold_links > 0 or not gold_possible
	var earned := 1 + int(no_hints) + int(gold)
	var refilled := mini(earned, MAX_HINTS - hints_left)
	hints_left += refilled
	total_stars += earned
	_save_progress()

	board.display(chain, "")
	board.celebrate()
	_update_header()
	bonus_text.hide()
	meter_row.hide()
	message.text = "You made it!"
	%WinTitle.text = "%d %s" % [earned, "star" if earned == 1 else "stars"]
	_show_star(%Star1, true, "Finished")
	_show_star(%Star2, no_hints, "No hints")
	_show_star(%Star3, gold, "Gold link" if gold_links > 0 or gold_possible else "No gold needed")
	if refilled > 0:
		win_text.text = "You got %d %s back." % [refilled, "hint" if refilled == 1 else "hints"]
	else:
		win_text.text = "Your hints are full."

	var finished := chain
	await get_tree().create_timer(1.0).timeout
	if chain == finished and not playing:  # The player may have moved on already.
		info.hide()
		keyboard.hide()
		win_panel.show()
		_pop_stars()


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


func _load_progress() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var saved: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if saved is Dictionary:
		total_stars = int(saved.get("stars", 0))
		hints_left = clampi(int(saved.get("hints", MAX_HINTS)), 0, MAX_HINTS)


func _save_progress() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({ stars = total_stars, hints = hints_left }))


func _copy_log() -> void:
	DisplayServer.clipboard_set(reject_log.as_text())
	copy_button.text = "Copied. Paste it in a message."


func _update_header() -> void:
	star_count.text = str(total_stars)
	hint_button.text = "Hint (%d)" % hints_left
	hint_button.disabled = not playing or hints_left == 0


func _build_keyboard() -> void:
	for r in KEY_ROWS.size():
		var row: HBoxContainer = %KeyRows.get_child(r)
		for letter: String in KEY_ROWS[r]:
			var key := _make_key(letter.to_upper(), type_letter.bind(letter))
			key.size_flags_horizontal = SIZE_EXPAND_FILL
			row.add_child(key)
	var last_row: HBoxContainer = %KeyRows.get_child(KEY_ROWS.size() - 1)
	var erase := _make_key("", erase_letter)
	erase.icon = preload("res://art/erase.svg")
	erase.expand_icon = true
	erase.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	erase.custom_minimum_size.x = 48
	erase.tooltip_text = "Delete letter"
	last_row.add_child(erase)
	last_row.move_child(erase, 0)
	var enter := _make_key("Enter", submit)
	enter.theme_type_variation = "EnterKey"
	enter.custom_minimum_size.x = 62
	last_row.add_child(enter)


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
	for node: MarginContainer in [%StartScreen, %Header]:
		node.add_theme_constant_override("margin_top", node.get_theme_constant("margin_top") + top)
	for node: MarginContainer in [%StartScreen, %KeyMargin, %WinMargin]:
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
			go_home()
		else:
			get_tree().quit()
