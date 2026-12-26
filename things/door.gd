extends AnimatableBody3D
## A hinged door: the goal of each room. It swings one way only, so it has to
## be shoved away from one side or toward you from the other.
##
## The node sits at the hinge, at floor level; the panel extends along local +X.
## Nothing but magic moves it.

const Things := preload("res://magic/things.gd")

const WIDTH := 1.2
const HEIGHT := 2.2
const THICKNESS := 0.12
const MAX_ANGLE := deg_to_rad(100.0)
const RESPONSE := 0.25  ## How much of a spell's shove turns into swing.
const DAMPING := 2.5

## +1 opens toward local -Z, -1 toward local +Z.
var opens := 1

var _angle := 0.0     ## 0 is closed, MAX_ANGLE fully open.
var _speed := 0.0     ## rad/s, positive is opening.
var _closed_yaw := 0.0


func _ready() -> void:
	add_to_group(Things.GROUP)
	sync_to_physics = false
	_closed_yaw = rotation.y

	var size := Vector3(WIDTH, HEIGHT, THICKNESS)
	var offset := Vector3(WIDTH / 2.0, HEIGHT / 2.0, 0.0)

	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.5, 0.3, 0.15)
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = offset
	add_child(mesh)

	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = offset
	add_child(collider)


func _physics_process(delta: float) -> void:
	if _speed == 0.0:
		return
	_angle += _speed * delta
	_speed *= exp(-DAMPING * delta)
	if _angle <= 0.0 or _angle >= MAX_ANGLE or absf(_speed) < 0.01:
		_angle = clampf(_angle, 0.0, MAX_ANGLE)
		_speed = 0.0
	rotation.y = _closed_yaw + opens * _angle


func magic_center() -> Vector3:
	return to_global(Vector3(WIDTH / 2.0, HEIGHT / 2.0, 0.0))


## Turns a shove at the middle of the panel into swing around the hinge.
func magic_impulse(velocity: Vector3) -> void:
	var arm := magic_center() - global_position
	arm.y = 0.0
	var spin := (arm.z * velocity.x - arm.x * velocity.z) / arm.length_squared()
	_speed += opens * spin * RESPONSE


func is_open() -> bool:
	return _angle > deg_to_rad(60.0)
