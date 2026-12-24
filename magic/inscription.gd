extends Node3D
## A spell written on a thing. Add it as a child named "Inscription".
##
## It shows one socket per rune the thing can hold, in this node's XY plane
## facing +Z. The host decides when it fires and passes in whatever set it
## off; that becomes the caster, and the host is the origin.

const Runes := preload("res://magic/runes.gd")
const Spell := preload("res://magic/spell.gd")
const Glyph := preload("res://magic/glyph.gd")

const COOLDOWN := 0.4
const STEP := 0.14  ## Seconds between runes lighting up when it fires.

const SOCKET_COLOR := Color(0.08, 0.08, 0.1)
const IDLE_COLOR := Color(1.0, 0.62, 0.1)
const LIT_COLOR := Color(0.4, 0.9, 1.0)
const FAIL_COLOR := Color(1.0, 0.25, 0.2)

var sockets := 2
var glyph_size := 0.26  ## Width of one rune (m).
var mana := 2  ## Rune evaluations it can pay for each time it fires.
var runes: Array[StringName] = []

var _glyphs: Array[MeshInstance3D] = []
var _ready_at := 0.0
var _playing := 0


func _ready() -> void:
	var pitch := glyph_size * 1.25
	for i in sockets:
		var x := (i - (sockets - 1) / 2.0) * pitch
		var socket := _flat_mesh(SOCKET_COLOR)
		socket.mesh = Glyph.mesh(Runes.SOCKET_STROKES, glyph_size * 1.15, glyph_size * 0.05)
		socket.position = Vector3(x, 0.0, 0.005)
		add_child(socket)

		var glyph := _flat_mesh(IDLE_COLOR)
		glyph.position = Vector3(x, 0.0, 0.01)
		add_child(glyph)
		_glyphs.append(glyph)
	_redraw()


## Writes a spell here. Returns false, and changes nothing, if it does not fit.
func inscribe(spell: Array[StringName]) -> bool:
	if spell.size() > sockets:
		_flash_all(FAIL_COLOR)
		return false
	runes = spell.duplicate()
	_redraw()
	_flash_all(LIT_COLOR)
	return true


## Runs the spell with the host as origin and [param caster] as its cause.
func fire(caster: Node3D) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if runes.is_empty() or now < _ready_at:
		return
	_ready_at = now + COOLDOWN
	_play(Spell.cast(runes, caster, get_parent() as Node3D, mana))


func _redraw() -> void:
	for i in sockets:
		_glyphs[i].mesh = (Glyph.mesh(Runes.strokes(runes[i]), glyph_size, glyph_size * 0.11)
				if i < runes.size() else null)
		_set_color(i, IDLE_COLOR)


## Lights the runes in the order they were evaluated, then the one that failed.
func _play(result: Spell.Result) -> void:
	_playing += 1
	var ticket := _playing
	for i in sockets:
		_set_color(i, IDLE_COLOR)
	for step in result.trace.size():
		_set_color(result.trace[step], LIT_COLOR)
		Spell.show(result, step)
		await get_tree().create_timer(STEP).timeout
		if ticket != _playing:
			return
	if not result.ok():
		_set_color(result.failed_at, FAIL_COLOR)
	await get_tree().create_timer(STEP * 3.0).timeout
	if ticket != _playing:
		return
	for i in sockets:
		_set_color(i, IDLE_COLOR)


func _flash_all(color: Color) -> void:
	_playing += 1
	var ticket := _playing
	for i in sockets:
		_set_color(i, color)
	await get_tree().create_timer(STEP * 2.0).timeout
	if ticket != _playing:
		return
	for i in sockets:
		_set_color(i, IDLE_COLOR)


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
