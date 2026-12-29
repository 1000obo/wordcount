class_name Board
extends Control
## Rows of tiles, each one letter shorter than the row above.

const GAP := 6.0
const ROW_STEP := 71.0
const SIDE_MARGIN := 24.0
const TILTS := [-1.2, 0.8, -0.4, 1.3, -0.9, 0.5, 1.0]

var _rows: Array[Array] = []


func _ready() -> void:
	resized.connect(_arrange)


func setup(longest: int) -> void:
	for row in _rows:
		for tile: Tile in row:
			tile.queue_free()
	_rows.clear()
	for length in range(longest, WordRules.FINAL_LENGTH - 1, -1):
		var row := []
		for i in length:
			var tile := Tile.new(TILTS[(_rows.size() * 3 + i) % TILTS.size()])
			add_child(tile)
			row.append(tile)
		_rows.append(row)
	_arrange()


func display(chain: Array[String], typed: String) -> void:
	for r in _rows.size():
		var text := _text(chain, typed, r)
		var above := _text(chain, typed, r - 1)
		var below := _text(chain, typed, r + 1)
		var row := _rows[r]
		for i in row.size():
			var look := Tile.Look.ACTIVE if r == chain.size() else Tile.Look.LATER
			if i < text.length():
				# Gold when a word starts with the last letter of the one above.
				var starts_link := i == 0 and r > 0 and text[0] == above[-1]
				var ends_link := i == row.size() - 1 and r < chain.size() and below.begins_with(text[-1])
				look = Tile.Look.LINK if starts_link or ends_link else Tile.Look.WOOD
			row[i].display(text[i] if i < text.length() else "", look)


func _text(chain: Array[String], typed: String, r: int) -> String:
	if r >= 0 and r < chain.size():
		return chain[r]
	return typed if r == chain.size() else ""


func shake_row(r: int) -> void:
	for tile: Tile in _rows[r]:
		tile.shake()


func celebrate() -> void:
	for r in _rows.size():
		for i in _rows[r].size():
			_rows[r][i].flip(0.15 + r * 0.12 + i * 0.04)


func _arrange() -> void:
	if _rows.is_empty():
		return
	var longest := _rows[0].size()
	var width := longest * (Tile.SIZE + GAP) - GAP
	var height := (_rows.size() - 1) * ROW_STEP + Tile.SIZE + 7
	# Shrink long words and tall boards to fit.
	var fit := minf(1.0, minf((size.x - SIDE_MARGIN * 2) / width, size.y / (height + 16)))
	for r in _rows.size():
		var row := _rows[r]
		var row_width := row.size() * (Tile.SIZE + GAP) - GAP
		for i in row.size():
			var offset := Vector2(i * (Tile.SIZE + GAP) - row_width / 2, r * ROW_STEP - height / 2)
			row[i].position = size / 2 + offset * fit
			row[i].scale = Vector2(fit, fit)
