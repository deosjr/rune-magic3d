extends AnimatableBody3D
## A hinged door: the goal of each room. It swings one way only, so it has to
## be shoved away from one side or toward you from the other.
##
## The node sits at the hinge, at floor level; the panel extends along local +X.
## Nothing but magic moves it.
##
## A door can have a bar across it. Then a shove only opens it if the bar is
## shoved out of its brackets in the same moment; otherwise the door rattles
## and stays shut.
##
## A door can be heavy: stone where the others are wood, or iron. It takes
## that much more mana to swing as far, and it sits in a catch: a shove with
## less than about a mana for every twelve kilograms of it only rattles it,
## the harder the nearer it came.

const Things := preload("res://magic/things.gd")
const Flat := preload("res://tower/flat.gd")

const WIDTH := 1.2
const HEIGHT := 2.2
const THICKNESS := 0.12
const MAX_ANGLE := deg_to_rad(100.0)
const RESPONSE := 0.25  ## How much of a spell's shove turns into swing.
const DAMPING := 2.5
const TOP_SPEED := 8.0  ## However hard it is shoved, it swings no faster (rad/s).
const CATCH := 3.04  ## How fast a shove has to set a heavy door swinging to get it out of its catch (rad/s): what a mana for every twelve kilograms of it does, from straight in front.
const STONE := Color(0.42, 0.42, 0.46)
const IRON := Color(0.2, 0.21, 0.25)
const WOOD_MASS := 10.0   ## What a wooden door weighs (kg). A heavier one is stone, and sits in a catch.
const IRON_MASS := 100.0  ## From this mass up a door is iron.

const RATTLE_TIME := 0.3   ## How long a barred door shakes when shoved (s).
const RATTLE := deg_to_rad(4.0)

## +1 opens toward local -Z, -1 toward local +Z.
var opens := 1
var bar: Node3D  ## What bars it, if anything: a thing with shoved_in(frame), release() and released.
var mass := WOOD_MASS  ## What it weighs (kg): a shove swings it by that.

var _angle := 0.0     ## 0 is closed, MAX_ANGLE fully open.
var _speed := 0.0     ## rad/s, positive is opening.
var _closed_yaw := 0.0
var _held := 0.0        ## A shove waiting to see whether the bar came up with it.
var _held_frame := -10
var _rattle := 0.0      ## Time left of a shake (s).
var _shake := 1.0       ## How hard that shake is, 0 to 1.


func _ready() -> void:
	add_to_group(Things.GROUP)
	sync_to_physics = false
	_closed_yaw = rotation.y

	var size := Vector3(WIDTH, HEIGHT, THICKNESS)
	var offset := Vector3(WIDTH / 2.0, HEIGHT / 2.0, 0.0)

	var box := BoxMesh.new()
	box.size = size
	var material := Flat.new()
	# A heavy one is stone, a very heavy one iron.
	material.albedo_color = Color(0.5, 0.3, 0.15) if mass <= WOOD_MASS else (STONE if mass < IRON_MASS else IRON)
	if mass >= IRON_MASS:
		material.metallic = 0.7
		material.roughness = 0.45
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
	if _held != 0.0 and Engine.get_physics_frames() > _held_frame:
		# The shove landed last frame: by now the bar has been shoved too, or not.
		if is_instance_valid(bar) and bar.shoved_in(_held_frame):
			bar.release()
			_speed += _held
		else:
			_rattle = RATTLE_TIME
			_shake = 1.0
		_held = 0.0
	if _rattle > 0.0:
		_rattle = maxf(_rattle - delta, 0.0)
		rotation.y = _closed_yaw + opens * (_angle
				+ RATTLE * _shake * sin(TAU * 3.0 * _rattle / RATTLE_TIME))
	if _speed == 0.0:
		return
	_speed = clampf(_speed, -TOP_SPEED, TOP_SPEED)
	_angle += _speed * delta
	_speed *= exp(-DAMPING * delta)
	if _angle <= 0.0 or _angle >= MAX_ANGLE or absf(_speed) < 0.01:
		_angle = clampf(_angle, 0.0, MAX_ANGLE)
		_speed = 0.0
	rotation.y = _closed_yaw + opens * _angle


func magic_center() -> Vector3:
	return to_global(Vector3(WIDTH / 2.0, HEIGHT / 2.0, 0.0))


func magic_mass() -> float:
	return mass


## Turns a shove at the middle of the panel into swing around the hinge.
func magic_impulse(velocity: Vector3) -> void:
	var arm := magic_center() - global_position
	arm.y = 0.0
	var spin := (arm.z * velocity.x - arm.x * velocity.z) / arm.length_squared()
	if is_instance_valid(bar) and not bar.released:
		_held += opens * spin * RESPONSE
		_held_frame = Engine.get_physics_frames()
		return
	if mass > WOOD_MASS and _angle == 0.0 and opens * spin * RESPONSE < CATCH:
		_rattle = RATTLE_TIME  # not hard enough to leave its catch
		_shake = clampf(opens * spin * RESPONSE / CATCH, 0.2, 1.0)
		return
	_speed += opens * spin * RESPONSE


func is_open() -> bool:
	return _angle > deg_to_rad(60.0)
