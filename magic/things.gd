extends RefCounted
## What the magic system knows about objects in the world.
##
## A "thing" is any node in the "things" group. Things opt into behaviour by
## having these methods (all optional):
##   magic_center() -> Vector3            where the thing is, for spells
##   magic_point_toward(pos) -> Vector3   where it is as seen from pos (big flat things)
##   magic_shove_from(pos) -> Vector3     the point a shove away from it goes away from, if not that one
##   magic_impulse(velocity: Vector3)     be shoved by a spell
##   magic_mass() -> float                its mass in kilograms, which a shove moves it by; 10 if it does not say
##   magic_light(mana: float) -> float    be given light by a spell; returns the mana it used of what it was offered
##   indicated() -> Node3D                the thing it is indicating, or null
##   indicated_other() -> Node3D          what it indicates with a second indicator, if it has one
##   magic_flash()                        show that a rune just stood for it
##   magic_color() -> Color               the colour a mark for it is drawn in
##   magic_velocity() -> Vector3          how it is moving, if a body would not say
##   magic_kind() -> StringName           what sort of thing it is, if not just its script
##   magic_sight() -> float               how far it sees (m), if not as far as the eye reaches
##   magic_quiet()                        having this, the shoves of its lasting spells are not drawn one by one
##   magic_lit() -> bool                  whether it is giving light
##   magic_lit_by() -> float              the mana it would take to put its light out
##   magic_dim(mana: float) -> float      have light taken out of it, as much as that mana takes
##   magic_planted()                      having this, it goes its own way: what is bound to it follows, and it follows nothing
## and optionally a child node named "Inscription" that holds a spell, and
## one named "Reserve" that holds mana.
##
## An inscription is a slot. It is what a gaze or an aim indicates when it
## lands on one, and a spell can name it by a mark. Only a slot can be cast,
## never the thing it is on; its spell then runs from that thing. For
## everything else a slot stands for the thing it is on: shoved, measured,
## written on or snuffed, it is that thing. A thing can carry several
## slots. Writing on it fills the free one, the one that is not sealed; the
## one called "Inscription" is the one that shows when the thing casts.

const GROUP := &"things"
const FLASH_TIME := 0.35
const FLASH_COLOR := Color(0.4, 0.9, 1.0)
static var _bodies: Array[RID] = []  ## What _bodies_of_things last worked out,
static var _bodies_in := -1         ## and the physics frame it did that in.
static var _seen := {}              ## What all_like has answered in this physics frame, by who asked for which kinds,
static var _seen_in := -1           ## and that frame.

const Earth := preload("res://things/earth.gd")
const Flat := preload("res://tower/flat.gd")

const SOLID := 1  ## The layer what is solid is on: walls, floors, and every thing that bumps into things. Only that hides a thing from sight.
const SLOT_DEPTH := 0.3  ## How far in front of what a gaze hits an inscription can lie and still be what it lands on (m).


## The thing a physics collider belongs to, or null if it is plain scenery.
static func resolve(node: Node) -> Node3D:
	while node != null:
		if node.is_in_group(GROUP):
			return node as Node3D
		node = node.get_parent()
	return null


## What a gaze from [param from] that hit [param collider] at [param point]
## has landed on: the inscription there if there is one, else the thing.
## Null if it is plain scenery.
static func landed_on(collider: Node, from: Vector3, point: Vector3) -> Node3D:
	var thing := resolve(collider)
	if thing == null:
		return null
	var reach := from.distance_to(point)
	for child in thing.get_children():
		if is_slot(child) and child.visible:
			var crossed: float = child.crossed_at(from, point)
			if crossed >= 0.0 and absf(reach - crossed) < SLOT_DEPTH:
				return child
	return thing


static func center(thing: Node3D) -> Vector3:
	thing = host_of(thing)
	if thing.has_method("magic_center"):
		return thing.magic_center()
	return thing.global_position


## The point directions are measured from when [param thing] is the origin of
## a spell acting on something at [param target_pos].
static func point_toward(thing: Node3D, target_pos: Vector3) -> Vector3:
	thing = host_of(thing)
	if thing.has_method("magic_point_toward"):
		return thing.magic_point_toward(target_pos)
	return center(thing)


## The point a shove away from [param thing] goes away from, for something
## at [param target_pos]: where directions are measured from, unless the
## thing says otherwise.
static func shove_point(thing: Node3D, target_pos: Vector3) -> Vector3:
	thing = host_of(thing)
	if thing.has_method("magic_shove_from"):
		return thing.magic_shove_from(target_pos)
	return point_toward(thing, target_pos)


static func impulse(thing: Node3D, velocity: Vector3) -> void:
	thing = host_of(thing)
	if thing.has_method("magic_impulse"):
		thing.magic_impulse(velocity)


## The mass of a thing in kilograms: what a shove has to move.
static func mass_of(thing: Node3D) -> float:
	thing = host_of(thing)
	if thing.has_method("magic_mass"):
		return maxf(thing.magic_mass(), 0.001)
	return 10.0


## Offers a thing [param mana] to give light with. Returns how much of it
## the thing used: nothing, if it is not something that can be lit.
static func light(thing: Node3D, mana: float) -> float:
	thing = host_of(thing)
	if thing.has_method("magic_light"):
		return clampf(thing.magic_light(mana), 0.0, mana)
	return 0.0


## Whether a thing is giving light.
static func lit(thing: Node3D) -> bool:
	thing = host_of(thing)
	return thing.has_method("magic_lit") and thing.magic_lit()


## Takes light out of a thing: as much as [param mana] takes, which is no
## more than [method light_in] said.
static func dim(thing: Node3D, mana: float) -> void:
	thing = host_of(thing)
	if thing.has_method("magic_dim"):
		thing.magic_dim(mana)


## The mana it would take to put out the light a thing is giving.
static func light_in(thing: Node3D) -> float:
	thing = host_of(thing)
	return maxf(thing.magic_lit_by(), 0.0) if thing.has_method("magic_lit_by") else 0.0


## Whether a bond can move a thing: not one that cannot be shoved at all,
## and not one that goes its own way.
static func movable(thing: Node3D) -> bool:
	thing = host_of(thing)
	return thing.has_method("magic_impulse") and not thing.has_method("magic_planted")


## The earth: the one there is, made the first time it is asked for.
static func earth(tree: SceneTree) -> Node3D:
	var found := tree.root.get_node_or_null("Earth") as Node3D
	if found == null:
		found = Earth.new()
		found.name = "Earth"
		tree.root.add_child(found)
	return found


static func indicated_by(thing: Node3D) -> Node3D:
	if not thing.has_method("indicated"):
		return null
	var found: Node3D = thing.indicated()
	return found if is_instance_valid(found) else null


## What a thing indicates with its second indicator: the player's other
## hand. Null for a thing that has only one, or none.
static func indicated_other_by(thing: Node3D) -> Node3D:
	if not thing.has_method("indicated_other"):
		return null
	var found: Node3D = thing.indicated_other()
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
	thing = host_of(thing)
	if thing.has_method("magic_velocity"):
		return thing.magic_velocity()
	if thing is RigidBody3D:
		return thing.linear_velocity
	if thing is CharacterBody3D:
		return thing.velocity
	return Vector3.ZERO


## What sort of thing something is: what "all like this one" goes by. Things
## made by the same script are one sort unless they say otherwise.
static func kind_of(thing: Node3D) -> StringName:
	if thing.has_method("magic_kind"):
		return thing.magic_kind()
	var script: Script = thing.get_script()
	return StringName(script.resource_path) if script != null else StringName(thing.get_class())


## Everything of the sorts of [param examples] that [param origin] can see,
## nearest first. Never the origin itself or anything on it: nothing sees
## itself. An inscription is seen if the thing it is on is. Only scenery,
## a wall or a ledge, hides a thing: other things do not, so one of a row
## standing behind another is seen as well, and so is something beyond
## whoever has just stepped in the way.
static func all_like(examples: Array[Node3D], origin: Node3D) -> Array[Node3D]:
	var kinds := {}
	for example in examples:
		if is_instance_valid(example):
			kinds[kind_of(example)] = true
	var found: Array[Node3D] = []
	if kinds.is_empty() or not is_instance_valid(origin) or not origin.is_inside_tree():
		return found
	# Asked again in the same moment, the answer is the same: a spell that goes round several times in a beat asks
	# every time.
	var now := Engine.get_physics_frames()
	if now != _seen_in:
		_seen_in = now
		_seen.clear()
	var asked := [origin.get_instance_id(), kinds.keys()]
	if _seen.has(asked):
		found.assign(_seen[asked])
		return found
	var reach: float = host_of(origin).magic_sight() if host_of(origin).has_method("magic_sight") else INF
	var eye := center(origin)
	var away := {}
	var bodies := _bodies_of_things(origin.get_tree())  # none of them hides another
	for node in origin.get_tree().get_nodes_in_group(GROUP):
		var thing := node as Node3D
		if thing == null:
			continue
		var candidates: Array[Node3D] = [thing]
		for child in thing.get_children():
			if is_slot(child) and child.visible:
				candidates.append(child)
		for candidate in candidates:
			if (not kinds.has(kind_of(candidate)) or candidate == origin
					or origin.is_ancestor_of(candidate)):
				continue
			if reach < INF and center(host_of(candidate)).distance_to(eye) > reach:
				continue  # too far off for it to see
			var distance := _seen_at(origin, candidate, bodies)
			if distance >= 0.0:
				found.append(candidate)
				away[candidate] = distance
	found.sort_custom(func(a: Node3D, b: Node3D) -> bool: return away[a] < away[b])
	_seen[asked] = found.duplicate()
	return found


## How far [param target] is from [param origin] if no scenery stands
## between them, or -1 if some does. [param bodies] are the things' own
## bodies, which do not count.
## The body of every thing, and of every part of it. Worked out once in a
## physics frame: a hall full of things asks for it many times in one.
static func _bodies_of_things(tree: SceneTree) -> Array[RID]:
	var now := Engine.get_physics_frames()
	if now == _bodies_in:
		return _bodies
	_bodies_in = now
	_bodies = []
	for node in tree.get_nodes_in_group(GROUP):
		if node is CollisionObject3D:
			if node.collision_layer & SOLID == 0:
				continue  # a mote: sight passes it by without being told to
			_bodies.append(node.get_rid())
		if node.get_child_count() > 0:
			for part in node.find_children("*", "CollisionObject3D", true, false):
				_bodies.append(part.get_rid())
	return _bodies


static func _seen_at(origin: Node3D, target: Node3D, bodies: Array[RID]) -> float:
	var to := center(host_of(target))
	var from := point_toward(origin, to)
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = SOLID
	query.exclude = bodies
	if not origin.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return -1.0
	return from.distance_to(to)


## Whether a node is a slot that holds a spell, and not a thing.
static func is_slot(node: Node) -> bool:
	return is_instance_valid(node) and node.has_method("inscribe")


## The thing a slot is on; a thing is its own host.
static func host_of(node: Node3D) -> Node3D:
	return node.get_parent() as Node3D if is_slot(node) else node


## The slot meant by [param node]: itself if it is one, else the thing's
## "Inscription". Null if there is none.
static func slot_of(node: Node3D) -> Node3D:
	return node if is_slot(node) else inscription_of(node)


## The reserve of mana a thing has, or the thing a slot is on has. Null if
## there is none.
static func reserve_of(thing: Node3D) -> Node3D:
	if not is_instance_valid(thing):
		return null
	return host_of(thing).get_node_or_null("Reserve") as Node3D


## The spell written in a slot, for casting it. Empty if nothing is written
## there, or if [param slot] is not a slot: a thing is not a spell, and
## cannot be cast.
static func spell_of(slot: Node3D) -> Array[StringName]:
	var none: Array[StringName] = []
	return slot.runes if is_slot(slot) else none


## The slot of a thing that can be written in: the first that is not
## sealed. Null if there is none.
static func free_slot_of(thing: Node3D) -> Node3D:
	for child in host_of(thing).get_children():
		if is_slot(child) and not child.sealed:
			return child
	return null


## Writes a spell on a thing, in its free slot; given a slot, on the thing
## that slot is on. Returns false if there is nowhere to write or the spell
## does not fit.
static func inscribe(thing: Node3D, spell: Array[StringName]) -> bool:
	var slot := free_slot_of(thing)
	if slot == null:
		show_cast(host_of(thing), false)  # what is written there is carved in
		return false
	return slot.inscribe(spell)


## Lets a thing or a slot show that its spell was just cast.
static func show_cast(thing: Node3D, ok: bool) -> void:
	var slot := slot_of(thing)
	if slot != null:
		slot.show_cast(ok)


## Makes a thing glow faintly, to show it is being indicated.
static func highlight(thing: Node3D, on: bool) -> void:
	thing.set_meta(&"highlighted", on)
	_glow(thing)


## Makes a thing flare for a moment, to show a rune just stood for it. Things
## with no body to light can show it their own way with magic_flash().
static func flash(thing: Node3D) -> void:
	if not is_instance_valid(thing) or not thing.is_inside_tree() or is_slot(thing):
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
		var material: Material = (node as MeshInstance3D).material_override
		if not material is Flat:
			continue  # what gives light of its own shows nothing more
		material.emission_enabled = lit
		material.emission = FLASH_COLOR if flashing else Color.WHITE
		material.emission_energy_multiplier = 0.9 if flashing else 0.2
