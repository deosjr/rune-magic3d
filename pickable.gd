extends RigidBody3D
## A physics object the player can carry and spells can shove around.

const Things := preload("res://magic/things.gd")

var holder: Node3D  ## Whoever is carrying this, or null.
var color := Color(0.9, 0.9, 0.95)  ## What it looks like; a mark that stands for it is drawn in this.


func _ready() -> void:
	add_to_group(Things.GROUP)


func magic_color() -> Color:
	return color


func magic_impulse(velocity: Vector3) -> void:
	if holder != null:
		holder.drop()  # a spell takes it out of their hands
	sleeping = false
	apply_central_impulse(velocity * mass)
