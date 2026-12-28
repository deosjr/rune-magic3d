extends AnimatableBody3D
## A heavy box on rails. It goes one way only, along its rails, and nothing
## but magic moves it: it cannot be carried, and walking into it does
## nothing. A shove gives it the part of its push that lies along the rails.
##
## The rails run over humps. The box rides up a hump on its leading edge,
## level all the while, and comes down the other side once its trailing
## edge is over the top. So a shove has to give it enough to climb a hump,
## and one that falls short slides back to where it stood. Shoves do not add
## up: by the time the next is said, it is at rest at the bottom again.
##
## It moves by its own reckoning, as a door does, and not by the physics
## engine's: that keeps what a given shove does the same every time.
##
## The rails run along the X of whatever it is a child of. The node is at
## the middle of the box. It draws its rails, humps and buffer as well as
## itself; whoever adds it makes the humps and the buffer solid.

const Things := preload("res://magic/things.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const GRAVITY := 9.8
const STILL := 0.02  ## Slower than this (m/s) with nothing to move it, it stops.
const BAND := Color(0.14, 0.14, 0.16)
const STUD := Color(0.34, 0.34, 0.38)
const BANDS: Array[float] = [-0.3, 0.3]  ## Where its iron bands go round it, as parts of its height from its middle.
const GAUGE := 0.64  ## How far apart its two rails are (m).
const SKID := 0.1    ## How high the skids it rides on are.
const POST := 0.1    ## How thick the timbers of its frame are.
const RAIL := 0.12   ## And how high the ones along the top and the foot of each side.
const LID := 0.03
const PROUD := 0.012  ## How far the iron stands out from the wood.

var size := Vector3(1.4, 2.0, 1.0)
var mass := 960.0  ## What it weighs (kg): a shove moves it by that.
var color := Color(0.34, 0.22, 0.13)
var friction := 0.2  ## How hard the rails hold it back: low enough that it slides down a hump it did not clear.
var ends := Vector2(-10.0, 10.0)  ## How far along the rails its middle can go, either way.
var humps: Array[float] = []     ## Where along the rails each hump has its top.
var hump := Vector2(1.5, 0.3)    ## How long a hump is, foot to foot, and how high.
var buffers: Array[bool] = [true, false]  ## Whether a buffer stands at each end of the rails; an end without one is against a wall.

var speed := 0.0  ## Along the rails (m/s).

var _floor := 0.0  ## How high its middle is on level rails.


func _ready() -> void:
	add_to_group(Things.GROUP)
	sync_to_physics = false
	_floor = position.y

	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _body()
	add_child(body)
	# The rails stay where they are: they are drawn where the box stands when it is made.
	var track := MeshInstance3D.new()
	track.name = "Track"
	track.mesh = _track()
	track.top_level = true
	add_child(track)
	var rails: Node3D = get_parent()
	track.global_transform = Transform3D(rails.global_basis, rails.to_global(Vector3(0.0, _floor - size.y / 2.0, position.z)))


func _physics_process(delta: float) -> void:
	var slope := (_lift_at(position.x + 0.01) - _lift_at(position.x - 0.01)) / 0.02
	var on_top := slope == 0.0 and _lift_at(position.x) > 0.0
	var pull := -GRAVITY * slope / (1.0 + slope * slope)
	# Across the top of a hump nothing holds it back: what gets up comes down the other side.
	var grip := 0.0 if on_top else friction * GRAVITY / sqrt(1.0 + slope * slope)
	if absf(speed) < STILL and absf(pull) <= grip:
		speed = 0.0
	else:
		speed = move_toward(speed + pull * delta, 0.0, grip * delta)
	var to := position.x + speed * delta
	if to < ends.x or to > ends.y:
		to = clampf(to, ends.x, ends.y)
		speed = 0.0  # against the end of its rails
	position.x = to
	position.y = _floor + _lift_at(to)


## How far above level rails the box stands with its middle at [param x]:
## as high as the highest point of a hump under it.
func _lift_at(x: float) -> float:
	var lift := 0.0
	for top: float in humps:
		var clear := maxf(0.0, absf(x - top) - size.x / 2.0)  # from the top of the hump to the nearest edge of the box
		lift = maxf(lift, hump.y * clampf(1.0 - clear / (hump.x / 2.0), 0.0, 1.0))
	return lift


func magic_mass() -> float:
	return mass


func magic_color() -> Color:
	return color


func magic_impulse(velocity: Vector3) -> void:
	var rails: Vector3 = get_parent().global_basis.x.normalized() if get_parent() is Node3D else Vector3.RIGHT
	speed += velocity.dot(rails)


func magic_velocity() -> Vector3:
	var rails: Vector3 = get_parent().global_basis.x.normalized() if get_parent() is Node3D else Vector3.RIGHT
	return rails * speed


## The box: boards in a frame of timber, braced and bound with iron, on two
## skids that ride the rails.
func _body() -> Mesh:
	var s := Sculpt.new(73)
	var half := size / 2.0
	var foot := -half.y + SKID  # where the box begins, above its skids
	var top := half.y - LID
	var timber := color.darkened(0.25)
	for z: float in [-GAUGE / 2.0, GAUGE / 2.0]:
		s.slab_xy(PackedVector2Array([Vector2(-half.x, foot), Vector2(half.x, foot), Vector2(half.x - 0.1, -half.y + 0.015),
				Vector2(-half.x + 0.1, -half.y + 0.015)]), z - 0.07, z + 0.07, s.vary(timber, 0.02))
		s.block(Vector3(-half.x + 0.1, -half.y, z - 0.05), Vector3(half.x - 0.1, -half.y + 0.015, z + 0.05), BAND)
	# What shows between the boards, and a post at each corner.
	s.block(Vector3(-half.x + 0.05, foot, -half.z + 0.05), Vector3(half.x - 0.05, top, half.z - 0.05), color.darkened(0.6))
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			s.block(Vector3(x * half.x, foot, z * half.z), Vector3(x * (half.x - POST), top, z * (half.z - POST)), s.vary(timber, 0.02))
	for turn in 4:
		s.push(Transform3D(Basis(Vector3.UP, turn * PI / 2.0), Vector3.ZERO))
		if turn % 2 == 0:
			_side(s, size.x, half.z, foot, top, timber, turn == 0)
		else:
			_side(s, size.z, half.x, foot, top, timber, turn == 1)
		s.pop()
	# The lid: boards along it.
	var boards := 4
	for i in boards:
		var from := -half.z + i * size.z / boards
		s.block(Vector3(-half.x, top, from + (0.0 if i == 0 else 0.005)), Vector3(half.x, half.y, from + size.z / boards
				- (0.0 if i == boards - 1 else 0.005)), s.vary(color, 0.035))
	s.block(Vector3(-half.x + 0.01, top - 0.01, -half.z + 0.01), Vector3(half.x - 0.01, half.y - 0.01, half.z - 0.01), color.darkened(0.6))
	return s.mesh()


## One side of the box, [param wide], seen from in front of it: it faces +Z,
## [param deep] from the middle of the box.
func _side(s: Sculpt, wide: float, deep: float, foot: float, top: float, timber: Color, leans_right: bool) -> void:
	var left := -wide / 2.0 + POST
	var right := wide / 2.0 - POST
	for y: float in [foot, top - RAIL]:
		s.block(Vector3(left, y, deep - 0.05), Vector3(right, y + RAIL, deep - 0.012), s.vary(timber, 0.02))
	var boards := maxi(2, roundi((right - left) / 0.24))
	var board := (right - left) / boards
	for i in boards:
		s.block(Vector3(left + i * board + 0.006, foot + RAIL, deep - 0.06),
				Vector3(left + (i + 1) * board - 0.006, top - RAIL, deep - 0.035), s.vary(color, 0.035))
	var lean := 1.0 if leans_right else -1.0
	s.bar(Vector3(lean * (left + 0.07), foot + RAIL + 0.05, deep - 0.024), Vector3(lean * (right - 0.07), top - RAIL - 0.05, deep - 0.024),
			Vector2(0.11, 0.022), s.vary(timber, 0.02))
	for band: float in BANDS:
		var y := band * size.y
		s.block(Vector3(-wide / 2.0 - PROUD, y - 0.045, deep - 0.01), Vector3(wide / 2.0 + PROUD, y + 0.045, deep + PROUD), BAND)
		var studs := maxi(2, roundi(wide / 0.3))
		for i in studs + 1:
			s.box(Vector3(lerpf(-wide / 2.0 + 0.05, wide / 2.0 - 0.05, float(i) / studs), y, deep + PROUD),
					Vector3(0.034, 0.034, 0.016), STUD, "metal")


## What the box runs on: two rails on sleepers, a planked ramp up each side
## of each hump with the rails carried over it, and a buffer at an end that
## is not against a wall. It is drawn along X from where the rails begin,
## with the floor at nothing and the middle of the rails at nothing across.
func _track() -> Mesh:
	var s := Sculpt.new(74)
	var from := ends.x - size.x / 2.0
	var to := ends.y + size.x / 2.0
	var half := size.z / 2.0
	var timber := color.darkened(0.3)
	var sleeper := from + 0.3
	while sleeper < to - 0.1:
		s.block(Vector3(sleeper - 0.07, 0.0, -half + 0.06), Vector3(sleeper + 0.07, 0.02, half - 0.06), s.vary(timber, 0.03))
		sleeper += 0.6
	for z: float in [-GAUGE / 2.0, GAUGE / 2.0]:
		s.block(Vector3(from, 0.0, z - 0.03), Vector3(to, 0.04, z + 0.03), BAND)
	for top: float in humps:
		s.slab_xy(PackedVector2Array([Vector2(top - hump.x / 2.0, 0.0), Vector2(top + hump.x / 2.0, 0.0), Vector2(top, hump.y)]),
				-half + 0.01, half - 0.01, timber.darkened(0.2))
		for side: float in [-1.0, 1.0]:
			var low := Vector3(top + side * hump.x / 2.0, 0.0, 0.0)
			var high := Vector3(top, hump.y, 0.0)
			var planks := 3
			for i in planks:
				s.bar(low.lerp(high, (i + 0.04) / planks), low.lerp(high, (i + 0.96) / planks), Vector2(0.03, size.z),
						s.vary(color.lightened(0.12), 0.03))
			var lift := Vector3(0.0, 0.03, 0.0)
			for z: float in [-GAUGE / 2.0, GAUGE / 2.0]:
				s.bar(low + lift + Vector3(0.0, 0.0, z), high + lift + Vector3(0.0, 0.0, z), Vector2(0.03, 0.06), BAND)
	for end in 2:
		if not buffers[end]:
			continue
		var face := from if end == 0 else to  # where the box comes up against it
		var back := -1.0 if end == 0 else 1.0
		for z: float in [-GAUGE / 2.0, GAUGE / 2.0]:
			s.block(Vector3(face + back * 0.03, 0.0, z - 0.07), Vector3(face + back * 0.15, 0.5, z + 0.07), s.vary(timber, 0.02))
			s.box(Vector3(face, 0.37, z), Vector3(0.016, 0.12, 0.12), BAND)
		s.block(Vector3(face, 0.28, -half), Vector3(face + back * 0.12, 0.46, half), s.vary(color, 0.03))
	return s.mesh()
