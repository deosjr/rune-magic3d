extends AnimatableBody3D
## A turtle with a pen. It does not go where it is shoved: a shove is a prod,
## and what it does about one depends only on where the prod comes from. A
## prod toward its nose and it takes one step forward. A prod toward a flank
## and it turns that way, by the one angle it knows. A prod toward its tail
## and it goes back to where it began, and what it has drawn is gone. How
## hard the prod is makes no difference, as long as there is any mana in it.
##
## It takes its prods one at a time, in the order they came, however fast
## they come: a spell is done with it long before it is done with the spell.
##
## The pen is under its shell and nothing explains it. Where the turtle
## walks it leaves a line on the floor, and nothing else in the world leaves
## a trace of where it has been.
##
## Its nose, its tail and its two flanks each carry a knob that is a thing
## of its own, to be pointed at and named in a spell: shove the turtle to
## its own nose and it steps, wherever the spell is cast from.
##
## The node is at the middle of the turtle, on the floor. It looks along its
## local -Z.

const Things := preload("res://magic/things.gd")
const Sculpt := preload("res://tower/sculpt.gd")
const Knob := preload("res://things/knob.gd")

const STEP_FRAMES := 7   ## How long a step takes, in physics frames: game time, the same every time.
const TURN_FRAMES := 3   ## And a turn,
const HOME_FRAMES := 12  ## and going home.
const KNOBS := 0.24      ## How high its knobs are, and where a spell takes it to be.
const LINE := 0.06       ## How wide the line it draws is (m).
const KEPT := 6000       ## How many strokes of its line it keeps: the oldest go first.
const SHELL := Color(0.2, 0.62, 0.5)
const SKIN := Color(0.62, 0.74, 0.4)
const NOSE := Color(1.0, 0.35, 0.3)
const TAIL := Color(0.9, 0.9, 0.95)
const LEFT := Color(0.35, 0.6, 1.0)
const RIGHT := Color(0.4, 0.9, 0.45)

enum Does { STEP, LEFT, RIGHT, HOME }

static var _stroke: Mesh
static var _inks := {}  ## Hue step -> the material strokes of that hue are drawn in.

var turn := 30.0    ## The angle it turns by (degrees): a twelfth of a turn.
var stride := 0.15  ## How far one step takes it (m).
var bounds := Rect2()  ## The floor it keeps to, as its parent has it (x and z). A step that would take it off that floor it does not take. Unset: it goes anywhere.

var heading := 0.0  ## Which way it looks, in degrees: 0 is east (+X), and more is further to the left.
var steps := 0      ## How many steps it has taken since it was last at home.
var strokes := 0    ## How many strokes there are in its line.

var _todo: Array[int] = []  ## The prods it has still to act on, oldest first.
var _doing := -1       ## What it is doing now, or -1.
var _frames := 0       ## How long it has been at that.
var _from := Vector3.ZERO
var _from_heading := 0.0
var _home := Vector3.ZERO
var _home_heading := 0.0
var _trail: Node3D
var _drawn := 0  ## How many strokes it has ever drawn: the ink changes as that goes up.
var _nose: Node3D
var _tail: Node3D
var _left: Node3D
var _right: Node3D


func _ready() -> void:
	add_to_group(Things.GROUP)
	sync_to_physics = false
	_home = position
	_home_heading = heading
	rotation.y = deg_to_rad(heading - 90.0)

	var s := Sculpt.new(91)
	# A domed shell of six sides on a paler rim, a head, and four feet.
	s.prism(Vector2.ZERO, 0.3, 0.05, 0.09, SKIN.darkened(0.2), 6)
	s.cut(Vector2.ZERO, [Vector2(0.27, 0.09), Vector2(0.24, 0.17), Vector2(0.13, 0.24), Vector2(0.0, 0.26)], SHELL, 6, "stone")
	s.box(Vector3(0.0, 0.1, -0.33), Vector3(0.12, 0.09, 0.14), SKIN)
	for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
		s.box(Vector3(corner.x * 0.21, 0.04, corner.y * 0.17), Vector3(0.1, 0.08, 0.12), SKIN)
	s.prism(Vector2(0.0, 0.0), 0.02, 0.0, 0.05, Color(1.0, 0.95, 0.6), 4, 0.0, "glow")  # the nib of the pen
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = s.mesh()
	add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = 0.28
	shape.height = 0.26
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = 0.13
	add_child(collider)

	_nose = _add_knob("Nose", Vector3(0.0, KNOBS, -0.3), NOSE)
	_tail = _add_knob("Tail", Vector3(0.0, KNOBS, 0.3), TAIL)
	_left = _add_knob("Left", Vector3(-0.26, KNOBS, 0.0), LEFT)
	_right = _add_knob("Right", Vector3(0.26, KNOBS, 0.0), RIGHT)

	_trail = Node3D.new()
	_trail.name = "Trail"
	_trail.top_level = true  # what is drawn stays where it was drawn
	add_child(_trail)
	_trail.global_transform = Transform3D.IDENTITY


func nose() -> Node3D:
	return _nose


func tail() -> Node3D:
	return _tail


func left() -> Node3D:
	return _left


func right() -> Node3D:
	return _right


## Whether it has nothing left to do.
func idle() -> bool:
	return _doing < 0 and _todo.is_empty()


func _physics_process(_delta: float) -> void:
	if _doing < 0:
		if _todo.is_empty():
			return
		_doing = _todo.pop_front()
		_frames = 0
		_from = position
		_from_heading = heading
		if _doing == Does.STEP:
			var to := position + Vector3(cos(deg_to_rad(heading)), 0.0, -sin(deg_to_rad(heading))) * stride
			if bounds.has_area() and not bounds.has_point(Vector2(to.x, to.z)):
				_doing = -1  # the edge of its floor: it stays where it is
				return
			_begin_stroke()
	_frames += 1
	match _doing:
		Does.STEP:
			var ahead := Vector3(cos(deg_to_rad(heading)), 0.0, -sin(deg_to_rad(heading)))
			position = _from + ahead * stride * minf(1.0, float(_frames) / STEP_FRAMES)
			_draw_stroke()
			if _frames >= STEP_FRAMES:
				steps += 1
				_doing = -1
		Does.LEFT, Does.RIGHT:
			var way := 1.0 if _doing == Does.LEFT else -1.0
			heading = _from_heading + way * turn * minf(1.0, float(_frames) / TURN_FRAMES)
			if _frames >= TURN_FRAMES:
				heading = fposmod(_from_heading + way * turn, 360.0)
				_doing = -1
		Does.HOME:
			if _frames == 1:
				for stroke in _trail.get_children():
					stroke.queue_free()
				strokes = 0
				steps = 0
			if _frames >= HOME_FRAMES:
				position = _home
				heading = _home_heading
				_doing = -1
	rotation.y = deg_to_rad(heading - 90.0)


## A prod: it is told what to do by where the prod comes from, and does it
## when it has done what it was told before.
func magic_impulse(velocity: Vector3) -> void:
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	if flat.length() < 0.000001:
		return
	# The spell took its aim from where the knobs are now, so the prod is read against how the turtle is turned now,
	# even partway through a turn, and whatever it has still to do.
	var ahead := -global_basis.z
	ahead = Vector3(ahead.x, 0.0, ahead.z).normalized()
	var along := flat.normalized().dot(ahead)
	var across := flat.normalized().dot(Vector3(ahead.z, 0.0, -ahead.x))  # to its left
	if absf(along) >= absf(across):
		_todo.append(Does.STEP if along > 0.0 else Does.HOME)
	else:
		_todo.append(Does.LEFT if across > 0.0 else Does.RIGHT)


func magic_center() -> Vector3:
	return to_global(Vector3(0.0, KNOBS, 0.0))


func magic_mass() -> float:
	return 20.0


func magic_color() -> Color:
	return SHELL


## It goes its own way: a bond does not move it, and what is bound to it
## is carried along.
func magic_planted() -> void:
	pass


## It plants its feet: to a spell it is always standing still.
func magic_velocity() -> Vector3:
	return Vector3.ZERO


func _add_knob(knob_name: String, at: Vector3, color: Color) -> Node3D:
	var knob := Knob.new()
	knob.name = knob_name
	knob.color = color
	knob.position = at
	add_child(knob)
	return knob


func _begin_stroke() -> void:
	if _stroke == null:
		var box := BoxMesh.new()
		box.size = Vector3.ONE
		_stroke = box
	var hue := (_drawn / 6) % 64
	if not _inks.has(hue):
		var ink := StandardMaterial3D.new()
		ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ink.albedo_color = Color.from_hsv(hue / 64.0, 0.55, 1.0)
		_inks[hue] = ink
	var stroke := MeshInstance3D.new()
	stroke.mesh = _stroke
	stroke.material_override = _inks[hue]
	stroke.layers = 2  # lit by nothing: it shows by itself, like what the hall keeps out of the sun
	_trail.add_child(stroke)
	_drawn += 1
	strokes += 1
	if _trail.get_child_count() > KEPT:
		_trail.get_child(0).queue_free()
	_draw_stroke()


## Stretches the stroke being drawn from where the step began to where the turtle is now.
func _draw_stroke() -> void:
	var stroke := _trail.get_child(_trail.get_child_count() - 1) as MeshInstance3D
	var a: Vector3 = get_parent().to_global(_from) if get_parent() is Node3D else _from
	var b := global_position
	var long := maxf(a.distance_to(b), 0.001)
	stroke.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(heading)), (a + b) / 2.0 + Vector3(0.0, 0.012, 0.0))
	stroke.scale = Vector3(long + LINE, 0.012, LINE)
