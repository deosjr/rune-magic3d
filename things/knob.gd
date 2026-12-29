extends StaticBody3D
## A knob on something bigger: a part of it that is a thing of its own, so
## that it can be pointed at and named in a spell. It does nothing.

const Things := preload("res://magic/things.gd")

var color := Color(1.0, 1.0, 1.0)


func _ready() -> void:
	add_to_group(Things.GROUP)
	var ball := SphereMesh.new()
	ball.radius = 0.045
	ball.height = 0.09
	ball.radial_segments = 8
	ball.rings = 4
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.mesh = ball
	mesh.material_override = lit
	add_child(mesh)
	var shape := SphereShape3D.new()
	shape.radius = 0.06
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)


func magic_color() -> Color:
	return color
