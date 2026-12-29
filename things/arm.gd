extends AnimatableBody3D
## The arm of a statue: a beam that turns about the statue's upright axis.
## What it points at is what the statue indicates. The statue sets it up
## and reads it; the arm only turns.
##
## It is a thing of its own, so it can be pointed at and shoved. A shove
## turns it as far as the shove goes sideways to it, so a pull swings it
## round to point at whoever pulls and a push swings it away; a shove along
## it does nothing. It turns freely and then settles on the nearest of its
## stops, so that it can be lined up from a distance.
##
## It can be seen and aimed at, but nothing bumps into it or stands on it:
## whatever the statue draws in would otherwise land on its arm.
##
## This node sits at the pivot. The beam points along local -Z, tipped by
## [member pitch].

const Things := preload("res://magic/things.gd")
const Flat := preload("res://tower/flat.gd")

const LENGTH := 1.6
const THICKNESS := 0.16
const SHOULDER := 0.2  ## From the pivot to where the beam begins (m).
const STOP := deg_to_rad(30.0)  ## It comes to rest on multiples of this.
const RESPONSE := 0.6   ## How much of a shove's sideways speed becomes turning.
const DAMPING := 3.0    ## How fast the turning dies away (1/s).
const SETTLE_SPEED := 1.5  ## How fast it eases onto a stop (rad/s).
const COLOR := Color(0.36, 0.36, 0.4)
const LAYER := 2  ## Not the layer bodies collide on. A gaze or an aim finds every layer.

var pitch := 0.0  ## How far the beam tips up from level (rad); negative is down.

var _tilt := Node3D.new()  # made here so the statue can hang its beam of light on it
var _yaw := 0.0   ## Which way it points (rad). Kept here: read back from the node it is less exact.
var _spin := 0.0  ## rad/s, positive is counter-clockwise from above.
var _settling := false


func _ready() -> void:
	add_to_group(Things.GROUP)
	sync_to_physics = false
	collision_layer = LAYER
	collision_mask = 0
	_yaw = rotation.y
	_tilt.rotation.x = pitch
	add_child(_tilt)

	var size := Vector3(THICKNESS, THICKNESS, LENGTH)
	var along := Vector3(0.0, 0.0, -(SHOULDER + LENGTH / 2.0))
	var box := BoxMesh.new()
	box.size = size
	var material := Flat.new()
	material.albedo_color = COLOR
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = along
	_tilt.add_child(mesh)

	# The collider is a direct child, as a body needs, laid along the beam.
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.transform = Transform3D(Basis(Vector3.RIGHT, pitch), Vector3.ZERO).translated_local(along)
	add_child(collider)

	var hub := CylinderMesh.new()
	hub.top_radius = 0.14
	hub.bottom_radius = 0.14
	hub.height = 0.24
	var hub_mesh := MeshInstance3D.new()
	hub_mesh.mesh = hub
	hub_mesh.material_override = material
	add_child(hub_mesh)


func _physics_process(delta: float) -> void:
	if _spin != 0.0:
		_yaw += _spin * delta
		_spin *= exp(-DAMPING * delta)
		if absf(_spin) < 0.05:
			_spin = 0.0
			_settling = true
	elif _settling:
		var stop := roundf(_yaw / STOP) * STOP
		_yaw = move_toward(_yaw, stop, SETTLE_SPEED * delta)
		_settling = _yaw != stop
	else:
		return
	rotation.y = _yaw


## The node the beam hangs on: at the pivot, looking along the arm.
func tilt() -> Node3D:
	return _tilt


## Which way it points, turned from straight ahead of the statue (rad).
func yaw() -> float:
	return _yaw


## Whether it is turning or easing onto a stop.
func moving() -> bool:
	return _spin != 0.0 or _settling


func magic_center() -> Vector3:
	return _tilt.to_global(Vector3(0.0, 0.0, -(SHOULDER + LENGTH / 2.0)))


## Turns a shove at the middle of the beam into turning about the pivot.
func magic_impulse(velocity: Vector3) -> void:
	var out := magic_center() - global_position
	out.y = 0.0
	_spin += (out.z * velocity.x - out.x * velocity.z) / out.length_squared() * RESPONSE
	_settling = false
