extends RefCounted
## What the magic system knows about objects in the world.
##
## A "thing" is any node in the "things" group. Things opt into behaviour by
## having these methods (all optional):
##   magic_center() -> Vector3            where the thing is, for spells
##   magic_point_toward(pos) -> Vector3   where it is as seen from pos (big flat things)
##   magic_impulse(velocity: Vector3)     be shoved by a spell
##   indicated() -> Node3D                the thing it is indicating, or null
##   magic_flash()                        show that a rune just stood for it
##   magic_spell() -> Array[StringName]   the spell it carries, if not inscribed
##   magic_color() -> Color               the colour a mark for it is drawn in
##   magic_velocity() -> Vector3          how it is moving, if a body would not say
## and optionally a child node named "Inscription" that holds a spell, and
## one named "Reserve" that holds mana.

const GROUP := &"things"
const FLASH_TIME := 0.35
const FLASH_COLOR := Color(0.4, 0.9, 1.0)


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


## The colour that tells a thing apart, for drawing a mark that stands for it.
static func color_of(thing: Node3D) -> Color:
	if is_instance_valid(thing) and thing.has_method("magic_color"):
		return thing.magic_color()
	return Color(0.9, 0.9, 0.95)


## How a thing is moving right now (m/s).
static func velocity_of(thing: Node3D) -> Vector3:
	if thing.has_method("magic_velocity"):
		return thing.magic_velocity()
	if thing is RigidBody3D:
		return thing.linear_velocity
	if thing is CharacterBody3D:
		return thing.velocity
	return Vector3.ZERO


## The reserve of mana a thing has, or null if it has none.
static func reserve_of(thing: Node3D) -> Node3D:
	if not is_instance_valid(thing):
		return null
	return thing.get_node_or_null("Reserve") as Node3D


## The spell a thing carries, for casting it. Empty if it has none.
static func spell_of(thing: Node3D) -> Array[StringName]:
	if thing.has_method("magic_spell"):
		return thing.magic_spell()
	var none: Array[StringName] = []
	var inscription := inscription_of(thing)
	return inscription.runes if inscription != null else none


## Writes a spell on a thing. Returns false if it has nowhere to write, the
## spell does not fit, or what is written there is sealed.
static func inscribe(thing: Node3D, spell: Array[StringName]) -> bool:
	var inscription := inscription_of(thing)
	return inscription != null and inscription.inscribe(spell)


## Lets a thing show that the spell written on it was just cast.
static func show_cast(thing: Node3D, ok: bool) -> void:
	var inscription := inscription_of(thing)
	if inscription != null:
		inscription.show_cast(ok)


## Makes a thing glow faintly, to show it is being indicated.
static func highlight(thing: Node3D, on: bool) -> void:
	thing.set_meta(&"highlighted", on)
	_glow(thing)


## Makes a thing flare for a moment, to show a rune just stood for it. Things
## with no body to light can show it their own way with magic_flash().
static func flash(thing: Node3D) -> void:
	if not is_instance_valid(thing) or not thing.is_inside_tree():
		return
	if thing.has_method("magic_flash"):
		thing.magic_flash()
	thing.set_meta(&"flashes", thing.get_meta(&"flashes", 0) + 1)
	_glow(thing)
	thing.get_tree().create_timer(FLASH_TIME).timeout.connect(func() -> void:
		if is_instance_valid(thing):
			thing.set_meta(&"flashes", thing.get_meta(&"flashes", 1) - 1)
			_glow(thing))


static func _glow(thing: Node3D) -> void:
	var flashing: bool = thing.get_meta(&"flashes", 0) > 0
	var lit: bool = flashing or thing.get_meta(&"highlighted", false)
	for node in thing.find_children("*", "MeshInstance3D", true, false):
		if resolve(node) != thing:
			continue  # part of another thing that hangs on this one
		var material := (node as MeshInstance3D).material_override as StandardMaterial3D
		if material == null or material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			continue
		material.emission_enabled = lit
		material.emission = FLASH_COLOR if flashing else Color.WHITE
		material.emission_energy_multiplier = 0.9 if flashing else 0.2
