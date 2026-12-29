extends ShaderMaterial
## A surface in one colour that takes the light as everything in this world
## does: lit or in the shade, with an edge between. For a mesh that has no
## colours of its own, such as a plain box.
##
## It is given its colour, and made to glow when it is pointed at, by the
## same names a standard material goes by, so whatever sets those on a
## material can be handed one of these. The colour it is given is put into
## the world's palette: see Sculpt.inked.

const Sculpt := preload("res://tower/sculpt.gd")

var albedo_color := Color.WHITE:
	set(value):
		albedo_color = value
		set_shader_parameter("tint", Sculpt.inked(value))

var emission_enabled := false:
	set(value):
		emission_enabled = value
		_shine()

var emission := Color.BLACK:
	set(value):
		emission = value
		_shine()

var emission_energy_multiplier := 1.0:
	set(value):
		emission_energy_multiplier = value
		_shine()

## Taken, and not used: nothing here shines or is rough.
var metallic := 0.0
var roughness := 1.0
var vertex_color_use_as_albedo := true


func _init() -> void:
	shader = Sculpt.inked_shader()


func _shine() -> void:
	var given := emission * emission_energy_multiplier if emission_enabled else Color.BLACK
	set_shader_parameter("glow", Color(given.r, given.g, given.b))
