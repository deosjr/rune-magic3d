extends StaticBody3D
## A lamp on a wall: a crystal in an iron cage that hangs from a bracket,
## with no gem and no spell of its own. Given light by a spell it takes what it needs to burn at its
## brightest, hands back the rest, and then holds its glow a good while,
## fading slowly. So one spell, said once, lights a hall for a time.
##
## Its front is local +Z: it hangs on a wall behind it.

const Things := preload("res://magic/things.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const OUT := 0.22       ## How far from the wall the crystal hangs (m).
const HOLDS := 45.0     ## How long it takes to fade from its brightest to nothing (s).
const QUICKNESS := 3.0  ## How fast it comes up to what it was given (per second).
const GLOW_COLOR := Color(0.75, 0.9, 1.0)
const DARK_COLOR := Color(0.16, 0.2, 0.26)
const IRON := Color(0.14, 0.14, 0.16)
const BRASS := Color(0.86, 0.64, 0.26)

var power := 0.4  ## The mana that makes it burn at its brightest.

var brightness := 0.0  ## How bright it is now, 0 to 1.

var _wanted := 0.0       ## How bright what it was last given makes it.
var _offered := 0.0      ## What it was offered in the frame it was last offered anything.
var _offered_in := -100  ## That frame.
var _crystal: StandardMaterial3D
var _light: OmniLight3D


func _ready() -> void:
	add_to_group(Things.GROUP)
	var hangs := Vector2(0.0, OUT)  # where the crystal hangs, seen from above
	var iron := Sculpt.new(71)
	# A plate on the wall, pointed at both ends, with a brass stud in it.
	iron.slab_xy(PackedVector2Array([Vector2(-0.1, 0.2), Vector2(0.0, 0.3), Vector2(0.1, 0.2), Vector2(0.1, -0.14),
			Vector2(0.0, -0.26), Vector2(-0.1, -0.14)]), 0.0, 0.025, IRON)
	iron.box(Vector3(0.0, 0.0, 0.03), Vector3(0.05, 0.05, 0.02), BRASS, "metal")
	# The arm, out from the plate, on a stay: drawn from the side and given its width.
	iron.push(Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO))
	iron.slab_xy(PackedVector2Array([Vector2(0.02, 0.2), Vector2(OUT + 0.05, 0.2), Vector2(OUT + 0.05, 0.165),
			Vector2(0.13, 0.165), Vector2(0.02, 0.02)]), -0.02, 0.02, IRON)
	iron.pop()
	# A cap over the crystal, four bars round it, and a drop under it.
	iron.prism(hangs, 0.05, 0.085, 0.165, IRON, 6, 0.022)
	for corner in 4:
		var out := Vector2.from_angle(PI / 4.0 + corner * PI / 2.0)
		var way := Vector3(out.x, 0.0, out.y)
		var top := Vector3(0.0, 0.1, OUT) + way * 0.04
		var middle := Vector3(0.0, -0.08, OUT) + way * 0.135
		var bottom := Vector3(0.0, -0.27, OUT) + way * 0.03
		iron.bar(top, middle, Vector2(0.016, 0.016), IRON, "stone", way)
		iron.bar(middle, bottom, Vector2(0.016, 0.016), IRON, "stone", way)
	iron.prism(hangs, 0.04, -0.3, -0.26, IRON, 6)
	iron.prism(hangs, 0.022, -0.35, -0.3, BRASS, 6, 0.012, "metal")
	var bracket := MeshInstance3D.new()
	bracket.name = "Bracket"
	bracket.mesh = iron.mesh()
	add_child(bracket)

	# The crystal: cut, and lit from within by as much as the lamp burns.
	var cut := Sculpt.new(72)
	cut.cut(Vector2.ZERO, [Vector2(0.0, -0.17), Vector2(0.1, -0.05), Vector2(0.1, 0.05), Vector2(0.0, 0.17)], Color.WHITE)
	_crystal = StandardMaterial3D.new()
	_crystal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_crystal.vertex_color_use_as_albedo = true  # the facets differ, and the lamp's glow colours them all
	_crystal.vertex_color_is_srgb = true
	var stone := MeshInstance3D.new()
	stone.name = "Crystal"
	stone.mesh = cut.mesh()
	stone.material_override = _crystal
	stone.position = Vector3(0.0, -0.08, OUT)
	stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # the light comes out of it
	add_child(stone)
	_light = OmniLight3D.new()
	_light.light_color = GLOW_COLOR
	_light.omni_range = 9.0
	_light.position = Vector3(0.0, -0.08, OUT + 0.15)
	add_child(_light)

	# Solid round the crystal, so that it can be pointed at.
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.3, 0.5, OUT + 0.14)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = Vector3(0.0, -0.05, shape.size.z / 2.0)
	add_child(collider)
	_show()


func _physics_process(delta: float) -> void:
	_wanted = maxf(0.0, _wanted - delta / HOLDS)
	brightness = move_toward(brightness, _wanted, QUICKNESS * delta) if brightness < _wanted else _wanted
	_show()


## Is offered [param mana] to burn. It takes what makes it as bright as it
## gets, of all it is offered in one moment, and no more.
func magic_light(mana: float) -> float:
	var now := Engine.get_physics_frames()
	if now != _offered_in:
		_offered = 0.0
		_offered_in = now
	var takes := clampf(power - _offered, 0.0, mana)
	_offered += takes
	_wanted = maxf(_wanted, clampf(_offered / power, 0.0, 1.0))
	return takes


func magic_lit() -> bool:
	return maxf(brightness, _wanted) > 0.01


## What it would take to put it out: what made it as bright as it is.
func magic_lit_by() -> float:
	return maxf(brightness, _wanted) * power


## Has light taken out of it, as much as [param mana] takes.
func magic_dim(mana: float) -> void:
	_wanted = maxf(0.0, maxf(brightness, _wanted) - mana / power)
	brightness = minf(brightness, _wanted)
	_show()


func magic_center() -> Vector3:
	return to_global(Vector3(0.0, -0.08, OUT))


func magic_color() -> Color:
	return GLOW_COLOR


func _show() -> void:
	_crystal.albedo_color = DARK_COLOR.lerp(GLOW_COLOR, brightness)
	_light.light_energy = 2.2 * brightness
	_light.visible = brightness > 0.01
