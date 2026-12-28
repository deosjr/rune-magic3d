extends StaticBody3D
## A gemstone mounted on a wall: mana for whoever taps it, and nothing else.
## It has no spell and does nothing by itself.
##
## Its front is local +Z: it stands in a brass setting, held in four claws,
## on an arm from a plate on the wall behind it.

const Things := preload("res://magic/things.gd")
const Reserve := preload("res://magic/reserve.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const BRASS := Color(0.86, 0.64, 0.26)
const BOSS := Color(0.56, 0.52, 0.46)
const INLAY := Color(0.07, 0.1, 0.27)
const SIDES := 8

var power := Reserve.PERSON  ## How much it holds.


func _ready() -> void:
	add_to_group(Things.GROUP)
	var size := Reserve.size_for(power)
	var out := size + 0.1  # how far from the wall the middle of the stone is
	var point := -1.5 * size  # how far down the stone's lower point is
	var foot := point - 0.13
	var mount := Sculpt.new(75)
	# On the wall: a boss of stone, a brass plate on it with a dark middle, and studs round it.
	mount.push(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))  # upright things lie out from the wall
	mount.prism(Vector2.ZERO, size * 1.95, 0.0, 0.03, BOSS, SIDES)
	mount.prism(Vector2.ZERO, size * 1.6, 0.03, 0.05, BRASS, SIDES, size * 1.5, "metal")
	mount.prism(Vector2.ZERO, size * 1.15, 0.05, 0.056, INLAY, SIDES)
	mount.pop()
	for i in SIDES:
		var way := Vector2.from_angle(TAU * i / SIDES) * size * 1.78
		mount.box(Vector3(way.x, way.y, 0.038), Vector3(0.032, 0.032, 0.02), BRASS, "metal")
	# An arm down the wall and out under the stone: drawn from the side and given its width.
	mount.push(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO))
	mount.slab_xy(PackedVector2Array([Vector2(0.03, -0.8 * size), Vector2(0.03, point), Vector2(out - 0.08, foot),
			Vector2(out + 0.03, foot), Vector2(out + 0.03, foot + 0.04), Vector2(out - 0.07, foot + 0.04),
			Vector2(0.08, point + 0.02), Vector2(0.08, -0.8 * size)]), -0.028, 0.028, BRASS, "metal")
	mount.pop()
	# A cup for the stone's point, and four claws up to its widest and over.
	var under := Vector2(0.0, out)
	mount.prism(under, 0.03, foot + 0.04, point + 0.06, BRASS, SIDES, 0.075, "metal")
	for corner in 4:
		var way := Vector2.from_angle(PI / 4.0 + corner * PI / 2.0)
		var from := Vector3(way.x * 0.07, point + 0.05, out + way.y * 0.07)
		var girdle := Vector3(way.x * (size + 0.012), -0.12 * size, out + way.y * (size + 0.012))
		var over := Vector3(way.x * size * 0.9, 0.3 * size, out + way.y * size * 0.9)
		var facing := Vector3(way.x, 0.0, way.y)
		mount.bar(from, girdle, Vector2(0.026, 0.02), BRASS, "metal", facing)
		mount.bar(girdle, over, Vector2(0.026, 0.02), BRASS, "metal", facing)
	var setting := MeshInstance3D.new()
	setting.name = "Mount"
	setting.mesh = mount.mesh()
	add_child(setting)

	# The stone: a point below, a band at its widest, and a long crown.
	var cut := Sculpt.new(76)
	cut.cut(Vector2.ZERO, [Vector2(0.0, point), Vector2(size, -0.15 * size), Vector2(size, 0.15 * size),
			Vector2(size * 0.5, 1.1 * size), Vector2(0.0, 1.35 * size)], Color.WHITE, SIDES)
	var reserve := Reserve.new()
	reserve.name = "Reserve"
	reserve.gem = true
	reserve.limit = power
	reserve.stone = cut.mesh()
	reserve.position = Vector3(0.0, 0.0, out)
	add_child(reserve)

	# Solid round the stone, so that it can be pointed at.
	var shape := BoxShape3D.new()
	shape.size = Vector3(size * 2.6, size * 3.2, out + size)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(0.0, 0.0, shape.size.z / 2.0)
	add_child(collider)


func magic_center() -> Vector3:
	return get_node("Reserve").global_position


func magic_color() -> Color:
	return Reserve.GEM_COLOR
