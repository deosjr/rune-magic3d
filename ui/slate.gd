extends Control
## The player's spellbook, and the spell they have ready, which is always
## drawn at the bottom of the screen.
##
## The book (Tab) has two pages. The Spells page holds eight spells, each a
## line of text: rune names with spaces between them. Keys 1 to 8 choose
## the one that is cast and written while playing. Before each line are the
## four rings as that spell sets them: a click on one holds its finger out
## or curls it for that spell. Readying a spell sets the fingers so. Beside each line the book draws
## the runes it recognised. A word that is not the name of a rune in the book
## is marked, and so is any rune past the cap; a spell with a mark on it
## cannot be cast.
##
## The book starts out knowing no runes. A rune is added by typing its true
## name into the naming field, so knowing that name is the key to it, and a
## returning player can fill the book straight away.
##
## The Runes page lists the runes in the book, each with the name the player
## gives it. That name starts as the true name and can be changed to any
## single word no other rune goes by. Spells are written, and said aloud,
## with the given names; spells already written follow a rename.
##
## Each spell also has a chant: its runes' names, in order, for the voice to
## say one at a time as it is cast. The chant is worked out when the spell
## is written, not when it is cast, and that is also when the voice learns
## how long each name takes to say.
##
## A spell written in the world can be read: it is laid out large, the runes
## in the book with the names the player gives them, marks in the colour of
## what they stand for. Any key or click
## puts it away.
##
## The book may have to be found first. Until it is, there is no book to
## open, no ready spell, and nothing to cast.
##
## A third page, Notes, appears once there is something to put on it: what
## you copied out of a book you read somewhere. Each note is a rune with a
## line about it, or a line by itself.
##
## Up and Down move between the lines of the book and turn the page at its
## end; the page headings can be clicked too. As development aids, F1 fills
## the book and F2 switches to the machine's next voice.

const Runes := preload("res://magic/runes.gd")
const Glyph := preload("res://magic/glyph.gd")
const Voice := preload("res://magic/voice.gd")
const Things := preload("res://magic/things.gd")

enum Page { SPELLS, RUNES, NOTES }

const SLOTS := 8
const SLOT_KEYS := "12345678"  ## The key that readies each spell.
const CAP := 12  ## Most runes one spell can hold, unless a book is given more room: enough for a short loop.
const NAME_LENGTH := 12  ## Most letters a given name can have.

const CELL := 48.0         ## A rune of the ready spell.
const GAP := 8.0
const SMALL := 34.0        ## A rune beside a line in the book.
const SMALL_GAP := 6.0
const BOTTOM_MARGIN := 40.0
const HEADING_TOP := 36.0  # below the hint bar
const HEADING_SIZE := Vector2(110.0, 30.0)
const BOOK_TOP := 80.0
const ENTRY_SIZE := Vector2(260.0, 36.0)
const FIELD_SIZE := Vector2(430.0, 36.0)  # wide enough to show a full spell
const NAME_SIZE := Vector2(170.0, 36.0)
const NUMBER_WIDTH := 30.0
const ROW_PITCH := 46.0
const NAME_PITCH := 38.0
const NAME_COLUMN := 376.0  ## How wide a column of the Runes page is: a rune, the name it goes by, its true name and how it is heard.
const KNOWN_ROW := 54.0     ## How high a row of the runes shown above the spells is, names and all.
const READ_CELL := 62.0    ## A rune of a spell being read.
const READ_ACROSS := 8     ## Runes per row of it.
const LINE_BREAK := &"\n"  ## In what is being read: the next inscription starts here.
const FLASH_TIME := 0.4
const HEARD_TIME := 6.0  ## How long a spell you said stays up as it was heard (s).
const HEARD_ABOVE := 112.0  ## How far above the ready spell it is shown.
const NOTE_WIDTH := 720.0  ## How wide the Notes page is written.
const TOLD_TIME := 6.0     ## How long a line telling you something stays up (s).

const IDLE_COLOR := Color(0.95, 0.9, 0.7)
const DIM_COLOR := Color(0.95, 0.9, 0.7, 0.35)
const LIT_COLOR := Color(0.4, 0.9, 1.0)
const FAIL_COLOR := Color(1.0, 0.25, 0.2)
const NOTHING_COLOR := Color(0.7, 0.7, 0.75)  ## A spell that went through and did nothing.
const GEM_COLOR := Color(0.55, 0.85, 1.0)
const RING_PITCH := 26.0  ## From one ring to the next in the row that shows them.
const RING_SIZE := 7.0    ## Half the width of a ring's gem as drawn.
const PRESET_PITCH := 22.0  ## From one ring to the next before a line of the book.

var reserve: Node3D                ## The player's rings, shown as a row of gems with no numbers.
var hearing: Node                  ## What hears spells said out loud, if anything does: see magic/hearing.gd.
var known: Array[StringName] = []  ## Runes in the book, in the order they were named.
var names := {}                    ## Rune -> the name the player gives it.
var active := 0                    ## The slot that is ready, 0 to SLOTS - 1.
var presets: Array[int] = []       ## Per slot, the fingers that spell holds out, as the number they count.
var edge := Color.TRANSPARENT       ## An edge drawn round what is written over the world, for a world too bright to read it against. None, if clear.
var has_book := true               ## Whether you have the spellbook. Without it there is nothing to open or to cast.
var cap := CAP  ## Most runes one of this book's spells can hold. A book with more room than CAP has narrower lines to write in, so the runes still fit beside them.
var retired: Array[StringName] = []  ## Runes this book does not take: their names are no longer runes here.
var notes: Array = []              ## What you have copied into the book: each a rune (or &"") and a line of text.

var _open := false
var _page := Page.SPELLS
var _entry: LineEdit              ## Where true names are typed to add runes.
var _fields: Array[LineEdit] = []  ## One line of text per slot.
var _name_fields: Array[LineEdit] = []  ## One per known rune: its given name.
## Per slot, one entry per word: the rune it names, or &"" if it is marked.
var _cells: Array[Array] = []
var _chants: Array[String] = []  ## Per slot, what is said when it is cast.
var _reading: Array[StringName] = []  ## The written spell being read, if any.
var _fresh := &""          ## The rune that was just named, shown lit for a moment.
var _edge := 0.0           ## Strength of the screen-edge glow, 0 to 1.
var _cast_color := IDLE_COLOR  ## Colour of the ready spell; changes briefly after a cast.
var _saying := -1          ## Which rune of the ready spell is being said; -1 when none is.
var _rings := ""           ## What the rings looked like when last drawn.
var _casts := 0
var _heard: Array[StringName] = []  ## A spell said out loud, as heard: the runes, &"" for a sound that was none.
var _heard_as := PackedStringArray()  ## Under each, the word it was heard as and how sure, once that is known.
var _heard_color := IDLE_COLOR
var _heard_note := ""  ## What is said beside it: that it is listening, or why it cannot.
var _hears := 0
var _told := ""  ## A line telling you what just happened, shown for a moment.
var _tells := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	_entry = _line("name a rune", 24)
	_entry.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_entry.text_submitted.connect(_on_name_submitted)
	for slot in SLOTS:
		var field := _line("", 80)
		field.text_changed.connect(_on_spell_changed.bind(slot))
		_fields.append(field)
		_cells.append([])
		_chants.append("")
		presets.append(1)  # the index finger alone
	resized.connect(_place)
	_place()


## Whether the player's attention is on the book, or on a spell being read.
func is_open() -> bool:
	return _open or not _reading.is_empty()


## Shows a line of text for a moment: what you found, or why something did
## not happen.
func tell(text: String) -> void:
	_told = text
	_tells += 1
	var ticket := _tells
	queue_redraw()
	if not is_inside_tree():
		return
	await get_tree().create_timer(TOLD_TIME, false, true).timeout
	if ticket == _tells:
		_told = ""
		queue_redraw()


## Takes up the spellbook.
func find_book() -> void:
	has_book = true
	tell("A spellbook. Tab opens it.")


## Copies [param lines] into the book, as notes, and opens it there. Each is
## a rune (or &"") and a line of text. Returns false, and copies nothing,
## if there is no book to copy into.
func take_notes(lines: Array) -> bool:
	if not has_book:
		tell("You have nothing to copy this into.")
		return false
	if notes != lines:
		notes = lines.duplicate()  # what was copied before makes room: the page holds the last thing read
		tell("Copied into your spellbook, in a hurry.")
	_set_open(true)
	_turn_to(Page.NOTES)
	get_viewport().gui_release_focus()
	return true


## The pages the book has: Notes only once there are some.
func pages() -> Array[Page]:
	var all: Array[Page] = [Page.SPELLS, Page.RUNES]
	if not notes.is_empty():
		all.append(Page.NOTES)
	return all


## Lays a written spell out to be read.
func read(runes: Array[StringName]) -> void:
	_reading = runes.duplicate()
	queue_redraw()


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


## What is said aloud when the ready spell is cast. Nothing, if it has a
## mark on it.
func chant() -> String:
	return _chants[active]


## The same, a word for each rune of the ready spell.
func chant_words() -> PackedStringArray:
	return _chants[active].split(" ", false)


## Makes [param slot] the ready spell.
func select(slot: int) -> void:
	active = clampi(slot, 0, SLOTS - 1)
	queue_redraw()


## Sets the fingers as the ready spell has them in the book.
func apply_preset() -> void:
	if is_instance_valid(reserve):
		reserve.count(presets[active])


## Sets which fingers a spell holds out, as the number they count. If that
## spell is the ready one, the fingers follow at once.
func set_preset(slot: int, fingers: int) -> void:
	presets[slot] = fingers
	if slot == active:
		apply_preset()
	queue_redraw()


## Replaces the text of a slot, as if it had been typed.
func write(slot: int, text: String) -> void:
	_fields[slot].text = text
	_read(slot)


## The text of a slot as it stands.
func text_of(slot: int) -> String:
	return _fields[slot].text


## Adds the rune whose true name is [param word] to the book. Returns false
## if there is no such rune or it is already there.
func unlock(word: String) -> bool:
	var rune := Runes.named(word)
	if rune == &"" or rune in known or rune in retired:
		return false
	known.append(rune)
	names[rune] = Runes.name_of(rune)

	var field := _line("", NAME_LENGTH)
	field.text = names[rune]
	field.text_submitted.connect(_on_rename_submitted.bind(rune))
	field.focus_exited.connect(_on_rename_left.bind(rune))
	_name_fields.append(field)
	_place()
	_show_page()

	for slot in SLOTS:
		_read(slot)  # a word that was marked may be a rune now
	return true


## The name the player gives a rune in the book.
func name_of(rune: StringName) -> String:
	return names[rune]


## Gives a rune in the book a new name. It has to be a single word that no
## other rune goes by, as its given or its true name. Spells already written
## are reworded to match. Returns false, and changes nothing, otherwise.
func rename(rune: StringName, word: String) -> bool:
	var given := word.strip_edges()
	if not rune in known or given.is_empty() or given.split(" ", false).size() != 1:
		return false
	for other in Runes.ALL:
		if other == rune:
			continue
		if _same(given, Runes.name_of(other)) or (other in known and _same(given, names[other])):
			return false

	var old: String = names[rune]
	names[rune] = given
	_name_fields[known.find(rune)].text = given
	for slot in SLOTS:
		var words := _fields[slot].text.split(" ", false)
		for i in words.size():
			if _same(words[i], old):
				words[i] = given
		_fields[slot].text = " ".join(words)
		_read(slot)
	return true


## Shows how far the ready spell has been said: the runes said are lit, the
## one being said is white, the rest are dim. -1 when it is over.
func show_saying(index: int) -> void:
	_saying = index
	queue_redraw()


func _process(_delta: float) -> void:
	Voice.tick(_saying >= 0)
	if is_instance_valid(hearing) and hearing.busy() and _heard_note == "listening":
		var made_out: Array[StringName] = hearing.so_far()
		if made_out != _heard:
			_heard = made_out
			queue_redraw()
	if is_instance_valid(reserve):
		var look := ""
		for ring: int in reserve.COUNT:
			look += "%d%d%d" % [int(reserve.owned[ring]), int(reserve.out[ring]), roundi(reserve.ring_fullness(ring) * 8.0)]
		if look != _rings:
			_rings = look
			queue_redraw()


## The words that can be said in a spell, each with what it stands for:
## the names you give the runes in the book, and the names the book's
## spells give things with let. A word is left out if the recogniser cannot
## hear it; see Hearing.heard_as.
func vocabulary() -> Dictionary:
	var words := {}
	if not is_instance_valid(hearing):
		return words
	for rune in known:
		for word: String in hearing.heard_as(names[rune]):
			if not words.has(word):
				words[word] = rune
	return words


## Shows that a spell is being listened for. The runes appear as they are
## made out.
func show_listening() -> void:
	_hears += 1
	_heard.clear()
	_heard_as.clear()
	_heard_color = Color.WHITE
	_heard_note = "listening"
	queue_redraw()


## Shows that nothing can be heard, and why.
func show_deaf() -> void:
	_heard.clear()
	_heard_as.clear()
	_heard_color = FAIL_COLOR
	_heard_note = "cannot hear: " + (hearing.why_not if hearing.why_not != "" else "not ready yet")
	queue_redraw()
	_forget_heard(3.0)


## Shows a spell that was said as it was heard, each rune over the word it
## was heard as and how sure the recogniser was (out of 100): lit if
## something came of it, pale if nothing did, red if it fizzled or was not
## cast.
func show_heard(words: Array[Dictionary], ok: bool, acted: bool) -> void:
	_heard.clear()
	_heard_as.clear()
	for word in words:
		_heard.append(word["item"])
		_heard_as.append("%s %d" % [word["word"], roundi(word["conf"] * 100.0)])
	_heard_color = FAIL_COLOR if not ok else (LIT_COLOR if acted else NOTHING_COLOR)
	_heard_note = "nothing heard" if words.is_empty() else ""
	queue_redraw()
	_forget_heard(HEARD_TIME)


func _forget_heard(after: float) -> void:
	_hears += 1
	var ticket := _hears
	await get_tree().create_timer(after).timeout
	if ticket != _hears:
		return
	_heard.clear()
	_heard_as.clear()
	_heard_note = ""
	queue_redraw()


## Lights the ready spell to show that it was cast: lit if something came
## of it, pale if it went through and nothing did, red if it fizzled.
func show_cast(ok: bool, acted := true) -> void:
	_casts += 1
	var ticket := _casts
	_cast_color = FAIL_COLOR if not ok else (LIT_COLOR if acted else NOTHING_COLOR)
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
	if not _reading.is_empty():
		if (event is InputEventKey or event is InputEventMouseButton) and event.pressed:
			_reading.clear()
			queue_redraw()
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.physical_keycode:
		KEY_TAB:
			if has_book:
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
		KEY_F2:
			print("Voice: ", Voice.next_voice())
			Voice.speak(chant())


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	accept_event()  # the book is open: clicks must not reach the world
	if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if _page == Page.SPELLS and is_instance_valid(reserve):
			for slot in SLOTS:
				for ring: int in _shown_rings():
					if _preset_rect(slot, ring).has_point(event.position):
						set_preset(slot, presets[slot] ^ (1 << ring))
		for page in pages():
			if _heading_rect(page).has_point(event.position):
				_turn_to(page)
				if page == Page.NOTES:
					get_viewport().gui_release_focus()
				else:
					_focus(_lines()[1] if _lines().size() > 1 else _entry)


## Works out which runes the words of a slot name. A word that is no rune
## is a mistake.
func _read(slot: int) -> void:
	var words := _fields[slot].text.split(" ", false)
	var cells: Array[StringName] = []
	var spoken := PackedStringArray()
	for word in words:
		var item := _rune_called(word)
		if item != &"":
			spoken.append(names[item])
		if cells.size() >= cap:
			item = &""
		cells.append(item)
	_cells[slot] = cells
	_chants[slot] = "" if &"" in cells else Voice.phrase(spoken)
	Voice.learn(_chants[slot].split(" ", false))
	queue_redraw()


## The rune in the book that the player calls [param word], or &"".
func _rune_called(word: String) -> StringName:
	for rune in known:
		if _same(word, names[rune]):
			return rune
	return &""


func _same(a: String, b: String) -> bool:
	return a.strip_edges().to_lower() == b.strip_edges().to_lower()


## The spell being written becomes the ready one, with its fingers. Moving
## through the lines does not, or reaching the Runes page would change it.
func _on_spell_changed(_text: String, slot: int) -> void:
	if slot != active:
		select(slot)
		apply_preset()
	_read(slot)


func _on_name_submitted(word: String) -> void:
	_entry.clear()
	var named := unlock(word)
	_fresh = known.back() if named else &""
	_flash(_entry, named)  # says whether the name meant anything
	queue_redraw()


func _on_rename_submitted(word: String, rune: StringName) -> void:
	var field := _name_fields[known.find(rune)]
	var renamed := _same(word, names[rune]) or rename(rune, word)
	field.text = names[rune]
	field.caret_column = field.text.length()
	_flash(field, renamed)
	queue_redraw()


## Leaving a name half changed is the same as entering it.
func _on_rename_left(rune: StringName) -> void:
	var field := _name_fields[known.find(rune)]
	if field.text != names[rune]:
		_on_rename_submitted(field.text, rune)


func _flash(line: LineEdit, ok: bool) -> void:
	line.modulate = LIT_COLOR if ok else FAIL_COLOR
	create_tween().tween_property(line, "modulate", Color.WHITE, 0.5)


func _set_edge(strength: float) -> void:
	_edge = strength
	queue_redraw()


func _set_open(open: bool) -> void:
	_open = open
	_fresh = &""
	_entry.clear()
	_turn_to(Page.SPELLS)
	if open:
		# Nothing to write a spell with yet: start in the naming field.
		_focus(_entry if known.is_empty() else _fields[active])
	else:
		get_viewport().gui_release_focus()
	mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if open else Input.MOUSE_MODE_CAPTURED
	queue_redraw()


func _turn_to(page: Page) -> void:
	_page = page
	_show_page()
	queue_redraw()


## Shows the lines of the open page and hides the rest.
func _show_page() -> void:
	_place()  # the line for naming a rune sits lower on the Spells page when the runes above it take several rows
	_entry.visible = _open and _page != Page.NOTES
	for field in _fields:
		field.visible = _open and _page == Page.SPELLS
	for field in _name_fields:
		field.visible = _open and _page == Page.RUNES


## The lines of the open page, top to bottom.
func _lines() -> Array[LineEdit]:
	var lines: Array[LineEdit] = []
	if _page == Page.NOTES:
		return lines  # nothing on it is written in
	lines.append(_entry)
	lines.append_array(_fields if _page == Page.SPELLS else _name_fields)
	return lines


## Moves the keyboard to the next line of the book. Past the last spell it
## turns to the Runes page, and up from the top of that, back again.
func _step_focus(by: int) -> void:
	if _page == Page.NOTES:
		if by < 0:
			_turn_to(Page.RUNES)
			_focus(_lines().back())
		return
	var lines := _lines()
	var at := lines.find(get_viewport().gui_get_focus_owner()) + by
	if at >= lines.size() and _page == Page.SPELLS:
		_turn_to(Page.RUNES)
		_focus(_lines()[mini(1, _name_fields.size())])
	elif at >= lines.size() and _page == Page.RUNES and not notes.is_empty():
		_turn_to(Page.NOTES)
		get_viewport().gui_release_focus()
	elif at < 0 and _page == Page.RUNES:
		_turn_to(Page.SPELLS)
		_focus(_fields.back())
	else:
		_focus(lines[clampi(at, 0, lines.size() - 1)])


func _focus(line: LineEdit) -> void:
	line.grab_focus()
	line.edit()  # focus that arrives while an arrow key is down does not start editing
	line.caret_column = line.text.length()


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
	_entry.position = Vector2((size.x - ENTRY_SIZE.x) / 2.0, BOOK_TOP + SMALL + 34.0 + (_known_drop() if _page == Page.SPELLS else 0.0))
	for slot in SLOTS:
		_fields[slot].size = _field_size()
		_fields[slot].position = _row_origin(slot) + Vector2(NUMBER_WIDTH, 0.0)
	for i in _name_fields.size():
		_name_fields[i].size = NAME_SIZE
		_name_fields[i].position = _name_origin(i) + Vector2(SMALL + 16.0, 0.0)


func _draw() -> void:
	var font := get_theme_default_font()
	if _edge > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-10.0), Color(LIT_COLOR, _edge * 0.8), false, 20.0)

	if _open:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.55))
		for page in pages():
			var rect := _heading_rect(page)
			var color := IDLE_COLOR if page == _page else DIM_COLOR
			draw_string(font, rect.position + Vector2(0.0, 22.0),
					["Spells", "Runes", "Notes"][page],
					HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 18, color)
			if page == _page:
				draw_line(rect.position + Vector2(20.0, rect.size.y),
						rect.end - Vector2(20.0, 0.0), color, 2.0)
		if _page == Page.SPELLS:
			_draw_spells(font)
		elif _page == Page.RUNES:
			_draw_runes(font)
		else:
			_draw_notes(font)

	if not _reading.is_empty():
		_draw_reading(font)
		return

	if _told != "" and not _open:
		if edge.a > 0.0:
			draw_string_outline(font, Vector2(0.0, size.y * 0.66), _told, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, 6, edge)
		draw_string(font, Vector2(0.0, size.y * 0.66), _told, HORIZONTAL_ALIGNMENT_CENTER, size.x, 18, IDLE_COLOR)
	if _open and _page_bottom() > size.y - BOTTOM_MARGIN - CELL - 44.0:
		return  # the open page needs the room: the ready spell is on it anyway
	_draw_rings(Vector2(size.x / 2.0, size.y - BOTTOM_MARGIN - CELL - 26.0))
	if not has_book:
		return  # no spell is ready without a book to keep it in
	_draw_heard(font)

	# The ready spell, and which of the eight it is.
	var shown := mini(_cells[active].size(), cap + 2)
	var cell := minf(CELL, (size.x - 80.0) / maxi(shown, 1) - GAP)  # a long spell is drawn smaller, to fit across
	var width := shown * cell + (shown - 1) * GAP
	var y := size.y - BOTTOM_MARGIN - CELL
	for i in shown:
		var color := _cast_color
		if _saying >= 0:
			if i == _saying:
				color = Color.WHITE
			else:
				color = LIT_COLOR if i < _saying else DIM_COLOR
		_draw_cell(_cells[active][i], Rect2((size.x - width) / 2.0 + i * (cell + GAP), y + (CELL - cell),
				cell, cell), color, 3.0)
	for slot in SLOTS:
		var color := IDLE_COLOR if slot == active else DIM_COLOR
		if edge.a > 0.0:
			draw_string_outline(font, Vector2(size.x / 2.0 + (slot - SLOTS / 2.0) * 24.0, size.y - 14.0),
					SLOT_KEYS[slot], HORIZONTAL_ALIGNMENT_CENTER, 24.0, 14, 5, edge)
		draw_string(font, Vector2(size.x / 2.0 + (slot - SLOTS / 2.0) * 24.0, size.y - 14.0),
				SLOT_KEYS[slot], HORIZONTAL_ALIGNMENT_CENTER, 24.0, 14, color)


## A spell said out loud, as it was heard, above the ready spell: so the
## two can be compared when it is the ready spell you said.
func _draw_heard(font: Font) -> void:
	if _open or (_heard.is_empty() and _heard_note == ""):
		return
	var top := size.y - BOTTOM_MARGIN - CELL - HEARD_ABOVE - CELL
	var count := maxi(_heard.size(), 1)
	var width := count * CELL + (count - 1) * GAP
	var left := (size.x - width) / 2.0
	for i in _heard.size():
		var rect := Rect2(left + i * (CELL + GAP), top, CELL, CELL)
		_draw_cell(_heard[i], rect, _heard_color, 3.0)
		if i < _heard_as.size():
			draw_string(font, rect.position + Vector2(-GAP / 2.0, CELL + 13.0), _heard_as[i],
					HORIZONTAL_ALIGNMENT_CENTER, CELL + GAP, 12, Color(IDLE_COLOR, 0.75))
	if _heard_note != "":
		draw_string(font, Vector2(0.0, top - 8.0), _heard_note, HORIZONTAL_ALIGNMENT_CENTER, size.x, 14,
				_heard_color)


## The rings you have, as a row of gems centred on [param middle], as the
## fingers lie in view. On purpose without numbers, and all one size: a ring is told by
## its colour. One on a finger held out is filled, and as full as it glows;
## one on a curled finger is an outline.
func _draw_rings(middle: Vector2) -> void:
	if not is_instance_valid(reserve):
		return
	var shown := _shown_rings()
	for i in shown.size():
		var ring := shown[i]
		var at := middle + Vector2((i - (shown.size() - 1) / 2.0) * RING_PITCH, 0.0)
		var color: Color = reserve.COLORS[ring]
		_draw_gem(at, RING_SIZE, color.darkened(0.7 * (1.0 - reserve.ring_fullness(ring))), reserve.out[ring])


## A ring's gem: filled, or only its outline.
func _draw_gem(at: Vector2, half: float, color: Color, filled: bool) -> void:
	var cut := PackedVector2Array([at + Vector2(0.0, -half * 1.3), at + Vector2(half, 0.0),
			at + Vector2(0.0, half * 1.3), at + Vector2(-half, 0.0)])
	if filled:
		draw_colored_polygon(cut, color)
	else:
		cut.append(cut[0])
		draw_polyline(cut, Color(color, 0.55), 1.5)


## The Spells page: the runes in the book for reference, then the eight spells,
## each with its setting of the rings before it.
func _draw_spells(font: Font) -> void:
	for i in known.size():
		var color := LIT_COLOR if known[i] == _fresh else IDLE_COLOR
		var rect := _known_rect(i)
		_draw_cell(known[i], rect, color, 2.0)
		draw_string(font, rect.position + Vector2(-SMALL_GAP * 2.0, SMALL + 14.0),
				names[known[i]], HORIZONTAL_ALIGNMENT_CENTER,
				SMALL + SMALL_GAP * 4.0, 12, color)
	for slot in SLOTS:
		var origin := _row_origin(slot)
		if is_instance_valid(reserve):
			for ring: int in _shown_rings():
				_draw_gem(_preset_rect(slot, ring).get_center(), 6.0, reserve.COLORS[ring],
						presets[slot] & (1 << ring) != 0)
		draw_string(font, origin + Vector2(0.0, 25.0), SLOT_KEYS[slot],
				HORIZONTAL_ALIGNMENT_LEFT, -1, 18,
				LIT_COLOR if slot == active else DIM_COLOR)
		var x := origin.x + NUMBER_WIDTH + _field_size().x + 20.0
		for i in mini(_cells[slot].size(), cap + 2):
			_draw_cell(_cells[slot][i], Rect2(x + i * (SMALL + SMALL_GAP), origin.y + 1.0,
					SMALL, SMALL), IDLE_COLOR, 2.0)


## The Runes page: each rune in the book beside the name it goes by, with
## its true name after it.
func _draw_runes(font: Font) -> void:
	for i in known.size():
		var origin := _name_origin(i)
		var color := LIT_COLOR if known[i] == _fresh else IDLE_COLOR
		_draw_cell(known[i], Rect2(origin + Vector2(0.0, 1.0), Vector2(SMALL, SMALL)), color, 2.0)
		var said: bool = is_instance_valid(hearing) and hearing.can_hear()
		draw_string(font, origin + Vector2(SMALL + 16.0 + NAME_SIZE.x + 14.0, 17.0 if said else 24.0),
				Runes.name_of(known[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DIM_COLOR)
		# How the name is listened for when a spell is said out loud.
		if said:
			var words: PackedStringArray = hearing.heard_as(names[known[i]])
			var note := "cannot be said"
			if not words.is_empty():
				note = "" if words == PackedStringArray([names[known[i]].to_lower()]) else "heard as " + " or ".join(words)
			draw_string(font, origin + Vector2(SMALL + 16.0 + NAME_SIZE.x + 14.0, 31.0),
					note, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, FAIL_COLOR if words.is_empty() else DIM_COLOR)


## The Notes page: what was copied into the book, a line to each note. A
## note about a rune has the rune before it and its true name, lit once
## that rune is in the book.
func _draw_notes(font: Font) -> void:
	var x := (size.x - NOTE_WIDTH) / 2.0
	var y := BOOK_TOP + 20.0
	for note: Array in notes:
		var rune: StringName = note[0]
		var text: String = note[1]
		if rune == &"":
			draw_multiline_string(font, Vector2(x, y + 16.0), text, HORIZONTAL_ALIGNMENT_LEFT, NOTE_WIDTH, 15,
					-1, Color(IDLE_COLOR, 0.7))
			y += font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, NOTE_WIDTH, 15).y + 14.0
			continue
		var indent := SMALL + 96.0
		var color := LIT_COLOR if rune in known else IDLE_COLOR
		_draw_cell(rune, Rect2(x, y, SMALL, SMALL), color, 2.0)
		draw_string(font, Vector2(x + SMALL + 14.0, y + 23.0), Runes.name_of(rune), HORIZONTAL_ALIGNMENT_LEFT,
				-1, 18, color)
		draw_multiline_string(font, Vector2(x + indent, y + 22.0), text, HORIZONTAL_ALIGNMENT_LEFT,
				NOTE_WIDTH - indent, 15, -1, IDLE_COLOR)
		y += maxf(SMALL, font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, NOTE_WIDTH - indent,
				15).y) + 14.0


## A written spell, large. Runes in the book have their given names under
## them; the rest are bare. Marks take the colour of what they stand for.
func _draw_reading(font: Font) -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.0, 0.0, 0.7))
	# Lay it out first: a new row after eight runes, and for each inscription.
	var places: Array[Vector2i] = []
	var spot := Vector2i.ZERO
	var across := 1
	for item in _reading:
		if item == LINE_BREAK or spot.x == READ_ACROSS:
			spot = Vector2i(0, spot.y + (2 if item == LINE_BREAK else 1))
		places.append(spot)
		if item != LINE_BREAK:
			spot.x += 1
			across = maxi(across, spot.x)
	var pitch := Vector2(READ_CELL + 22.0, READ_CELL + 40.0)
	var corner := (size - Vector2(across * pitch.x, (spot.y + 1) * pitch.y * 0.75)) / 2.0
	for i in _reading.size():
		var item := _reading[i]
		if item == LINE_BREAK:
			continue
		var at := corner + Vector2(places[i].x, places[i].y * 0.75) * pitch
		var color := IDLE_COLOR
		if Runes.is_mark(item):
			color = Things.color_of(Runes.marked(item))
		_draw_cell(item, Rect2(at + Vector2(11.0, 0.0), Vector2(READ_CELL, READ_CELL)), color, 3.0)
		var word := ""
		if item in known:
			word = names[item]
		draw_string(font, at + Vector2(0.0, READ_CELL + 18.0), word,
				HORIZONTAL_ALIGNMENT_CENTER, pitch.x, 14, DIM_COLOR)


## Draws a rune, or the mark that stands for a word the book cannot read.
func _draw_cell(rune: StringName, rect: Rect2, color: Color, width: float) -> void:
	if rune == &"":
		var box := rect.grow(-5.0)
		draw_rect(box, FAIL_COLOR, false, 2.0)
		draw_line(box.position, box.end, FAIL_COLOR, 2.0)
	else:
		Glyph.draw(self, Runes.strokes(rune), rect.grow(-5.0), color, width)


func _heading_rect(page: Page) -> Rect2:
	# The first two are centred; Notes comes after them, clear of the line of keys.
	var x := size.x / 2.0 + (page - 1.0) * HEADING_SIZE.x
	return Rect2(Vector2(x, HEADING_TOP), HEADING_SIZE)


## The rings you have, in the order they lie in view from left to right:
## the left hand's from its little finger in, then the right hand's from
## its index finger out.
func _shown_rings() -> Array[int]:
	var shown: Array[int] = []
	if not is_instance_valid(reserve):
		return shown
	var right_handed: bool = reserve.get_parent().right_handed
	var left: Array[int] = []
	var right: Array[int] = []
	for finger: int in reserve.HAND:
		var on_right: int = finger if right_handed else reserve.HAND + finger
		var on_left: int = reserve.HAND + finger if right_handed else finger
		if reserve.owned[on_right]:
			right.append(on_right)
		if reserve.owned[on_left]:
			left.push_front(on_left)
	shown.append_array(left)
	shown.append_array(right)
	return shown


## Where, before a line of the book, the ring for one finger is drawn and
## can be clicked.
func _preset_rect(slot: int, ring: int) -> Rect2:
	var origin := _row_origin(slot)
	var shown := _shown_rings()
	return Rect2(origin.x - 14.0 - (shown.size() - shown.find(ring)) * PRESET_PITCH, origin.y + 6.0,
			PRESET_PITCH, 24.0)


func _row_origin(slot: int) -> Vector2:
	var width := NUMBER_WIDTH + _field_size().x + 20.0 + cap * (SMALL + SMALL_GAP)
	return Vector2((size.x - width) / 2.0, BOOK_TOP + SMALL + 100.0 + _known_drop() + slot * ROW_PITCH)


## How big the line a spell is written in is: narrower in a book whose
## spells are long, so that the runes drawn after it still fit on the page.
func _field_size() -> Vector2:
	return FIELD_SIZE if cap <= CAP else Vector2(maxf(240.0, FIELD_SIZE.x - (cap - CAP) * (SMALL + SMALL_GAP) + 130.0), FIELD_SIZE.y)


## Where the row of the [param index]th rune starts on the Runes page. The
## runes go down the page in as many columns as it takes.
func _name_origin(index: int) -> Vector2:
	var top := BOOK_TOP + SMALL + 90.0
	var down := maxi(1, int((size.y - top - 12.0) / NAME_PITCH))
	var columns := ceili(maxi(known.size(), 1) / float(down))
	var left := (size.x - columns * NAME_COLUMN) / 2.0 + 30.0
	return Vector2(left + floori(index / float(down)) * NAME_COLUMN, top + (index % down) * NAME_PITCH)


## How many of the book's runes fit side by side above the spells.
func _known_across() -> int:
	return maxi(1, int((size.x - 24.0) / (SMALL + SMALL_GAP * 5.0)))


## How much lower the spells start because those runes take more than one
## row.
func _known_drop() -> float:
	return maxi(0, ceili(known.size() / float(_known_across())) - 1) * KNOWN_ROW


func _known_rect(index: int) -> Rect2:
	var pitch := SMALL + SMALL_GAP * 5.0
	var across := _known_across()
	var row := floori(index / float(across))
	var width := mini(across, known.size() - row * across) * pitch
	return Rect2((size.x - width) / 2.0 + (index % across) * pitch + SMALL_GAP * 2.5, BOOK_TOP + row * KNOWN_ROW, SMALL, SMALL)


## How far down the open page reaches.
func _page_bottom() -> float:
	if _page == Page.SPELLS:
		return _row_origin(SLOTS - 1).y + FIELD_SIZE.y
	if _page == Page.RUNES and not known.is_empty():
		var lowest := 0.0
		for i in known.size():
			lowest = maxf(lowest, _name_origin(i).y)
		return lowest + NAME_SIZE.y
	return 0.0
