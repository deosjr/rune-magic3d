extends Node3D
## A bond: some things tied together by a spell, so that they move as one.
##
## Each thing keeps the place it had among the others when they were tied.
## What moves one moves them all, by as much as their masses allow: they go
## the way their motion comes to between them, the heavy ones counting for
## more. A thing that cannot be shoved at all, the earth or a lamp on a
## wall, does not give: what is tied to it stays where it is. Neither does
## a thing that goes its own way, and what is tied to that one is carried.
## A bond holds things in place and does not turn them.
##
## A bond takes no mana. It lasts for as long as the reserve that was in
## use when it was made keeps it, as that reserve would keep a trigger:
## snuffing the reserve ends it, and so does curling every ringed finger.
## It ends too when fewer than two of its things are left.
##
## It shows as threads between the things.

const Things := preload("res://magic/things.gd")
const Effects := preload("res://magic/effects.gd")

const GROUP := &"bonds"
const PULL := 10.0   ## How fast a thing that has strayed is brought back: its speed for each metre it is out (1/s).
const CATCH := 8.0   ## And the most speed that gives it (m/s).
const SLACK := 0.02  ## A change of speed smaller than this is let be (m/s): what lies still is left to lie.
const FAR := 60.0    ## A thing farther off than this gets no thread to it, only the start of one (m): the earth.
const STUB := 1.2    ## How long that start is (m).

var id := 0
var things: Array[Node3D] = []
var reserve: Node3D

var _snuffed := 0
var _places := {}  ## Thing -> where it is from the first of them, as they were when tied.
var _threads := ImmediateMesh.new()


## Whether [param reserve] is already keeping a bond between just these
## things.
static func kept(tree: SceneTree, by: Node3D, tied: Array[Node3D]) -> bool:
	for bond in tree.get_nodes_in_group(GROUP):
		if bond.reserve != by or bond.things.size() != tied.size():
			continue
		var same := true
		for thing in tied:
			same = same and thing in bond.things
		if same:
			return true
	return false


func _ready() -> void:
	add_to_group(GROUP)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_snuffed = reserve.snuffed
	var first := Things.center(things[0])
	for thing in things:
		_places[thing] = Things.center(thing) - first
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Effects.COLOR
	var drawn := MeshInstance3D.new()
	drawn.name = "Threads"
	drawn.mesh = _threads
	drawn.material_override = material
	drawn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # they are light
	add_child(drawn)


func _exit_tree() -> void:
	if is_instance_valid(reserve):
		reserve.leave(id)


func _physics_process(_delta: float) -> void:
	if not is_instance_valid(reserve) or reserve.snuffed != _snuffed or not reserve.holds(id):
		queue_free()
		return
	var held: Array[Node3D] = []
	for thing in things:
		if is_instance_valid(thing) and thing.is_inside_tree():
			held.append(thing)
	if held.size() < 2:
		queue_free()
		return

	# Where the bond is and how it is going: as the thing that does not give
	# has it, or else as the things have it between them, by their masses.
	var lead: Node3D = null
	for thing in held:
		if not Things.movable(thing):
			lead = thing
			break
	var going := Vector3.ZERO
	var at := Vector3.ZERO
	if lead != null:
		going = Things.velocity_of(lead)
		at = Things.center(lead) - _places[lead]
	else:
		var mass := 0.0
		for thing in held:
			var weight := Things.mass_of(thing)
			going += Things.velocity_of(thing) * weight
			at += (Things.center(thing) - _places[thing]) * weight
			mass += weight
		going /= mass
		at /= mass

	for thing in held:
		if not Things.movable(thing):
			continue
		var astray: Vector3 = at + _places[thing] - Things.center(thing)
		var change := going + (astray * PULL).limit_length(CATCH) - Things.velocity_of(thing)
		if change.length() > SLACK:
			Things.impulse(thing, change)
	_draw(held)


## A thread from the first thing to each of the others.
func _draw(held: Array[Node3D]) -> void:
	_threads.clear_surfaces()
	var hub := held[0]
	for thing in held:
		if Things.center(thing).length() < Things.center(hub).length():
			hub = thing  # not the earth, if there is another
	var from := Things.center(hub)
	_threads.surface_begin(Mesh.PRIMITIVE_LINES)
	for thing in held:
		if thing == hub:
			continue
		var to := Things.center(thing)
		if from.distance_to(to) > FAR:
			to = from + (to - from).normalized() * STUB
		_threads.surface_add_vertex(from)
		_threads.surface_add_vertex(to)
	_threads.surface_end()
