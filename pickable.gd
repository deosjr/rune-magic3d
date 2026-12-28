extends RigidBody3D
## A physics object the player can carry and spells can shove around.

const Things := preload("res://magic/things.gd")

var holder: Node3D  ## Whoever is carrying this, or null.
var liftable := true  ## Whether a hand can pick it up. If not, a click on it reads what is written on it.
var color := Color(0.9, 0.9, 0.95)  ## What it looks like; a mark that stands for it is drawn in this.

## How hard the air holds it back: what it loses in speed each second, at a
## metre a second, and four times that at two. Nothing for a thing as dense
## as a cube of stone; something that flies has it.
var drag := 0.0

var _shoved := Vector3.ZERO  ## The velocity spells have given it in this physics frame, which its body does not show yet.
var _shoved_in := -1         ## That frame.


## Its mass, the body's own, is in kilograms: ten unless it is given another.
func _init() -> void:
	mass = 10.0


func _ready() -> void:
	add_to_group(Things.GROUP)
	continuous_cd = true  # a light one, shoved hard, must not pass through a wall


func _physics_process(_delta: float) -> void:
	if drag > 0.0 and holder == null:
		apply_central_force(-linear_velocity * linear_velocity.length() * drag * mass)


func magic_mass() -> float:
	return mass


func magic_color() -> Color:
	return color


func magic_impulse(velocity: Vector3) -> void:
	if holder != null:
		holder.drop()  # a spell takes it out of their hands
	sleeping = false
	apply_central_impulse(velocity * mass)
	if Engine.get_physics_frames() != _shoved_in:
		_shoved = Vector3.ZERO
		_shoved_in = Engine.get_physics_frames()
	_shoved += velocity


## How it is moving, shoves of this very moment counted in: a second spell
## in the same moment goes by this.
func magic_velocity() -> Vector3:
	return linear_velocity + (_shoved if Engine.get_physics_frames() == _shoved_in else Vector3.ZERO)
