class_name Tile
extends Control
## One square on the board: an empty slot or a wooden letter.

enum Look { LATER, ACTIVE, WOOD, LINK }

const SIZE := 52.0
const ART := {
	Look.LATER: preload("res://art/slot.png"),
	Look.ACTIVE: preload("res://art/slot_active.png"),
	Look.WOOD: preload("res://art/tile_wood.png"),
	Look.LINK: preload("res://art/tile_link.png"),
}
const INK := { Look.WOOD: Color("fff6d6"), Look.LINK: Color("2b2005") }
const FONT := preload("res://fonts/BricolageGrotesque-ExtraBold.ttf")

var _slot := TextureRect.new()
var _piece := TextureRect.new()
var _letter := Label.new()
var _tilt := 0.0
var _tween: Tween


func _init(tilt := 0.0) -> void:
	_tilt = deg_to_rad(tilt)
	custom_minimum_size = Vector2(SIZE, SIZE)
	mouse_filter = MOUSE_FILTER_IGNORE
	for art: TextureRect in [_slot, _piece]:
		# The pictures are larger than the tile, to leave room for its side and shadow.
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.mouse_filter = MOUSE_FILTER_IGNORE
		art.position = Vector2(-10, -8)
		art.size = Vector2(72, 80)
		art.pivot_offset = Vector2(36, 34)
		add_child(art)
	_letter.position = Vector2(10, 8)
	_letter.size = Vector2(SIZE, SIZE)
	_letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_letter.add_theme_font_override("font", FONT)
	_letter.add_theme_font_size_override("font_size", 30)
	_piece.add_child(_letter)
	_piece.hide()


func display(letter: String, look: Look) -> void:
	var is_piece := look == Look.WOOD or look == Look.LINK
	var is_new := is_piece and not _piece.visible
	_slot.texture = ART[Look.LATER if is_piece else look]
	_piece.visible = is_piece
	if is_piece:
		_piece.texture = ART[look]
		_letter.text = letter.to_upper()
		_letter.add_theme_color_override("font_color", INK[look])
	if is_new:
		_drop()


func flip(delay: float) -> void:
	_restart()
	_tween.tween_interval(delay)
	_tween.tween_property(_piece, "scale:x", 0.0, 0.12)
	_tween.tween_property(_piece, "scale:x", 1.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func shake() -> void:
	_restart()
	for x: float in [-7, 7, -5, 5, 0]:
		_tween.tween_property(_piece, "position:x", -10.0 + x, 0.05)


func _drop() -> void:
	_restart()
	_piece.position.y = -26
	_piece.scale = Vector2(1.15, 1.15)
	_tween.set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_piece, "position:y", -8.0, 0.11)
	_tween.tween_property(_piece, "scale", Vector2.ONE, 0.11)


func _restart() -> void:
	if _tween:
		_tween.kill()
	_piece.position = Vector2(-10, -8)
	_piece.scale = Vector2.ONE
	_piece.rotation = _tilt
	_tween = create_tween()
