extends AnimatableBody3D
## A bar across a door. Shoved, it jumps out of its brackets for a moment
## and drops back. A door it bars only opens if it is shoved in the very
## moment the bar is up; then the bar falls away for good.
##
## It lies along local X, and this node is at its middle.

const Things := preload("res://magic/things.gd")
const Flat := preload("res://tower/flat.gd")

const LENGTH := 1.7
const THICKNESS := 0.14
const HOP := 0.35       ## How high it jumps (m).
const HOP_TIME := 0.35  ## How long a jump takes (s).
const FALL_SPEED := 4.0
const COLOR := Color(0.2, 0.2, 0.24)

var released := false  ## Whether it has fallen away: the door it barred is open.

var _rest := 0.0   ## The height it lies at.
var _hop := 0.0    ## Time left of the jump it is in (s).
var _shoved := -10  ## The physics frame it was last shoved in.


func _ready() -> void:
	add_to_group(Things.GROUP)
	sync_to_physics = false
	_rest = position.y
	var size := Vector3(LENGTH, THICKNESS, THICKNESS)
	var box := BoxMesh.new()
	box.size = size
	var material := Flat.new()
	material.albedo_color = COLOR
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	add_child(mesh)
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)


func _physics_process(delta: float) -> void:
	if released:
		position.y = move_toward(position.y, THICKNESS / 2.0, FALL_SPEED * delta)
	elif _hop > 0.0:
		_hop = maxf(_hop - delta, 0.0)
		position.y = _rest + HOP * sin(PI * (1.0 - _hop / HOP_TIME))


func magic_impulse(_velocity: Vector3) -> void:
	if released:
		return
	_shoved = Engine.get_physics_frames()
	_hop = HOP_TIME


## Whether it was shoved in physics frame [param frame], or the one next to it.
func shoved_in(frame: int) -> bool:
	return absi(_shoved - frame) <= 1


## Lets it fall to the floor, out of the way, for good.
func release() -> void:
	released = true
	collision_layer = 0  # nothing bumps into it or points at it any more
	remove_from_group(Things.GROUP)  # and spells have no more to do with it
