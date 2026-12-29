class_name Meter
extends Control
## The far-to-close bar. The white mark in the middle is the score needed to pass.

var _fill := 0.0
var _track := StyleBoxFlat.new()
var _bar := StyleBoxFlat.new()


func _ready() -> void:
	_track.bg_color = Color("d99c00")
	_bar.bg_color = Color("8f5518")
	_track.set_corner_radius_all(5)
	_bar.set_corner_radius_all(5)


func show_score(score: int, pass_score: int) -> void:
	_fill = 0.0
	var target := clampf(score / float(pass_score) * 0.5, 0.03, 1.0)
	create_tween().tween_method(_set_fill, 0.0, target, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_fill(value: float) -> void:
	_fill = value
	queue_redraw()


func _draw() -> void:
	var top := size.y / 2 - 5
	draw_style_box(_track, Rect2(0, top, size.x, 10))
	draw_style_box(_bar, Rect2(0, top, maxf(10, size.x * _fill), 10))
	draw_rect(Rect2(size.x / 2 - 1.5, size.y / 2 - 11, 3, 22), Color("2b2005"))
