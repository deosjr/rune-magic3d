extends Area3D
## A ring to be found: a gemstone turning in the air over where it lies.
## Whoever walks into it and has fingers for rings gets it on the finger it
## belongs to, and it is gone from here. It is nothing to the magic system.

const Rings := preload("res://magic/rings.gd")
const Flat := preload("res://tower/flat.gd")

const HOVER := 1.15  ## How high the gem turns, above this node (m).

var ring := Rings.HAND  ## Which ring it is: the place on the hands it goes to.
var fill_time := Rings.FILL_TIME  ## How long it takes to fill from empty (s). Rings.QUICK makes it a quick one.

var _gem: MeshInstance3D
var _age := 0.0


func _ready() -> void:
	var stone := StandardMaterial3D.new()
	stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stone.albedo_color = Rings.COLORS[ring]
	var cut := SphereMesh.new()
	cut.radius = 0.13
	cut.height = 0.34
	cut.radial_segments = 4
	cut.rings = 1
	_gem = MeshInstance3D.new()
	_gem.mesh = cut
	_gem.material_override = stone
	_gem.position.y = HOVER
	add_child(_gem)
	var band := TorusMesh.new()
	band.inner_radius = 0.1
	band.outer_radius = 0.13
	var metal := Flat.new()
	metal.albedo_color = Color(0.86, 0.64, 0.26)
	metal.metallic = 0.85
	metal.roughness = 0.35
	var hoop := MeshInstance3D.new()
	hoop.mesh = band
	hoop.material_override = metal
	hoop.position.y = -0.19
	_gem.add_child(hoop)
	var glow := OmniLight3D.new()
	glow.light_color = Rings.COLORS[ring]
	glow.light_energy = 1.2
	glow.omni_range = 4.0
	glow.position.y = HOVER
	add_child(glow)

	var shape := SphereShape3D.new()
	shape.radius = 0.7
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = HOVER - 0.2
	add_child(collider)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_age += delta
	_gem.rotation.y = _age * 1.4
	_gem.position.y = HOVER + 0.06 * sin(_age * 2.0)


func _on_body_entered(body: Node3D) -> void:
	var rings: Variant = body.get("rings")
	if rings is Rings and not rings.owned[ring]:
		rings.find(ring, fill_time)
		queue_free()
