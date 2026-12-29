extends Node3D
## The ground under everything, as a thing a spell can name.
##
## It is no part of any room. It is the one earth, whose middle lies a
## long way straight down, so that away from it is up wherever you stand,
## toward it is down, and round the line of sight to it is level. It can
## be shoved like anything else, and is so heavy that nothing comes of it.
## It can be bound to, and what is bound to it stays where it is. It cannot
## be seen, pointed at or written on.

const Things := preload("res://magic/things.gd")

const DEPTH := 6371000.0  ## How far down its middle is (m).
const MASS := 5.97e24     ## Its mass (kg).
const SHOWN := 1.2        ## How far under a thing the ground is drawn to be, for a spell that comes out of it (m).


func _ready() -> void:
	add_to_group(Things.GROUP)
	global_position = Vector3(0.0, -DEPTH, 0.0)


func magic_mass() -> float:
	return MASS


## Straight under whatever looks for it.
func magic_point_toward(pos: Vector3) -> Vector3:
	return pos + Vector3.DOWN * SHOWN


func magic_color() -> Color:
	return Color(0.62, 0.5, 0.36)
