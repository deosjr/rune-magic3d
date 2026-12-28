extends RigidBody3D
## A mote: a speck of bright dust that hangs in the air. It has no spell and
## no gem and does nothing by itself: it goes where spells shove it, and the
## air slows it down again. A few grams, so the least mana moves it.
##
## Motes pass through each other, and through you. Walls and pillars stop
## them.

const Things := preload("res://magic/things.gd")

const RADIUS := 0.07
const DRAG := 0.3       ## How fast the air slows it: it loses this part of its speed each second.
const LAYER := 2        ## Where motes are, for what bumps into what: they meet the hall and not each other.

static var _cut: Mesh
static var _stuff := {}  ## Colour -> the one material every mote of that colour is drawn in.

var color := Color(0.8, 0.9, 1.0)

var _shoved := Vector3.ZERO  ## The velocity spells have given it in this physics frame, which its body does not show yet.
var _shoved_in := -1         ## That frame.


func _ready() -> void:
	add_to_group(Things.GROUP)
	gravity_scale = 0.0
	lock_rotation = true
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = DRAG
	collision_layer = LAYER
	collision_mask = 1
	var bounce := PhysicsMaterial.new()
	bounce.bounce = 0.6
	bounce.friction = 0.0
	physics_material_override = bounce
	var shape := SphereShape3D.new()
	shape.radius = RADIUS
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

	if _cut == null:
		# A sphere with four sides and two rings is an octahedron: a cut speck.
		var stone := SphereMesh.new()
		stone.radius = RADIUS
		stone.height = RADIUS * 2.4
		stone.radial_segments = 4
		stone.rings = 1
		_cut = stone
	if not _stuff.has(color):
		var lit := StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = color
		_stuff[color] = lit
	var speck := MeshInstance3D.new()
	speck.mesh = _cut
	speck.material_override = _stuff[color]
	add_child(speck)


func magic_mass() -> float:
	return mass


func magic_color() -> Color:
	return color


func magic_impulse(velocity: Vector3) -> void:
	apply_central_impulse(velocity * mass)
	if Engine.get_physics_frames() != _shoved_in:
		_shoved = Vector3.ZERO
		_shoved_in = Engine.get_physics_frames()
	_shoved += velocity


## How it is moving, shoves of this very moment counted in: a second spell
## in the same moment goes by this.
func magic_velocity() -> Vector3:
	return linear_velocity + (_shoved if Engine.get_physics_frames() == _shoved_in else Vector3.ZERO)
