extends StaticBody3D
## A pressure plate. It indicates what is on it: it looks straight up, like
## a statue with a very short gaze, and sees the nearest thing within a hand's
## breadth of its top. That is all it does by nature. It carries two
## inscriptions: the slot in the middle of its top, to be written in, and a
## small carved one along the edge, `when cast <that slot>`. Casting the
## carved one, as it does when the world begins, leaves the trigger that
## makes it cast its slot when something lands.
##
## To revisit: what a plate indicates is a rule of its own, as a bird's is.
## Neither of them points, and each has something special standing in for
## pointing. See also things/bird.gd.
##
## It is wide and flat, so what it sees, writes on or lights is reckoned
## from the point of the plate right under that thing. A shove is not: what
## shows is the top of a block sunk in the floor, as deep as it is wide,
## and a shove away from the plate goes away from the middle of that block,
## a point under the plate. So a plate pushes what stands on its middle
## straight up, and what stands nearer an edge up and outward, the more so
## the nearer the edge. A plate told it has no depth is flat, and pushes
## straight up wherever on it a thing stands: the rooms built before the
## castle were made for those.

const Things := preload("res://magic/things.gd")
const Inscription := preload("res://magic/inscription.gd")
const Reserve := preload("res://magic/reserve.gd")
const Spell := preload("res://magic/spell.gd")
const Runes := preload("res://magic/runes.gd")
const Flat := preload("res://tower/flat.gd")

const SIZE := Vector3(1.6, 0.1, 1.6)
const DEPTH := 1.6  ## How deep the block is that a plate is the top of, unless told otherwise (m): as deep as it is wide.
const GAZE_RANGE := 0.45  ## How far above its top it sees (m).
const GAZE_SPREAD := 0.5  ## It looks up from its middle and from this far out to each side.
const GLOW := Color(1.0, 0.8, 0.3, 0.1)

var sockets := 3
var spell: Array = []  ## Rune ids carved into it from the start.

var gem := true  ## Whether it has a gemstone to draw mana from.
var armed := true  ## Whether it has its carved trigger line, and so casts its slot at what comes onto it.
var power := Reserve.PERSON  ## How much its gemstone holds: what its spell has to shove with.
var depth := DEPTH  ## How deep the block is that it is the top of. Nothing: a flat plate, which shoves straight up.

var _seen: Node3D  ## The nearest thing over the plate, or null.
var _glow: MeshInstance3D
var _inscription: Inscription


func _ready() -> void:
	add_to_group(Things.GROUP)

	var box := BoxMesh.new()
	box.size = SIZE
	var material := Flat.new()
	material.albedo_color = Color(0.28, 0.28, 0.36)
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position.y = SIZE.y / 2.0
	add_child(mesh)

	var shape := BoxShape3D.new()
	shape.size = SIZE
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = SIZE.y / 2.0
	add_child(collider)

	# Where it looks, shown while a trigger is on it.
	var column := BoxMesh.new()
	column.size = Vector3(GAZE_SPREAD * 2.0 + 0.1, GAZE_RANGE, GAZE_SPREAD * 2.0 + 0.1)
	var haze := StandardMaterial3D.new()
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.albedo_color = GLOW
	_glow = MeshInstance3D.new()
	_glow.mesh = column
	_glow.material_override = haze
	_glow.position.y = SIZE.y + GAZE_RANGE / 2.0
	add_child(_glow)

	if gem:
		var reserve := Reserve.new()
		reserve.name = "Reserve"
		reserve.gem = true
		reserve.limit = power
		reserve.position = Vector3(-SIZE.x / 2.0 + 0.16, SIZE.y + Reserve.size_for(power) * 1.3,
				-SIZE.z / 2.0 + 0.16)  # in a corner, standing on its point
		add_child(reserve)

	# Written flat on the top face, readable from the plate's +Z side.
	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.sockets = sockets if spell.is_empty() else spell.size()
	_inscription.glyph_size = 0.4
	if _inscription.sockets > 3:
		_inscription.columns = 3  # a longer spell goes in rows, to stay on the plate
	for rune: StringName in spell:
		_inscription.runes.append(rune)
	_inscription.sealed = not spell.is_empty()
	_inscription.position.y = SIZE.y
	_inscription.rotation.x = -PI / 2.0
	add_child(_inscription)

	# A plate with no trigger does nothing by itself: its slot has to be cast.
	if not armed:
		return

	# Its other inscription, carved small along the near edge of its top: the trigger that
	# makes it cast its slot. The mark in it stands for the slot above.
	var trigger := Inscription.new()
	trigger.name = "Trigger"
	trigger.sealed = true
	trigger.kind = &"trigger"
	trigger.glyph_size = 0.11
	trigger.runes = [Runes.WHEN, Runes.CAST, Runes.mark(_inscription)]
	trigger.sockets = trigger.runes.size()
	trigger.position = Vector3(0.0, SIZE.y, SIZE.z / 2.0 - 0.14)
	trigger.rotation.x = -PI / 2.0
	add_child(trigger)

	# Cast once when the world begins, after a first look around: what is
	# in range then did not arrive.
	await get_tree().physics_frame
	await get_tree().physics_frame
	Spell.cast(trigger.runes, self, self)


## Looks straight up from nine points of its top and sees the nearest thing.
func _physics_process(_delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var nearest := GAZE_RANGE + 1.0
	var now_seen: Node3D = null
	for x in [-1.0, 0.0, 1.0]:
		for z in [-1.0, 0.0, 1.0]:
			# From just inside the plate, so that what rests on it is seen.
			var from := to_global(Vector3(x * GAZE_SPREAD, SIZE.y - 0.02, z * GAZE_SPREAD))
			var query := PhysicsRayQueryParameters3D.create(from,
					from + global_basis.y * (GAZE_RANGE + 0.02))
			query.exclude = [get_rid()]
			query.hit_from_inside = true
			var hit := space.intersect_ray(query)
			if hit.is_empty():
				continue
			var thing := Things.resolve(hit.collider)
			var away := from.distance_to(hit.position)
			if thing != null and thing != self and away < nearest:
				nearest = away
				now_seen = thing
	_seen = now_seen
	_glow.visible = get_meta(Spell.WATCHING, 0) > 0


func indicated() -> Node3D:
	return _seen if is_instance_valid(_seen) else null


func magic_center() -> Vector3:
	return to_global(Vector3(0.0, SIZE.y, 0.0))


func magic_point_toward(target: Vector3) -> Vector3:
	var local := to_local(target)
	return to_global(Vector3(
			clampf(local.x, -SIZE.x / 2.0, SIZE.x / 2.0),
			SIZE.y,
			clampf(local.z, -SIZE.z / 2.0, SIZE.z / 2.0)))


func magic_shove_from(target: Vector3) -> Vector3:
	if depth <= 0.0:
		return magic_point_toward(target)  # flat: straight up from under whatever it is
	return to_global(Vector3(0.0, SIZE.y - depth / 2.0, 0.0))
