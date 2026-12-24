extends RefCounted
## What the magic system knows about objects in the world.
##
## A "thing" is any node in the "things" group. Things opt into behaviour by
## having these methods (all optional):
##   magic_center() -> Vector3            where the thing is, for spells
##   magic_point_toward(pos) -> Vector3   where it is as seen from pos (big flat things)
##   magic_impulse(velocity: Vector3)     be shoved by a spell
##   indicated() -> Node3D                the thing it is indicating, or null
## and optionally a child node named "Inscription" that holds a spell.

const GROUP := &"things"


## The thing a physics collider belongs to, or null if it is plain scenery.
static func resolve(node: Node) -> Node3D:
	while node != null:
		if node.is_in_group(GROUP):
			return node as Node3D
		node = node.get_parent()
	return null


static func center(thing: Node3D) -> Vector3:
	if thing.has_method("magic_center"):
		return thing.magic_center()
	return thing.global_position


## The point directions are measured from when [param thing] is the origin of
## a spell acting on something at [param target_pos].
static func point_toward(thing: Node3D, target_pos: Vector3) -> Vector3:
	if thing.has_method("magic_point_toward"):
		return thing.magic_point_toward(target_pos)
	return center(thing)


static func impulse(thing: Node3D, velocity: Vector3) -> void:
	if thing.has_method("magic_impulse"):
		thing.magic_impulse(velocity)


static func indicated_by(thing: Node3D) -> Node3D:
	if not thing.has_method("indicated"):
		return null
	var found: Node3D = thing.indicated()
	return found if is_instance_valid(found) else null


static func inscription_of(thing: Node3D) -> Node3D:
	if thing == null:
		return null
	return thing.get_node_or_null("Inscription") as Node3D


## Makes every lit mesh of a thing glow faintly, to show it is being indicated.
static func highlight(thing: Node3D, on: bool) -> void:
	for node in thing.find_children("*", "MeshInstance3D", true, false):
		var material := (node as MeshInstance3D).material_override as StandardMaterial3D
		if material == null or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		material.emission_enabled = on
		material.emission = Color.WHITE
		material.emission_energy_multiplier = 0.2
