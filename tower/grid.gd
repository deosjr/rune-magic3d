extends Node3D
## What the dressed rooms of the castle share: the tower's pieces, put on a
## grid of cells two metres square and a metre and a half high. The node is
## at the middle of the room, at the level of its lowest floor, and it only
## dresses the room: whoever adds it makes the room solid.
##
## Indoors the pieces go on grid maps, one for each layer of the room. A
## grid map cannot be put in the sun's light, so a room in the open air is
## made of the same pieces as meshes of their own.

const Pieces := preload("res://tower/pieces.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const SIDES: Array[String] = ["north", "east", "south", "west"]

var cells := Vector2i(6, 6)  ## How many cells it is across, west to east, and deep, north to south.
var open_air := false        ## Whether it stands in the sun.

var _layers := {}  ## Name -> the grid map of that layer, or what holds its meshes.
var _placed := {}  ## In the open air: where each mesh is, so that a piece put in its cell replaces it.


func _layer(layer: String) -> Node3D:
	if _layers.has(layer):
		return _layers[layer]
	var node: Node3D
	if open_air:
		node = Node3D.new()
	else:
		var map := GridMap.new()
		map.mesh_library = Pieces.library()
		map.cell_size = Pieces.CELL
		map.cell_center_y = false
		node = map
	node.name = layer
	node.position = Vector3(-cells.x, 0.0, -cells.y)
	add_child(node)
	_layers[layer] = node
	return node


## Puts a piece in a cell of a layer, in place of what was there.
func _put(layer: String, x: int, level: int, z: int, piece: String, turn := 0.0) -> void:
	var node := _layer(layer)
	if node is GridMap:
		node.set_cell_item(Vector3i(x, level, z), Pieces.id(piece),
				node.get_orthogonal_index_from_basis(Basis(Vector3.UP, turn)))
		return
	var cell := "%s %d %d %d" % [layer, x, level, z]
	if _placed.has(cell):
		_placed[cell].free()
	var mesh := MeshInstance3D.new()
	mesh.mesh = Pieces.library().get_item_mesh(Pieces.id(piece))
	mesh.position = Vector3(x * Pieces.CELL.x + 1.0, level * Pieces.CELL.y, z * Pieces.CELL.z + 1.0)
	mesh.rotation.y = turn
	node.add_child(mesh)
	_placed[cell] = mesh


## How many cells long the wall on a side is.
func _length(side: String) -> int:
	return cells.x if side == "north" or side == "south" else cells.y


## Where a piece of the wall on [param side] goes, [param along] cells from
## the wall's west or north end: its cell across, its cell deep, its turn.
func _wall_cell(side: String, along: int) -> Array:
	match side:
		"north":
			return [along, 0, 0.0]
		"south":
			return [along, cells.y - 1, PI]
		"west":
			return [0, along, PI / 2.0]
	return [cells.x - 1, along, -PI / 2.0]


func _wall_piece(side: String, along: int, level: int, piece: String) -> void:
	var at := _wall_cell(side, along)
	# A plain stretch of wall has a stone or two drawn on it, here and there.
	var place := along * 7 + level * 13 + SIDES.find(side) * 5
	if (piece == "wall_0" or piece == "wall_1") and place % 11 == 5:
		piece += "_cracked"  # and, more seldom, a crack
	elif (piece == "wall_0" or piece == "wall_1") and place % 8 == 3:
		piece += "_drawn_%d" % (1 + (place / 8) % Pieces.DRAWN_WALLS)
	_put("Walls", at[0], level, at[1], piece, at[2])


## The piece of plain wall for a level: a plinth at the [param lowest], a
## moulding at the [param highest], and courses that keep their bond from
## one level to the next.
func _kind(level: int, lowest: int, highest: int) -> String:
	var kind := "wall_"
	if level == lowest:
		kind = "wall_base_"
	elif level == highest:
		kind = "wall_band_"
	return kind + str(posmod(level, 2))


## Raises the walls on all four sides, corners and all, from one level up
## to, and not counting, another.
func _raise_walls(from: int, to: int) -> void:
	var east := cells.x - 1
	var south := cells.y - 1
	for level in range(from, to):
		var kind := _kind(level, from, to - 1)
		_put("Walls", 0, level, 0, kind + "_corner")
		_put("Walls", east, level, 0, kind + "_corner", -PI / 2.0)
		_put("Walls", east, level, south, kind + "_corner", PI)
		_put("Walls", 0, level, south, kind + "_corner", PI / 2.0)
		for side in SIDES:
			for along in range(1, _length(side) - 1):
				_wall_piece(side, along, level, kind)


## A doorway through the wall on a side, its foot at [param level]. It
## takes two cells and stands where cell [param along] and the next meet.
func _doorway(side: String, along: int, level: int) -> void:
	var first := "pos" if side == "north" or side == "east" else "neg"
	var second := "neg" if first == "pos" else "pos"
	for part: String in ["low", "high"]:
		var at := level + int(part == "high")
		_wall_piece(side, along, at, "door_%s_%s" % [part, first])
		_wall_piece(side, along + 1, at, "door_%s_%s" % [part, second])


## A window in one cell of the wall on a side, [param high] cells high.
func _window(side: String, along: int, level: int, high := 2) -> void:
	_wall_piece(side, along, level, "window_bottom")
	for i in range(1, high - 1):
		_wall_piece(side, along, level + i, "window_middle")
	_wall_piece(side, along, level + high - 1, "window_top")


func _prop(prop_name: String, sculpt: Sculpt) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.name = prop_name
	prop.mesh = sculpt.mesh()
	add_child(prop, true)
	return prop


## The room's own air, in place of the daylight outside: the colour
## everything in it is in the shade. Teal, unless it is given another.
func _air(height: float, color := Color(0.22, 0.46, 0.56), energy := 0.9) -> void:
	var air := ReflectionProbe.new()
	air.name = "Air"
	air.size = Vector3(cells.x * Pieces.CELL.x, height, cells.y * Pieces.CELL.z)
	air.position.y = height / 2.0
	air.interior = true
	air.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	air.ambient_color = color
	air.ambient_color_energy = energy
	air.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(air)


## A stand to set something on: a foot, a shaft and a top, [param high] in all.
func _stand(sculpt: Sculpt, at: Vector3, high := 0.8) -> void:
	var middle := Vector2(at.x, at.z)
	sculpt.box(at + Vector3(0.0, 0.04, 0.0), Vector3(0.7, 0.08, 0.7), Pieces.TRIM)
	sculpt.prism(middle, 0.22, at.y + 0.08, at.y + high - 0.1, Pieces.STONE.lightened(0.08))
	sculpt.prism(middle, 0.22, at.y + high - 0.1, at.y + high - 0.02, Pieces.TRIM, 8, 0.32)
	sculpt.prism(middle, 0.3, at.y + high - 0.02, at.y + high, Pieces.NIGHT, 8)
