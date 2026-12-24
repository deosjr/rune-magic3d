extends Control
## The player's spell slate: a row of sockets holding the spell they will cast
## or inscribe, always visible at the bottom of the screen. Opening it (Tab)
## frees the mouse and shows the runes they know, to click into the sockets.
##
## Runes are shown as glyphs only; working out what they mean is the game.
## F1 toggles names, as a development aid.

const Runes := preload("res://magic/runes.gd")
const Spell := preload("res://magic/spell.gd")
const Glyph := preload("res://magic/glyph.gd")

const CELL := 56.0
const GAP := 10.0
const BOTTOM_MARGIN := 36.0
const STEP := 0.14  ## Seconds between runes lighting up after a cast.

const SOCKET_COLOR := Color(1.0, 1.0, 1.0, 0.25)
const HUNGRY_COLOR := Color(1.0, 0.7, 0.2)
const IDLE_COLOR := Color(0.95, 0.9, 0.7)
const LIT_COLOR := Color(0.4, 0.9, 1.0)
const FAIL_COLOR := Color(1.0, 0.25, 0.2)

var sockets := 4
var runes: Array[StringName] = []
var known: Array[StringName] = Runes.ALL.duplicate()

var _open := false
var _show_names := false
var _colors := {}  ## Socket index -> Color, while a cast is being played back.
var _playing := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return _open


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_TAB:
			_set_open(not _open)
			get_viewport().set_input_as_handled()
		KEY_F1:
			_show_names = not _show_names
			queue_redraw()
		KEY_BACKSPACE:
			if _open and not runes.is_empty():
				runes.pop_back()
				queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton and event.pressed
			and event.button_index == MOUSE_BUTTON_LEFT):
		return
	for i in known.size():
		if _palette_rect(i).has_point(event.position) and runes.size() < sockets:
			runes.append(known[i])
	for i in runes.size():
		if _socket_rect(i).has_point(event.position):
			runes.remove_at(i)
			break
	_colors.clear()
	queue_redraw()
	accept_event()


## Shows how a cast went: runes light in evaluation order, a fizzle turns red.
func play(result: Spell.Result) -> void:
	_playing += 1
	var ticket := _playing
	_colors.clear()
	queue_redraw()
	for index in result.trace:
		_colors[index] = LIT_COLOR
		queue_redraw()
		await get_tree().create_timer(STEP).timeout
		if ticket != _playing:
			return
	if not result.ok():
		_colors[result.failed_at] = FAIL_COLOR
		queue_redraw()
	await get_tree().create_timer(STEP * 3.0).timeout
	if ticket != _playing:
		return
	_colors.clear()
	queue_redraw()


func _set_open(open: bool) -> void:
	_open = open
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	queue_redraw()


func _draw() -> void:
	if _open:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.45))
		for i in known.size():
			_draw_rune(known[i], _palette_rect(i), IDLE_COLOR)

	# The first empty socket glows while some verb still lacks an argument.
	var hungry := Spell.hunger(runes) > 0
	for i in sockets:
		var rect := _socket_rect(i)
		var waiting := hungry and i == runes.size()
		draw_rect(rect, HUNGRY_COLOR if waiting else SOCKET_COLOR, false, 2.0)
		if i < runes.size():
			_draw_rune(runes[i], rect, _colors.get(i, IDLE_COLOR))


func _draw_rune(rune: StringName, rect: Rect2, color: Color) -> void:
	Glyph.draw(self, Runes.strokes(rune), rect.grow(-6.0), color, 3.0)
	if _show_names:
		draw_string(get_theme_default_font(), rect.position + Vector2(0.0, CELL + 14.0),
				rune, HORIZONTAL_ALIGNMENT_CENTER, CELL, 12, color)


func _socket_rect(index: int) -> Rect2:
	return _cell_rect(index, sockets, size.y - BOTTOM_MARGIN - CELL)


func _palette_rect(index: int) -> Rect2:
	return _cell_rect(index, known.size(), size.y - BOTTOM_MARGIN - CELL * 2.0 - 60.0)


func _cell_rect(index: int, count: int, y: float) -> Rect2:
	var width := count * CELL + (count - 1) * GAP
	var x := (size.x - width) / 2.0 + index * (CELL + GAP)
	return Rect2(x, y, CELL, CELL)
