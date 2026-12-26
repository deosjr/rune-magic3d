extends Node3D
## A store of mana on a thing. Add it as a child named "Reserve".
##
## A spell draws on one reserve at a time, by default that of the thing it
## is cast from. A reserve holds up to its limit and fills at a steady rate;
## a spell that finds too little in it waits. The limit is how much can
## happen in one go, the rate how fast anything that keeps going can go.
##
## The player carries one. A statue or a plate has none of its own: it needs
## a gemstone, which is a reserve that can be seen. The gem's glow shows how
## full it is.

const GEM_COLOR := Color(0.55, 0.85, 1.0)

var limit := 20.0   ## Most mana it holds.
var refill := 16.0  ## Mana it gains each second.
var level := -1.0   ## Mana in it now; full to begin with unless set.
var gem := false    ## Whether it shows as a gemstone where this node is.
var gem_size := 0.14

var _stone: StandardMaterial3D


func _ready() -> void:
	if level < 0.0:
		level = limit
	if not gem:
		return
	# A sphere with four sides and two rings is an octahedron: a cut stone.
	var cut := SphereMesh.new()
	cut.radius = gem_size
	cut.height = gem_size * 2.6
	cut.radial_segments = 4
	cut.rings = 1
	_stone = StandardMaterial3D.new()
	_stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stone.albedo_color = GEM_COLOR
	var mesh := MeshInstance3D.new()
	mesh.mesh = cut
	mesh.material_override = _stone
	add_child(mesh)


func _physics_process(delta: float) -> void:
	level = minf(limit, level + refill * delta)
	if _stone != null:
		_stone.albedo_color = GEM_COLOR.darkened(0.75 * (1.0 - fullness()))


## Takes [param cost] out, if that much is in it.
func take(cost: float) -> bool:
	if level < cost:
		return false
	level -= cost
	return true


## How full it is, 0 to 1.
func fullness() -> float:
	return clampf(level / limit, 0.0, 1.0) if limit > 0.0 else 0.0
