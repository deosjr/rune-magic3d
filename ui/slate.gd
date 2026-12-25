extends Control
## The player's spellbook, and the spell they have ready, which is always
## drawn at the bottom of the screen.
##
## The book (Tab) holds five spells, each a line of text: rune names with
## spaces between them. Keys 1-5 choose the one that is cast and written
## while playing. Beside each line the book draws the runes it recognised. A
## word that is not the name of a rune in the book is marked, and so is any
## rune past the cap; a spell with a mark on it cannot be cast.
##
## The book starts out knowing no runes. A rune is added by typing its name
## into the naming field, so knowing a name is the key to it, and a returning
## player can fill the book straight away.
##
## Up and Down move between the lines of the book. F1 fills the book, as a
## development aid.

const Runes := preload("res://magic/runes.gd")
const Glyph := preload("res://magic/glyph.gd")

const SLOTS := 5
const CAP := 8  ## Most runes one spell can hold.

const CELL := 48.0         ## A rune of the ready spell.
const GAP := 8.0
const SMALL := 34.0        ## A rune beside a line in the book.
const SMALL_GAP := 6.0
const BOTTOM_MARGIN := 40.0
const BOOK_TOP := 60.0
const ENTRY_SIZE := Vector2(260.0, 36.0)
const FIELD_SIZE := Vector2(330.0, 36.0)
const NUMBER_WIDTH := 30.0
const ROW_PITCH := 50.0
const FLASH_TIME := 0.4

const IDLE_COLOR := Color(0.95, 0.9, 0.7)
const DIM_COLOR := Color(0.95, 0.9, 0.7, 0.35)
const LIT_COLOR := Color(0.4, 0.9, 1.0)
const FAIL_COLOR := Color(1.0, 0.25, 0.2)

var known: Array[StringName] = []  ## Runes in the book, in the order they were named.
var active := 0                    ## The slot that is ready, 0 to SLOTS - 1.

var _open := false
var _entry: LineEdit              ## Where rune names are typed to add them.
var _fields: Array[LineEdit] = []  ## One line of text per slot.
## Per slot, one entry per word: the rune it names, or &"" if it is marked.
var _cells: Array[Array] = []
var _fresh := &""          ## The rune that was just named, shown lit for a moment.
var _edge := 0.0           ## Strength of the screen-edge glow, 0 to 1.
var _cast_color := IDLE_COLOR  ## Colour of the ready spell; changes briefly after a cast.
var _casts := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_entry = _line("name a rune", 24)
	_entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entry.text_submitted.connect(_on_name_submitted)
	for slot in SLOTS:
		var field := _line("", 80)
		field.text_changed.connect(_on_spell_changed.bind(slot))
		field.focus_entered.connect(select.bind(slot))
		_fields.append(field)
		_cells.append([])
	resized.connect(_place)
	_place()


func is_open() -> bool:
	return _open


## The runes of the ready spell, marked words left out.
func spell() -> Array[StringName]:
	var runes: Array[StringName] = []
	for rune: StringName in _cells[active]:
		if rune != &"":
			runes.append(rune)
	return runes


## Whether the ready spell has a mark on it and so cannot be cast.
func misspelled() -> bool:
	return &"" in _cells[active]


## Makes [param slot] the ready spell.
func select(slot: int) -> void:
	active = clampi(slot, 0, SLOTS - 1)
	queue_redraw()


## Replaces the text of a slot, as if it had been typed.
func write(slot: int, text: String) -> void:
	_fields[slot].text = text
	_read(slot)


## Adds the rune called [param word] to the book. Returns false if there is
## no such rune or it is already there.
func unlock(word: String) -> bool:
	var rune := Runes.named(word)
	if rune == &"" or rune in known:
		return false
	known.append(rune)
	for slot in SLOTS:
		_read(slot)  # a word that was marked may be a rune now
	return true


## Lights the ready spell to show that it was cast, and whether it fizzled.
func show_cast(ok: bool) -> void:
	_casts += 1
	var ticket := _casts
	_cast_color = LIT_COLOR if ok else FAIL_COLOR
	queue_redraw()
	await get_tree().create_timer(FLASH_TIME).timeout
	if ticket != _casts:
		return
	_cast_color = IDLE_COLOR
	queue_redraw()


## Glows the edge of the screen: a rune just stood for the player.
func flash_edge() -> void:
	var fade := create_tween()
	fade.tween_method(_set_edge, 1.0, 0.0, 0.45)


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
		KEY_UP, KEY_DOWN:
			if _open:
				_step_focus(1 if event.physical_keycode == KEY_DOWN else -1)
				get_viewport().set_input_as_handled()
		KEY_F1:
			for rune in Runes.ALL:
				unlock(Runes.name_of(rune))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		accept_event()  # the book is open: clicks must not reach the world


## Works out which runes the words of a slot name.
func _read(slot: int) -> void:
	var cells: Array[StringName] = []
	for word in _fields[slot].text.split(" ", false):
		var rune := Runes.named(word)
		if not rune in known or cells.size() >= CAP:
			rune = &""
		cells.append(rune)
	_cells[slot] = cells
	queue_redraw()


func _on_spell_changed(_text: String, slot: int) -> void:
	_read(slot)


func _on_name_submitted(word: String) -> void:
	_entry.clear()
	var named := unlock(word)
	_fresh = known.back() if named else &""
	# The field flashes to say whether the name meant anything.
	_entry.modulate = LIT_COLOR if named else FAIL_COLOR
	create_tween().tween_property(_entry, "modulate", Color.WHITE, 0.5)
	queue_redraw()


func _set_edge(strength: float) -> void:
	_edge = strength
	queue_redraw()


func _set_open(open: bool) -> void:
	_open = open
	_fresh = &""
	_entry.clear()
	_entry.visible = open
	for field in _fields:
		field.visible = open
	if open:
		# Nothing to write a spell with yet: start in the naming field.
		var first := _entry if known.is_empty() else _fields[active]
		first.grab_focus()
		first.edit()
		first.caret_column = first.text.length()
	else:
		get_viewport().gui_release_focus()
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	queue_redraw()


## Moves the keyboard to the next line of the book: the naming field, then
## the five spells.
func _step_focus(by: int) -> void:
	var lines: Array[LineEdit] = [_entry]
	lines.append_array(_fields)
	var at := lines.find(get_viewport().gui_get_focus_owner())
	var next := lines[clampi(at + by, 0, lines.size() - 1)]
	next.grab_focus()
	next.edit()  # focus that arrives while an arrow key is down does not start editing
	next.caret_column = next.text.length()


func _line(placeholder: String, max_length: int) -> LineEdit:
	var line := LineEdit.new()
	line.placeholder_text = placeholder
	line.max_length = max_length
	line.context_menu_enabled = false
	line.keep_editing_on_text_submit = true  # or it stops taking keys after Enter
	line.visible = false
	add_child(line)
	return line


func _place() -> void:
	_entry.size = ENTRY_SIZE
	_entry.position = Vector2((size.x - ENTRY_SIZE.x) / 2.0, BOOK_TOP + SMALL + 34.0)
	for slot in SLOTS:
		_fields[slot].size = FIELD_SIZE
		_fields[slot].position = _row_origin(slot) + Vector2(NUMBER_WIDTH, 0.0)


func _draw() -> void:
	var font := get_theme_default_font()
	if _edge > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-10.0), Color(LIT_COLOR, _edge * 0.8), false, 20.0)

	if _open:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.55))
		for i in known.size():
			var color := LIT_COLOR if known[i] == _fresh else IDLE_COLOR
			var rect := _known_rect(i)
			_draw_cell(known[i], rect, color, 2.0)
			draw_string(font, rect.position + Vector2(-SMALL_GAP, SMALL + 14.0),
					Runes.name_of(known[i]), HORIZONTAL_ALIGNMENT_CENTER,
					SMALL + SMALL_GAP * 2.0, 12, color)
		for slot in SLOTS:
			var origin := _row_origin(slot)
			draw_string(font, origin + Vector2(0.0, 25.0), str(slot + 1),
					HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
					LIT_COLOR if slot == active else DIM_COLOR)
			var x := origin.x + NUMBER_WIDTH + FIELD_SIZE.x + 20.0
			for i in mini(_cells[slot].size(), CAP + 2):
				_draw_cell(_cells[slot][i], Rect2(x + i * (SMALL + SMALL_GAP), origin.y + 1.0,
						SMALL, SMALL), IDLE_COLOR, 2.0)

	# The ready spell, and which of the five it is.
	var shown := mini(_cells[active].size(), CAP + 2)
	var width := shown * CELL + (shown - 1) * GAP
	var y := size.y - BOTTOM_MARGIN - CELL
	for i in shown:
		_draw_cell(_cells[active][i], Rect2((size.x - width) / 2.0 + i * (CELL + GAP), y,
				CELL, CELL), _cast_color, 3.0)
	for slot in SLOTS:
		var color := IDLE_COLOR if slot == active else DIM_COLOR
		draw_string(font, Vector2(size.x / 2.0 + (slot - SLOTS / 2.0) * 24.0, size.y - 14.0),
				str(slot + 1), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 14, color)


## Draws a rune, or the mark that stands for a word the book cannot read.
func _draw_cell(rune: StringName, rect: Rect2, color: Color, width: float) -> void:
	if rune == &"":
		var box := rect.grow(-5.0)
		draw_rect(box, FAIL_COLOR, false, 2.0)
		draw_line(box.position, box.end, FAIL_COLOR, 2.0)
	else:
		Glyph.draw(self, Runes.strokes(rune), rect.grow(-5.0), color, width)


func _row_origin(slot: int) -> Vector2:
	var width := NUMBER_WIDTH + FIELD_SIZE.x + 20.0 + CAP * (SMALL + SMALL_GAP)
	return Vector2((size.x - width) / 2.0, BOOK_TOP + SMALL + 100.0 + slot * ROW_PITCH)


func _known_rect(index: int) -> Rect2:
	var pitch := SMALL + SMALL_GAP * 3.0
	var width := known.size() * pitch
	return Rect2((size.x - width) / 2.0 + index * pitch + SMALL_GAP * 1.5, BOOK_TOP, SMALL, SMALL)
