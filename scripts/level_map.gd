class_name LevelMap
extends VBoxContainer
## The list of chapters, each with a grid of level buttons.

signal level_chosen(chapter: int, level: int)

const COLUMNS := 5
const STAR := preload("res://art/star.png")
const STAR_EMPTY := preload("res://art/star_empty.png")
const BOLD := preload("res://fonts/BricolageGrotesque-ExtraBold.ttf")
const SOFT_INK := Color("5c4500")


func show_progress(progress: Progress) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	for i in progress.chapters.size():
		add_child(_make_chapter(progress, i))


func _make_chapter(progress: Progress, chapter: int) -> Control:
	var info: Dictionary = progress.chapters[chapter]
	var open := progress.is_open(chapter)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)

	var heading := HBoxContainer.new()
	var title := Label.new()
	title.text = "Chapter %d" % (chapter + 1)
	title.add_theme_font_override("font", BOLD)
	title.add_theme_font_size_override("font_size", 26)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	heading.add_child(title)
	var side := Label.new()
	if open:
		side.text = "%d of %d stars" % [progress.chapter_stars(chapter), info.words.size() * Progress.STARS_PER_LEVEL]
	else:
		side.text = "Opens at %d stars" % progress.stars_needed(chapter)
	side.add_theme_font_size_override("font_size", 16)
	heading.add_child(side)
	box.add_child(heading)

	var detail := Label.new()
	detail.text = "%s letters, %d gold %s for the third star" % [
		info.letters, info.gold, "link" if info.gold == 1 else "links"]
	detail.add_theme_font_size_override("font_size", 15)
	detail.add_theme_color_override("font_color", SOFT_INK)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(detail)

	var grid := GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override("h_separation", 9)
	grid.add_theme_constant_override("v_separation", 12)
	for level in info.words.size():
		grid.add_child(_make_level(chapter, level, progress.stars(info.words[level]), open))
	box.add_child(grid)
	return box


func _make_level(chapter: int, level: int, stars: int, open: bool) -> Button:
	var button := Button.new()
	button.theme_type_variation = "Level"
	button.custom_minimum_size = Vector2(0, 68)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.focus_mode = FOCUS_NONE
	button.mouse_filter = MOUSE_FILTER_PASS  # Lets a drag that starts on a button scroll the list.
	button.disabled = not open
	button.text = str(level + 1)
	button.pressed.connect(func() -> void: level_chosen.emit(chapter, level))
	if open:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 1)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		row.offset_top = -27
		row.offset_bottom = -11
		for i in Progress.STARS_PER_LEVEL:
			var star := TextureRect.new()
			star.texture = STAR if i < stars else STAR_EMPTY
			star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			star.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			star.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			star.custom_minimum_size = Vector2(16, 16)
			star.mouse_filter = MOUSE_FILTER_IGNORE
			row.add_child(star)
		button.add_child(row)
	return button
