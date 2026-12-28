extends "res://pickable.gd"
## A bird: a light thing that flies by a spell written on its back, paid for
## by a small quick gem. Its wings hold it up, so it does not fall, and the
## air holds it back, so it only goes as fast as its spell keeps shoving it.
##
## It is short-sighted: it sees others of its kind only within a few
## metres, and what it indicates is the nearest thing of any sort within
## little more than a wingspan, you included. Its spell is three shoves at
## itself, round and round: away from whatever is that near, toward the
## middle of the birds it sees, and the way those are going. Those three are
## what makes a flock.
##
## To revisit: what a bird indicates is a rule of its own, as a plate's is.
## Neither of them points, and each has something special standing in for
## pointing. See also things/plate.gd.
##
## It casts what is written on it by itself, and again a little while after
## that has come to an end, so it can be stopped for a moment, and written
## on anew. Its spell does not show on it, small as it is: a click on a bird
## brings the spell up to be read, and a bird is not picked up.

const Inscription := preload("res://magic/inscription.gd")
const Reserve := preload("res://magic/reserve.gd")
const Spell := preload("res://magic/spell.gd")
const Runes := preload("res://magic/runes.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const SIGHT := 5.0   ## How far it sees others of its kind (m).
const NEAR := 1.3    ## How near a thing has to be for it to be what the bird indicates (m).
const RADIUS := 0.22  ## Of what is solid about it: enough to be pointed at, and to keep wings apart.
const REST := 2.0    ## How long after its spell has ended it casts it again (s).
const FLAP := 11.0   ## How fast its wings beat.

var power := 0.0005  ## How much its gem holds: what it has to fly with each beat.
var spell: Array[StringName] = []  ## What is written on it to begin with. Unset: the three shoves of a flock.

var _inscription: Inscription
var _casting  ## What its last cast came to.
var _idle := 0.0
var _cast: Array[StringName] = []  ## What it is casting: the spell as it was written when that began.
var _model: Node3D
var _wings: Array[Node3D] = []
var _age := 0.0
var _near: Node3D
var _near_in := -1


func _init() -> void:
	mass = 0.3
	drag = 0.02
	liftable = false


func _ready() -> void:
	super()
	gravity_scale = 0.0
	lock_rotation = true
	var bounce := PhysicsMaterial.new()
	bounce.bounce = 0.7
	bounce.friction = 0.0
	physics_material_override = bounce
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

	# A dart of a body, nose to -Z, with a wing each side and a tail.
	_model = Node3D.new()
	_model.name = "Model"
	add_child(_model)
	var body := Sculpt.new(81)
	body.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO))  # what is built upright lies nose forward
	body.cut(Vector2.ZERO, [Vector2(0.0, -0.2), Vector2(0.075, -0.04), Vector2(0.06, 0.12), Vector2(0.0, 0.3)], color, 4,
			"glow", PI / 4.0)
	body.pop()
	body.slab_xz(PackedVector2Array([Vector2(-0.09, 0.3), Vector2(0.09, 0.3), Vector2(0.0, 0.12)]), -0.006, 0.006,
			color.darkened(0.25), "glow")
	var hull := MeshInstance3D.new()
	hull.mesh = body.mesh()
	_model.add_child(hull)
	for side: float in [-1.0, 1.0]:
		var wing := Sculpt.new(82)
		wing.slab_xz(PackedVector2Array([Vector2(side * 0.04, -0.1), Vector2(side * 0.44, 0.08), Vector2(side * 0.04, 0.14)]),
				-0.006, 0.006, color.lightened(0.2), "glow")
		var feathers := MeshInstance3D.new()
		feathers.mesh = wing.mesh()
		_model.add_child(feathers)
		_wings.append(feathers)

	var reserve := Reserve.new()
	reserve.name = "Reserve"
	reserve.gem = true
	reserve.limit = power
	reserve.refill = power / Reserve.QUICK  # a quick one: full every beat
	reserve.gem_size = 0.025
	reserve.position = Vector3(0.0, 0.07, -0.02)
	add_child(reserve)

	if spell.is_empty():
		var again := Runes.name_item("again")
		spell = [Runes.LET, again, Runes.QUOTE, Runes.BEGIN,
				Runes.PUSH, Runes.ORIGIN, Runes.FROM, Runes.THIS,
				Runes.PUSH, Runes.ORIGIN, Runes.TO, Runes.EVERY, Runes.ORIGIN,
				Runes.PUSH, Runes.ORIGIN, Runes.ALONG, Runes.EVERY, Runes.ORIGIN,
				Runes.CAST, again, Runes.END, Runes.CAST, again]
	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.runes = spell
	_inscription.sockets = maxi(spell.size(), 24)
	_inscription.columns = 8
	_inscription.glyph_size = 0.03
	_inscription.position = Vector3(0.0, 0.085, 0.06)
	_inscription.rotation.x = -PI / 2.0  # on its back
	_inscription.visible = false  # too small to read there: a click on the bird brings it up
	add_child(_inscription)


func _physics_process(delta: float) -> void:
	super(delta)
	if holder == null:
		gravity_scale = 0.0  # set down again, it flies
	# Its spell, cast by itself: when the world begins, and again a while after it has ended.
	if _casting == null or not _casting.running:
		_idle += delta
		if (_casting == null and _idle > 0.05) or _idle > REST:
			_idle = 0.0
			_cast = _inscription.runes.duplicate()
			_casting = Spell.cast(_cast, self, self)
	elif _inscription.runes != _cast:
		# Written on anew: what it was casting ends, and it soon casts what is there now.
		get_node("Reserve").snuff()
		_idle = REST - 0.5
	# It looks where it goes, and beats its wings.
	_age += delta
	var going := linear_velocity
	if going.length() > 0.3 and absf(going.normalized().y) < 0.98:
		_model.basis = _model.basis.slerp(Basis.looking_at(going, Vector3.UP), minf(1.0, 6.0 * delta)).orthonormalized()
	var beat := sin(_age * FLAP) * (0.55 if _casting != null and _casting.running else 0.1)
	_wings[0].rotation.z = -beat
	_wings[1].rotation.z = beat


## The nearest thing of any sort within reach of it, or nothing.
func indicated() -> Node3D:
	var now := Engine.get_physics_frames()
	if now == _near_in:
		return _near if is_instance_valid(_near) else null
	_near_in = now
	_near = null
	var nearest := NEAR
	for node in get_tree().get_nodes_in_group(Things.GROUP):
		var thing := node as Node3D
		if thing == null or thing == self:
			continue
		var away := Things.center(thing).distance_to(global_position)
		if away < nearest:
			nearest = away
			_near = thing
	return _near


func magic_sight() -> float:
	return SIGHT


func magic_quiet() -> void:
	pass
