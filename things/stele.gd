extends StaticBody3D
## A rule stone: an upright slab with room for a spell on its face, and a
## cap in a colour of its own. It has no gem and no trigger and casts
## nothing by itself: its spell is there to be cast, by you or by another
## stone, and whoever casts it pays for it. What is written on it is not
## carved in, unless it is one of the few that are: a rule can be rewritten.
## A mark that stands for its spell is drawn in the colour of its cap.
##
## A stone can point. It has up to two arms, a long one and a short one,
## each stretched toward one other stone. In a spell cast from the stone,
## `this` is the writing of the stone its long arm points at and `that` the
## writing of the one its short arm points at: the first stone that lies
## along the arm, whatever is written on it or not. So one and the same
## writing means something else on each stone it stands on, and a rule can
## say "the stone after me" without naming it.
##
## Stones of one colour are one kind: all like one of them are the others
## of that colour, and so is the writing on them.
##
## Its face is local +Z. The node is at the middle of its foot.

const Things := preload("res://magic/things.gd")
const Inscription := preload("res://magic/inscription.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const SIZE := Vector3(0.5, 1.05, 0.16)
const STONE := Color(0.3, 0.3, 0.34)
const ARMS: Array[float] = [0.5, 0.32]  ## How long its long arm is and its short one (m).
const ARM_COLORS: Array[Color] = [Color(1.0, 0.78, 0.3), Color(0.8, 0.9, 1.0)]
const REACH := 6.0  ## How far along an arm the stone it points at can be (m).

var color := Color(1.0, 0.8, 0.4)  ## The colour of its cap, and of a mark for its spell.
var sort := &"stone"   ## What kind of stone it is: the others of its colour are of the same.
var spell: Array = []  ## What is written on it to begin with.
var sockets := 16      ## How many runes it has room for, if that is more than its spell.
var sealed := false    ## Whether what is written on it is carved in.
var aims: Array = []  ## Where its arms point: the middle of the foot of a stone each, as this stone's parent has it. Long arm first.

var _inscription: Inscription
var _pointed: Array = [null, null]  ## What each arm was last found to point at,
var _pointed_in := -1               ## and the physics frame that was found in.


func _ready() -> void:
	add_to_group(Things.GROUP)
	var s := Sculpt.new(93)
	s.box(Vector3(0.0, 0.04, 0.0), Vector3(SIZE.x + 0.05, 0.08, SIZE.z + 0.1), STONE.darkened(0.25))
	s.box(Vector3(0.0, SIZE.y / 2.0, 0.0), Vector3(SIZE.x, SIZE.y - 0.16, SIZE.z), STONE)
	s.box(Vector3(0.0, SIZE.y - 0.05, 0.0), Vector3(SIZE.x + 0.04, 0.1, SIZE.z + 0.04), color, "glow")
	# An arm for each stone it points at, from under its cap toward that stone.
	for i in mini(aims.size(), ARMS.size()):
		var toward := to_local(_aim(i))
		toward = Vector3(toward.x, 0.0, toward.z).normalized()
		var from := Vector3(0.0, SIZE.y - 0.16 - 0.07 * i, 0.0) + toward * 0.1
		s.bar(from, from + toward * ARMS[i], Vector2(0.035, 0.035), ARM_COLORS[i], "glow", Vector3.UP)
		s.box(from + toward * ARMS[i], Vector3(0.07, 0.07, 0.07), ARM_COLORS[i], "glow")
	var body := MeshInstance3D.new()
	body.mesh = s.mesh()
	add_child(body)
	var shape := BoxShape3D.new()
	shape.size = SIZE
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = SIZE.y / 2.0
	add_child(collider)

	var runes: Array[StringName] = []
	runes.assign(spell)
	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.runes = runes
	_inscription.sockets = maxi(runes.size(), sockets)
	_inscription.columns = 4
	_inscription.glyph_size = 0.075
	_inscription.sealed = sealed
	_inscription.mark_color = color
	_inscription.kind = sort  # all like this writing are the writings on stones of this colour
	_inscription.position = Vector3(0.0, SIZE.y / 2.0 - 0.04, SIZE.z / 2.0 + 0.006)
	add_child(_inscription)


## The slot its spell is written in: what a spell names to cast it.
func slot() -> Node3D:
	return _inscription


## What its long arm points at: the writing of the first stone along it.
func indicated() -> Node3D:
	return _point(0)


## And its short arm.
func indicated_other() -> Node3D:
	return _point(1)


func magic_center() -> Vector3:
	return to_global(Vector3(0.0, SIZE.y / 2.0, 0.0))


func magic_color() -> Color:
	return color


func magic_kind() -> StringName:
	return sort


## Where arm [param i] points, in the world, at the height of a stone's middle.
func _aim(i: int) -> Vector3:
	var at: Vector3 = get_parent().to_global(aims[i]) if get_parent() is Node3D else aims[i]
	return at + Vector3(0.0, SIZE.y / 2.0, 0.0)


## The writing of the first stone along arm [param i], or nothing. Only a
## stone is pointed at: what else is in the way is passed over.
func _point(i: int) -> Node3D:
	if i >= aims.size():
		return null
	var now := Engine.get_physics_frames()
	if now != _pointed_in:
		_pointed_in = now
		_pointed = [null, null]
		for arm in mini(aims.size(), 2):
			var from := magic_center()
			var to := from + (_aim(arm) - from).normalized() * REACH
			var passed: Array[RID] = [get_rid()]
			for tries in 6:
				var query := PhysicsRayQueryParameters3D.create(from, to)
				query.exclude = passed
				var hit := get_world_3d().direct_space_state.intersect_ray(query)
				if hit.is_empty():
					break
				var struck := Things.resolve(hit.collider)
				if struck != null and struck.has_method("slot"):
					_pointed[arm] = struck.slot()
					break
				passed.append(hit.rid)
	return _pointed[i] if is_instance_valid(_pointed[i]) else null
