extends Control
## The player's spell slate: a row of sockets holding the spell they will cast
## or inscribe, always visible at the bottom of the screen.
##
## Opening it (Tab) frees the mouse and shows the spellbook: the runes they
## have named so far, to click into the sockets. The book starts empty. A rune
## only appears once its name has been typed in, so knowing a name is the key
## to it, and a returning player can fill the book straight away.
##
## F1 fills the book, as a development aid.

const Runes := preload("res://magic/runes.gd")
const Spell := preload("res://magic/spell.gd")
const Glyph := preload("res://magic/glyph.gd")

const CELL := 56.0
const GAP := 10.0
const BOTTOM_MARGIN := 36.0
const ENTRY_SIZE := Vector2(260.0, 40.0)
const STEP := 0.14  ## Seconds between runes lighting up after a cast.

const SOCKET_COLOR := Color(1.0, 1.0, 1.0, 0.25)
const HUNGRY_COLOR := Color(1.0, 0.7, 0.2)
const IDLE_COLOR := Color(0.95, 0.9, 0.7)
const LIT_COLOR := Color(0.4, 0.9, 1.0)
const FAIL_COLOR := Color(1.0, 0.25, 0.2)

var sockets := 4
var runes: Array[StringName] = []
var known: Array[StringName] = []  ## Runes in the spellbook, in the order they were named.

var _open := false
var _entry: LineEdit  ## Where rune names are typed.
var _fresh := &""     ## The rune that was just named, shown lit for a moment.
var _edge := 0.0      ## Strength of the screen-edge glow, 0 to 1.
var _colors := {}  ## Socket index -> Color, while a cast is being played back.
var _playing := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_entry = LineEdit.new()
	_entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entry.max_length = 24
	_entry.context_menu_enabled = false
	_entry.keep_editing_on_text_submit = true  # or every second name is ignored
	_entry.visible = false
	_entry.text_submitted.connect(_on_name_submitted)
	add_child(_entry)
	resized.connect(_place_entry)
	_place_entry()


func is_open() -> bool:
	return _open


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_TAB:
			_set_open(not _open)
			get_viewport().set_input_as_handled()
		KEY_ESCAPE:
			if _open:
				_set_open(false)
				get_viewport().set_input_as_handled()
		KEY_F1:
			for rune in Runes.ALL:
				unlock(Runes.name_of(rune))


## Adds the rune called [param word] to the spellbook. Returns false if there
## is no such rune or it is already there.
func unlock(word: String) -> bool:
	var rune := Runes.named(word)
	if rune == &"" or rune in known:
		return false
	known.append(rune)
	queue_redraw()
	return true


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
	for step in result.trace.size():
		_colors[result.trace[step]] = LIT_COLOR
		Spell.show(result, step)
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


## Glows the edge of the screen: a rune just stood for the player.
func flash_edge() -> void:
	var fade := create_tween()
	fade.tween_method(_set_edge, 1.0, 0.0, 0.45)


func _set_edge(strength: float) -> void:
	_edge = strength
	queue_redraw()


func _on_name_submitted(word: String) -> void:
	_entry.clear()
	var named := unlock(word)
	_fresh = known.back() if named else &""
	# The entry flashes to say whether the name meant anything.
	_entry.modulate = LIT_COLOR if named else FAIL_COLOR
	create_tween().tween_property(_entry, "modulate", Color.WHITE, 0.5)
	queue_redraw()


func _place_entry() -> void:
	_entry.size = ENTRY_SIZE
	_entry.position = Vector2((size.x - ENTRY_SIZE.x) / 2.0,
			_palette_rect(0).position.y - ENTRY_SIZE.y - 28.0)


func _set_open(open: bool) -> void:
	_open = open
	_fresh = &""
	_entry.visible = open
	_entry.clear()
	if open:
		_entry.grab_focus()
	else:
		_entry.release_focus()
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	queue_redraw()


func _draw() -> void:
	if _edge > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-10.0), Color(LIT_COLOR, _edge * 0.8), false, 20.0)
	if _open:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.45))
		for i in known.size():
			var color := LIT_COLOR if known[i] == _fresh else IDLE_COLOR
			var rect := _palette_rect(i)
			_draw_rune(known[i], rect, color)
			draw_string(get_theme_default_font(), rect.position + Vector2(-GAP / 2.0, CELL + 14.0),
					Runes.name_of(known[i]), HORIZONTAL_ALIGNMENT_CENTER, CELL + GAP, 12, color)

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


func _socket_rect(index: int) -> Rect2:
	return _cell_rect(index, sockets, size.y - BOTTOM_MARGIN - CELL)


func _palette_rect(index: int) -> Rect2:
	return _cell_rect(index, known.size(), size.y - BOTTOM_MARGIN - CELL * 2.0 - 60.0)


func _cell_rect(index: int, count: int, y: float) -> Rect2:
	var width := count * CELL + (count - 1) * GAP
	var x := (size.x - width) / 2.0 + index * (CELL + GAP)
	return Rect2(x, y, CELL, CELL)
