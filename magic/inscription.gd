extends Node3D
## A spell written on a thing. Add it as a child named "Inscription".
##
## It shows one socket per rune the thing can hold, in this node's XY plane
## facing +Z, in rows of [member columns] if that is set. A sealed one is
## carved in for good: no sockets, no rewriting. A mark is drawn in the
## colour of the thing it stands for. It brightens while something that
## shows what it indicates, such as the player's aim, rests on it.

const Runes := preload("res://magic/runes.gd")
const Spell := preload("res://magic/spell.gd")
const Glyph := preload("res://magic/glyph.gd")
const Things := preload("res://magic/things.gd")

const COOLDOWN := 24  ## Physics frames before it can be fired again: game time, not the clock on the wall.
const FLASH_TIME := 0.4  ## How long it stays lit after being written or cast (s).

const SOCKET_COLOR := Color(0.08, 0.08, 0.1)
const AIMED_SOCKET_COLOR := Color(0.85, 0.8, 0.65)
const AIMED_LIGHTEN := 0.55
const MARGIN := 0.03  ## How far past its runes it still counts as aimed at (m).
const IDLE_COLOR := Color(1.0, 0.62, 0.1)
const LIT_COLOR := Color(0.4, 0.9, 1.0)
const FAIL_COLOR := Color(1.0, 0.25, 0.2)

var sockets := 2
var columns := 0  ## Runes per row; 0 for a single row.
var glyph_size := 0.26  ## Width of one rune (m).
var runes: Array[StringName] = []
var sealed := false
var mark_color := IDLE_COLOR  ## The colour a mark that stands for this slot is drawn in.
var kind := &"inscription"    ## What sort of slot it is, for "all like this one". A carved trigger line is its own sort.

var _sockets: Array[MeshInstance3D] = []
var _half := Vector2.ZERO  ## Half its width and height (m).
var _aimed := false
var _glyphs: Array[MeshInstance3D] = []
var _ready_at := 0
var _playing := 0


func _ready() -> void:
	var pitch := glyph_size * 1.25
	var across := columns if columns > 0 else sockets
	var down := ceili(sockets / float(across))
	_half = Vector2(mini(across, sockets) * pitch, down * pitch * 1.15) / 2.0 + Vector2(MARGIN, MARGIN)
	for i in sockets:
		var x := (i % across - (mini(across, sockets) - 1) / 2.0) * pitch
		var y := ((down - 1) / 2.0 - i / across) * pitch * 1.15
		if not sealed:
			var socket := _flat_mesh(SOCKET_COLOR)
			socket.mesh = Glyph.mesh(Runes.SOCKET_STROKES, glyph_size * 1.15, glyph_size * 0.05)
			socket.position = Vector3(x, y, 0.005)
			add_child(socket)
			_sockets.append(socket)

		var glyph := _flat_mesh(IDLE_COLOR)
		glyph.position = Vector3(x, y, 0.01)
		add_child(glyph)
		_glyphs.append(glyph)
	_redraw()


## Writes a spell here. Returns false, and changes nothing, if it does not
## fit or this inscription is sealed.
func inscribe(spell: Array[StringName]) -> bool:
	if sealed or spell.size() > sockets:
		_flash_all(FAIL_COLOR)
		return false
	runes = spell.duplicate()
	_redraw()
	_flash_all(LIT_COLOR)
	return true


## Runs the spell with the host as origin and [param caster] as its cause.
func fire(caster: Node3D) -> void:
	var now := Engine.get_physics_frames()
	if runes.is_empty() or now < _ready_at:
		return
	var result := Spell.cast(runes, caster, get_parent() as Node3D)
	if result.ok():
		_ready_at = now + COOLDOWN  # a fizzle does not tire it
	show_cast(result.ok())


## Lights the whole spell: it was just cast, and either ran or fizzled.
func show_cast(ok: bool) -> void:
	_flash_all(LIT_COLOR if ok else FAIL_COLOR)


func magic_color() -> Color:
	return mark_color


func magic_kind() -> StringName:
	return kind


## How far along the line from [param from] toward [param toward] that line
## passes through the face of this inscription (m), or -1 if it does not, or
## comes at it from behind.
func crossed_at(from: Vector3, toward: Vector3) -> float:
	var start := to_local(from)
	var along := to_local(toward) - start
	if start.z <= 0.0 or along.z >= 0.0:
		return -1.0
	var part := -start.z / along.z
	var at := start + along * part
	if absf(at.x) > _half.x or absf(at.y) > _half.y:
		return -1.0
	return from.distance_to(toward) * part


## Brightens it while it is being aimed at.
func highlight(on: bool) -> void:
	if on == _aimed:
		return
	_aimed = on
	for socket in _sockets:
		(socket.material_override as StandardMaterial3D).albedo_color = (
				AIMED_SOCKET_COLOR if on else SOCKET_COLOR)
	for i in sockets:
		_set_color(i, _idle_color(i))


func _redraw() -> void:
	for i in sockets:
		_glyphs[i].mesh = (Glyph.mesh(Runes.strokes(runes[i]), glyph_size, glyph_size * 0.11)
				if i < runes.size() else null)
		_set_color(i, _idle_color(i))


func _idle_color(index: int) -> Color:
	var color := IDLE_COLOR
	if index < runes.size() and Runes.is_mark(runes[index]):
		color = Things.color_of(Runes.marked(runes[index]))
	return color.lightened(AIMED_LIGHTEN) if _aimed else color


func _flash_all(color: Color) -> void:
	_playing += 1
	var ticket := _playing
	for i in sockets:
		# A mark keeps the colour that says what it stands for, unless the
		# spell failed.
		var marked := i < runes.size() and Runes.is_mark(runes[i])
		_set_color(i, _idle_color(i) if marked and color != FAIL_COLOR else color)
	await get_tree().create_timer(FLASH_TIME).timeout
	if ticket != _playing:
		return
	for i in sockets:
		_set_color(i, _idle_color(i))


func _set_color(index: int, color: Color) -> void:
	(_glyphs[index].material_override as StandardMaterial3D).albedo_color = color


func _flat_mesh(color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = color
	var instance := MeshInstance3D.new()
	instance.material_override = material
	return instance
