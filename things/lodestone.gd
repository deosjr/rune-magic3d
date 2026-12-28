extends StaticBody3D
## A lodestone: a carved stone that hangs in the air and casts what is
## written on it by itself, from a small quick gem, and again a little while
## after that has come to an end. What it is carved with to begin with draws
## in every thing like the one it was given: a flock keeps to it.
##
## The node is at the middle of the stone. One that is footed stands on the
## floor, its middle 0.95 m up.

const Things := preload("res://magic/things.gd")
const Inscription := preload("res://magic/inscription.gd")
const Reserve := preload("res://magic/reserve.gd")
const Spell := preload("res://magic/spell.gd")
const Runes := preload("res://magic/runes.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const STONE := Color(0.2, 0.2, 0.24)
const BRASS := Color(0.86, 0.64, 0.26)
const REST := 2.0  ## How long after its spell has ended it casts it again (s).

var power := 0.001  ## How much its gem holds: what it has to draw things in with each beat, between all of them.
var kin: Node3D     ## One of the things it draws in: all like it are drawn.
var footed := false  ## Whether it stands on a foot of stone, on the floor, and does not hang.
var spell: Array[StringName] = []  ## What is written on it to begin with. Unset: draw in all like its kin.

var _inscription: Inscription
var _casting
var _idle := 0.0
var _cast: Array[StringName] = []  ## What it is casting: the spell as it was written when that began.


func _ready() -> void:
	add_to_group(Things.GROUP)
	var s := Sculpt.new(83)
	s.cut(Vector2.ZERO, [Vector2(0.0, -0.7), Vector2(0.3, -0.2), Vector2(0.3, 0.25), Vector2(0.0, 0.6)], Color.WHITE, 4,
			"stone", PI / 4.0)
	s.prism(Vector2.ZERO, 0.33, -0.22, -0.17, BRASS, 4, -1.0, "metal")
	s.prism(Vector2.ZERO, 0.33, 0.22, 0.27, BRASS, 4, -1.0, "metal")
	if footed:
		s.box(Vector3(0.0, -0.84, 0.0), Vector3(0.7, 0.22, 0.7), Color(1.6, 1.6, 1.6))
		s.box(Vector3(0.0, -0.68, 0.0), Vector3(0.36, 0.1, 0.36), Color(2.0, 2.0, 2.0))
	var body := MeshInstance3D.new()
	body.mesh = s.mesh()
	var dark := StandardMaterial3D.new()
	dark.albedo_color = STONE
	dark.vertex_color_use_as_albedo = true
	dark.roughness = 0.6
	body.set_surface_override_material(0, dark)
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.6, 1.3, 0.6)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = -0.05
	add_child(collider)

	var reserve := Reserve.new()
	reserve.name = "Reserve"
	reserve.gem = true
	reserve.limit = power
	reserve.refill = power / Reserve.QUICK  # a quick one: full every beat
	reserve.gem_size = 0.09
	reserve.position = Vector3(0.0, 0.78, 0.0)
	add_child(reserve)

	if spell.is_empty() and is_instance_valid(kin):
		var again := Runes.name_item("again")
		spell = [Runes.LET, again, Runes.QUOTE, Runes.BEGIN, Runes.PUSH, Runes.EVERY, Runes.mark(kin), Runes.TO, Runes.ORIGIN,
				Runes.CAST, again, Runes.END, Runes.CAST, again]
	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.runes = spell
	_inscription.sockets = maxi(spell.size(), 16)
	_inscription.columns = 4
	_inscription.glyph_size = 0.06
	_inscription.position = Vector3(0.0, 0.02, 0.215)
	add_child(_inscription)


func _physics_process(delta: float) -> void:
	if _casting == null or not _casting.running:
		_idle += delta
		if (_casting == null and _idle > 0.1) or _idle > REST:
			_idle = 0.0
			_cast = _inscription.runes.duplicate()
			_casting = Spell.cast(_cast, self, self)
	elif _inscription.runes != _cast:
		# Written on anew: what it was casting ends, and it soon casts what is there now.
		get_node("Reserve").snuff()
		_idle = REST - 0.5


func magic_quiet() -> void:
	pass
