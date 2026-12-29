extends Area3D
## A spellbook to be found: it lies turning in the air over where it was
## left. Whoever walks into it and can take it has a spellbook from then
## on, and it is gone from here. It is nothing to the magic system.

const Flat := preload("res://tower/flat.gd")

const HOVER := 1.15  ## How high it turns, above this node (m).
const LEATHER := Color(0.3, 0.12, 0.1)
const PAGES := Color(0.9, 0.86, 0.72)
const GOLD := Color(1.0, 0.84, 0.45)

var _book: Node3D
var _age := 0.0


func _ready() -> void:
	_book = Node3D.new()
	_book.position.y = HOVER
	_book.rotation.x = deg_to_rad(18.0)
	add_child(_book)
	for part: Array in [[Vector3(0.34, 0.07, 0.44), Vector3.ZERO, LEATHER],
			[Vector3(0.3, 0.05, 0.45), Vector3(0.015, 0.0, 0.0), PAGES],
			[Vector3(0.12, 0.074, 0.12), Vector3.ZERO, GOLD]]:
		var box := BoxMesh.new()
		box.size = part[0]
		var material := Flat.new()
		material.albedo_color = part[2]
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.material_override = material
		mesh.position = part[1]
		_book.add_child(mesh)
	var glow := OmniLight3D.new()
	glow.light_color = GOLD
	glow.light_energy = 1.0
	glow.omni_range = 4.0
	glow.position.y = HOVER + 0.3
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
	_book.rotation.y = _age * 0.9
	_book.position.y = HOVER + 0.05 * sin(_age * 1.7)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("find_book"):
		body.find_book()
		queue_free()
