extends Node3D
## A stone tablet that teaches runes: each glyph with its name carved beneath.
## Scenery only, facing +Z. Typing a name into the spellbook unlocks the rune.

const Runes := preload("res://magic/runes.gd")
const Glyph := preload("res://magic/glyph.gd")
const Flat := preload("res://tower/flat.gd")

const GLYPH_SIZE := 0.42
const PITCH := 0.75   ## Distance between neighbouring glyphs (m).
const HEIGHT := 1.0
const DEPTH := 0.06
const INK := Color(1.0, 0.62, 0.1)

var runes: Array = []  ## Rune ids, left to right.


func _ready() -> void:
	var slab := BoxMesh.new()
	slab.size = Vector3(runes.size() * PITCH + 0.15, HEIGHT, DEPTH)
	var stone := Flat.new()
	stone.albedo_color = Color(0.2, 0.2, 0.24)
	var slab_mesh := MeshInstance3D.new()
	slab_mesh.mesh = slab
	slab_mesh.material_override = stone
	add_child(slab_mesh)

	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.albedo_color = INK

	for i in runes.size():
		var x := (i - (runes.size() - 1) / 2.0) * PITCH
		var glyph := MeshInstance3D.new()
		glyph.mesh = Glyph.mesh(Runes.strokes(runes[i]), GLYPH_SIZE, GLYPH_SIZE * 0.1)
		glyph.material_override = ink
		glyph.position = Vector3(x, 0.14, DEPTH / 2.0 + 0.005)
		add_child(glyph)

		var label := Label3D.new()
		label.text = Runes.name_of(runes[i])
		label.font_size = 56
		label.pixel_size = 0.003
		label.outline_size = 0
		label.modulate = INK
		label.position = Vector3(x, -0.3, DEPTH / 2.0 + 0.005)
		add_child(label)
