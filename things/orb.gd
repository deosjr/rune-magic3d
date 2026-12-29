extends Node3D
## A ball on an arm. The arm pivots where this node is, about this node's
## own up, and holds the ball at its length, so a shove can only carry the
## ball round: the part of it along the circle becomes spin, the rest is
## lost. Left alone it slows down. Put it under a tilted node and its circle
## is tilted. It can be drawn as a bead on a ring instead of a ball on an
## arm; it moves the same either way.
##
## Another orb added to [method ball] goes round this one as this one goes
## round its own pivot.
##
## It can carry a spell. That is not drawn on the ball; reading the orb
## shows it.

const Things := preload("res://magic/things.gd")
const Inscription := preload("res://magic/inscription.gd")
const Flat := preload("res://tower/flat.gd")

const RESPONSE := 0.0625  ## How much of a shove's speed turns into speed round the pivot.
const DAMPING := 2.0      ## How fast spin dies away (1/s).
const ARM_COLOR := Color(0.16, 0.16, 0.2)
const RING_WIDTH := 0.03

var reach := 1.5   ## Length of the arm (m).
var size := 0.2    ## Radius of the ball (m).
var color := Color.WHITE
var spell: Array = []  ## Runes and marks it carries from the start.
var ring := false      ## Whether its circle is drawn as a ring, with no arm.

var _ball := AnimatableBody3D.new()  # made here so things can hang on it before it is in the tree
var _spin := 0.0  ## rad/s round the pivot, positive is counter-clockwise from above.


func _ready() -> void:
	add_to_group(Things.GROUP)

	_ball.name = "Ball"
	_ball.sync_to_physics = false
	_ball.position = Vector3(reach, 0.0, 0.0)
	add_child(_ball)

	var sphere := SphereMesh.new()
	sphere.radius = size
	sphere.height = size * 2.0
	var material := Flat.new()
	material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.mesh = sphere
	mesh.material_override = material
	_ball.add_child(mesh)

	var shape := SphereShape3D.new()
	shape.radius = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	_ball.add_child(collider)

	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = ARM_COLOR
	var track := MeshInstance3D.new()
	track.material_override = dark
	if ring:
		var hoop := TorusMesh.new()
		hoop.inner_radius = reach - RING_WIDTH / 2.0
		hoop.outer_radius = reach + RING_WIDTH / 2.0
		hoop.rings = 96
		track.mesh = hoop
	else:
		var rod := BoxMesh.new()
		rod.size = Vector3(reach, 0.025, 0.025)
		track.mesh = rod
		track.position = Vector3(reach / 2.0, 0.0, 0.0)
	add_child(track)

	if not spell.is_empty():
		var inscription := Inscription.new()
		inscription.name = "Inscription"
		inscription.sockets = spell.size()
		inscription.sealed = true
		inscription.visible = false
		inscription.mark_color = color
		for item: StringName in spell:
			inscription.runes.append(item)
		add_child(inscription)


func _physics_process(delta: float) -> void:
	if _spin == 0.0:
		return
	rotation.y += _spin * delta
	_spin *= exp(-DAMPING * delta)
	if absf(_spin) < 0.001:
		_spin = 0.0


## The ball itself, for hanging another orb on.
func ball() -> Node3D:
	return _ball


## How far round its pivot the ball is, in radians.
func angle() -> float:
	return rotation.y


func magic_center() -> Vector3:
	return _ball.global_position


func magic_color() -> Color:
	return color


## How the ball is moving along its circle.
func magic_velocity() -> Vector3:
	return _along() * _spin * reach


func magic_impulse(velocity: Vector3) -> void:
	if reach > 0.01:
		_spin += RESPONSE * velocity.dot(_along()) / reach


## The way the ball goes when its spin is positive.
func _along() -> Vector3:
	var out := (_ball.global_position - global_position).normalized()
	return global_basis.y.normalized().cross(out)
