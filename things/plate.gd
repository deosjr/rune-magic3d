extends StaticBody3D
## A pressure plate. Its inscription fires when something lands on it, and it
## indicates what landed.
##
## It is wide and flat, so spells measure direction from the point of the
## plate right under their target: a plate pushes straight up.

const Things := preload("res://magic/things.gd")
const Inscription := preload("res://magic/inscription.gd")
const Reserve := preload("res://magic/reserve.gd")

const SIZE := Vector3(1.6, 0.1, 1.6)

var sockets := 3
var spell: Array = []  ## Rune ids carved into it from the start.

var gem := true  ## Whether it has a gemstone to draw mana from.

var _resting: Array[Node3D] = []  ## Things on the plate, oldest first.
var _inscription: Inscription


func _ready() -> void:
	add_to_group(Things.GROUP)

	var box := BoxMesh.new()
	box.size = SIZE
	var material := StandardMaterial3D.new()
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

	# Senses what is standing on the plate.
	var sense_shape := BoxShape3D.new()
	sense_shape.size = Vector3(SIZE.x - 0.5, 0.4, SIZE.z - 0.5)
	var sense_collider := CollisionShape3D.new()
	sense_collider.shape = sense_shape
	var sense := Area3D.new()
	sense.position.y = SIZE.y + 0.2
	sense.add_child(sense_collider)
	sense.body_entered.connect(_on_body_entered)
	sense.body_exited.connect(_on_body_exited)
	add_child(sense)

	if gem:
		var reserve := Reserve.new()
		reserve.name = "Reserve"
		reserve.gem = true
		reserve.gem_size = 0.09
		reserve.position = Vector3(-SIZE.x / 2.0 + 0.14, SIZE.y + 0.12, -SIZE.z / 2.0 + 0.14)  # in a corner
		add_child(reserve)

	# Written flat on the top face, readable from the plate's +Z side.
	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.sockets = sockets if spell.is_empty() else spell.size()
	_inscription.glyph_size = 0.4
	for rune: StringName in spell:
		_inscription.runes.append(rune)
	_inscription.sealed = not spell.is_empty()
	_inscription.position.y = SIZE.y
	_inscription.rotation.x = -PI / 2.0
	add_child(_inscription)


func indicated() -> Node3D:
	while not _resting.is_empty() and not is_instance_valid(_resting.back()):
		_resting.pop_back()
	return null if _resting.is_empty() else _resting.back()


func magic_center() -> Vector3:
	return to_global(Vector3(0.0, SIZE.y, 0.0))


func magic_point_toward(target: Vector3) -> Vector3:
	var local := to_local(target)
	return to_global(Vector3(
			clampf(local.x, -SIZE.x / 2.0, SIZE.x / 2.0),
			SIZE.y,
			clampf(local.z, -SIZE.z / 2.0, SIZE.z / 2.0)))


func _on_body_entered(body: Node3D) -> void:
	var thing := Things.resolve(body)
	if thing == null or thing == self:
		return
	_resting.append(thing)
	_inscription.fire(thing)


func _on_body_exited(body: Node3D) -> void:
	_resting.erase(Things.resolve(body))
