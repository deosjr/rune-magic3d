extends RigidBody3D
## A physics object the player can carry and spells can shove around.

const Things := preload("res://magic/things.gd")

var holder: Node3D  ## Whoever is carrying this, or null.


func _ready() -> void:
	add_to_group(Things.GROUP)


func magic_impulse(velocity: Vector3) -> void:
	if holder != null:
		holder.drop()  # a spell takes it out of their hands
	sleeping = false
	apply_central_impulse(velocity * mass)
