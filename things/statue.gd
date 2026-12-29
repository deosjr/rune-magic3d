extends StaticBody3D
## A statue with a single eye. It indicates the first thing in its line of
## sight. That is all it does by nature. It carries two inscriptions: the
## slot on its chest, to be written in, and a small carved one low on its
## front, `when cast <that slot>`. Casting the carved one, as it does when
## the world begins, leaves the trigger that makes it cast its slot when
## something new enters its gaze. Snuff its gemstone and the trigger is
## gone; any spell can leave it another.
##
## It looks along local -Z, tilted down by [member gaze_pitch]. A faint beam
## shows where it is looking. It is as wide as the spell it has room for. A
## statue that comes with a spell has it carved in and cannot be rewritten.
##
## It has no mana of its own. What it casts by itself, as its trigger
## does, draws on the gemstone set on its head, and the size of that gem is
## how hard it shoves. Without one no trigger stays on it. Cast by someone
## else, its spell is paid for by them, and the gem is not touched unless
## they tap it.
##
## A statue can be without an eye. Then it indicates nothing, ever: its
## `this` is the empty set, and no trigger on it ever fires. What is written
## on it can still be cast, and it is still the origin of what that does.
##
## A statue can have an arm in place of its eye. Then what it indicates is
## the first thing along its arm, which turns on top of it and can be
## shoved round, though not by the statue itself: the arm is never what
## the arm points at.

const Things := preload("res://magic/things.gd")
const Inscription := preload("res://magic/inscription.gd")
const Reserve := preload("res://magic/reserve.gd")
const Spell := preload("res://magic/spell.gd")
const Runes := preload("res://magic/runes.gd")
const Arm := preload("res://things/arm.gd")
const Flat := preload("res://tower/flat.gd")

const HEIGHT := 2.0
const DEPTH := 0.7
const GLYPH_SIZE := 0.36
const EYE_HEIGHT := 1.7
const GAZE_RANGE := 14.0

var sockets := 3
var gaze_pitch := deg_to_rad(-20.0)
var gem := true  ## Whether it has a gemstone to draw mana from. Without one its shoves come to nothing.
var power := Reserve.PERSON  ## How much its gemstone holds: what its spell has to shove with.
var spell: Array = []  ## Rune ids it carries from the start.
var written_on_back := false  ## Whether its inscriptions are on its back instead of its chest.
var sighted := true  ## Whether it has an eye. Without one it indicates nothing.
var arm := false  ## Whether it indicates with an arm on top of it instead of an eye. The arm tips by gaze_pitch.
var arm_yaw := 0.0  ## Which way the arm starts out, turned from straight ahead (rad).
var armed := true  ## Whether it has its carved trigger line, and so casts its slot at what comes into its gaze.

var _eye: Node3D
var _beam: MeshInstance3D
var _seen: Node3D
var _arm: Arm
var _inscription: Inscription


func _ready() -> void:
	add_to_group(Things.GROUP)
	var pitch := GLYPH_SIZE * 1.25  # as the inscription spaces its sockets
	var size := Vector3(maxf(1.0, sockets * pitch + 0.1), HEIGHT, DEPTH)

	var box := BoxMesh.new()
	box.size = size
	var material := Flat.new()
	material.albedo_color = Color(0.36, 0.36, 0.4)
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position.y = HEIGHT / 2.0
	add_child(mesh)

	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = HEIGHT / 2.0
	add_child(collider)

	if arm:
		# The arm turns on top of it; "the eye" is where the arm pivots,
		# looking along the arm.
		_arm = Arm.new()
		_arm.name = "Arm"
		_arm.pitch = gaze_pitch
		_arm.position = Vector3(0.0, HEIGHT + 0.12, 0.0)
		_arm.rotation.y = arm_yaw
		add_child(_arm)
		_eye = _arm.tilt()
	else:
		_eye = Node3D.new()
		_eye.position = Vector3(0.0, EYE_HEIGHT, -DEPTH / 2.0)
		_eye.rotation.x = gaze_pitch
		add_child(_eye)  # kept without an eye too: it is where the statue's spells come out of

		if sighted:
			var eye_ball := SphereMesh.new()
			eye_ball.radius = 0.12
			eye_ball.height = 0.24
			var eye_mesh := MeshInstance3D.new()
			eye_mesh.mesh = eye_ball
			eye_mesh.material_override = _glow(Color(1.0, 0.8, 0.3))
			_eye.add_child(eye_mesh)

	var beam_box := BoxMesh.new()
	beam_box.size = Vector3(0.015, 0.015, 1.0)
	_beam = MeshInstance3D.new()
	_beam.mesh = beam_box
	_beam.material_override = _glow(Color(1.0, 0.8, 0.3, 0.35))
	_eye.add_child(_beam)

	if gem:
		var reserve := Reserve.new()
		reserve.name = "Reserve"
		reserve.gem = true
		reserve.limit = power
		reserve.position = Vector3(0.0, HEIGHT + (0.36 if arm else 0.06)
				+ Reserve.size_for(power) * 1.3, 0.0)  # set on its head, standing on its point
		add_child(reserve)

	# Written on its chest, below the eye, or else on its back.
	var face := Transform3D(Basis(Vector3.UP, 0.0 if written_on_back else PI),
			Vector3(0.0, 0.0, DEPTH / 2.0 if written_on_back else -DEPTH / 2.0))
	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.sockets = sockets
	_inscription.glyph_size = GLYPH_SIZE
	_inscription.transform = face.translated(Vector3(0.0, 1.1, 0.0))
	for rune: StringName in spell:
		_inscription.runes.append(rune)
	_inscription.sealed = not spell.is_empty()
	add_child(_inscription)

	# A statue with no trigger does nothing by itself: its slot has to be
	# cast by something else.
	if not armed:
		return

	# Its other inscription, carved small low on the same face: the trigger that
	# makes it cast its slot. The mark in it stands for the slot above.
	var trigger := Inscription.new()
	trigger.name = "Trigger"
	trigger.sealed = true
	trigger.kind = &"trigger"
	trigger.glyph_size = 0.13
	trigger.runes = [Runes.WHEN, Runes.CAST, Runes.mark(_inscription)]
	trigger.sockets = trigger.runes.size()
	trigger.transform = face.translated(Vector3(0.0, 0.42, 0.0))
	add_child(trigger)

	# Cast once when the world begins, after a first look around: what is
	# in range then did not arrive.
	await get_tree().physics_frame
	await get_tree().physics_frame
	Spell.cast(trigger.runes, self, self)


func _physics_process(_delta: float) -> void:
	if not sighted:
		_beam.visible = false
		_seen = null
		return
	var from := _eye.global_position
	var to := from - _eye.global_basis.z * GAZE_RANGE
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid(), _arm.get_rid()] if _arm != null else [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	var length := GAZE_RANGE
	var now_seen: Node3D = null
	if not hit.is_empty():
		length = from.distance_to(hit.position)
		now_seen = Things.landed_on(hit.collider, from, hit.position)
	_beam.position.z = -length / 2.0
	_beam.scale.z = length
	_beam.visible = get_meta(Spell.WATCHING, 0) > 0  # its gaze shows while a trigger is on it
	_seen = now_seen


func indicated() -> Node3D:
	return _seen


func magic_center() -> Vector3:
	return _eye.global_position


func _glow(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
