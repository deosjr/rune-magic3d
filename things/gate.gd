extends Area3D
## A way back: an archway filled with light, standing against a wall and
## facing +Z. Whoever walks into it comes out at [member leads_to], looking
## along [member facing]. It is plain scenery to the magic system.

const Flat := preload("res://tower/flat.gd")

const WIDTH := 1.3
const HEIGHT := 2.2
const POST := 0.14
const STONE := Color(0.2, 0.2, 0.24)
const LIGHT := Color(1.0, 0.62, 0.1, 0.45)

var leads_to := Vector3.ZERO  ## Where it lets out, in the world.
var facing := 0.0             ## Which way you look when you come out (yaw).
var title := ""               ## Written over it.


func _ready() -> void:
	var stone := Flat.new()
	stone.albedo_color = STONE
	for part: Array in [
			[Vector3(POST, HEIGHT, POST), Vector3(-(WIDTH + POST) / 2.0, HEIGHT / 2.0, 0.0)],
			[Vector3(POST, HEIGHT, POST), Vector3((WIDTH + POST) / 2.0, HEIGHT / 2.0, 0.0)],
			[Vector3(WIDTH + POST * 2.0, POST, POST), Vector3(0.0, HEIGHT + POST / 2.0, 0.0)]]:
		var box := BoxMesh.new()
		box.size = part[0]
		var mesh := MeshInstance3D.new()
		mesh.mesh = box
		mesh.material_override = stone
		mesh.position = part[1]
		add_child(mesh)

	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = LIGHT
	var sheet := QuadMesh.new()
	sheet.size = Vector2(WIDTH, HEIGHT)
	var light := MeshInstance3D.new()
	light.mesh = sheet
	light.material_override = glow
	light.position.y = HEIGHT / 2.0
	add_child(light)

	if title != "":
		var sign := Label3D.new()
		sign.text = title
		sign.font_size = 96
		sign.pixel_size = 0.005
		sign.outline_size = 0
		sign.modulate = Color(LIGHT, 1.0)
		sign.position = Vector3(0.0, HEIGHT + 0.6, 0.0)
		add_child(sign)

	var shape := BoxShape3D.new()
	shape.size = Vector3(WIDTH, HEIGHT, 0.4)  # deep enough to step into with a wall behind it
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(0.0, HEIGHT / 2.0, 0.13)
	add_child(collider)
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("arrive"):
		body.arrive(leads_to, facing)
