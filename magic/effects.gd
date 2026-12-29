extends RefCounted
## Visible traces of a spell at work, so a rune can be read by watching it.

const COLOR := Color(0.4, 0.9, 1.0)
const TRAVEL := 0.25  ## Seconds a pulse takes to cross.
const FADE := 0.25


## A bead of light that runs from one point to another along a fading thread.
## [param stage] is the node the effect is added to.
static func pulse(stage: Node, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if not is_instance_valid(stage) or length < 0.05:
		return

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = COLOR

	var ball := SphereMesh.new()
	ball.radius = 0.09
	ball.height = 0.18
	var bead := MeshInstance3D.new()
	bead.mesh = ball
	bead.material_override = material
	bead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it is light
	stage.add_child(bead)
	bead.global_position = from

	var box := BoxMesh.new()
	box.size = Vector3(0.02, 0.02, 1.0)
	var thread := MeshInstance3D.new()
	thread.mesh = box
	thread.material_override = material
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(thread)
	var straight_up := absf((to - from).normalized().y) > 0.99
	thread.look_at_from_position((from + to) / 2.0, to,
			Vector3.RIGHT if straight_up else Vector3.UP)
	thread.scale.z = length

	var tween := stage.create_tween()
	tween.tween_property(bead, "global_position", to, TRAVEL)
	tween.tween_property(material, "albedo_color:a", 0.0, FADE)
	tween.tween_callback(bead.queue_free)
	tween.tween_callback(thread.queue_free)
