extends Node3D
## The small tower: five storeys ten metres square, each three metres high,
## round a shaft two metres square that runs from the ground to the roof.
## The shaft is the wizard's lift. A pad lies at the bottom of it, and at
## each storey above the ground a doorway opens out of it, each on a side
## of its own: north, east, south, west, going up. The way into the shaft
## at the ground is on the south.
##
## Where it stands against another building it can have doorways through
## its north wall, a metre east of the middle: one for each storey named in
## [member north_doors].
##
## Like the chamber it is built on a grid from the tower's pieces, on three
## grid maps, and this node only dresses it: the wing makes it solid and
## adds the pad, the ring and the gates.

const Pieces := preload("res://tower/pieces.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const CELLS := 5       ## Across the tower, each way.
const MIDDLE := 2      ## The cell the shaft runs through, both ways.
const STOREY := 3.0    ## From one floor to the next (m).
const STOREYS := 5     ## The ground and four above it.
const LEVELS := STOREYS * 2
const HEIGHT := STOREYS * STOREY
const DOOR_WIDTH := 1.2
const DOOR_HEIGHT := 2.2
## The side of the shaft each storey's doorway is on, from the ground up,
## as a step across the grid: +Z is south.
const DOORS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const LAMP := Color(1.0, 0.72, 0.4)
const RING_AT := Vector3(-3.6, 2 * STOREY, 0.0)  ## Where a ring lies to be found: two storeys up, under the west window, round the shaft from that storey's doorway.

var north_doors: Array[int] = []  ## The storeys with a doorway through the north wall.

var _floors: GridMap
var _walls: GridMap
var _fittings: GridMap


func _ready() -> void:
	_floors = _map("Floors")
	_walls = _map("Walls")
	_fittings = _map("Fittings")
	_lay_floors()
	_raise_walls()
	_shut_in_the_shaft()
	_add_props()


func _map(map_name: String) -> GridMap:
	var map := GridMap.new()
	map.name = map_name
	map.mesh_library = Pieces.library()
	map.cell_size = Pieces.CELL
	map.cell_center_y = false
	map.position = Vector3(-CELLS, 0.0, -CELLS)
	add_child(map)
	return map


func _put(map: GridMap, x: int, level: int, z: int, piece: String, turn := 0.0) -> void:
	map.set_cell_item(Vector3i(x, level, z), Pieces.id(piece),
			map.get_orthogonal_index_from_basis(Basis(Vector3.UP, turn)))


func _lay_floors() -> void:
	for x in CELLS:
		for z in CELLS:
			_put(_floors, x, 0, z, "floor_%d" % ((x * 7 + z * 3) % 3), (x + z) % 4 * PI / 2.0)
			_put(_floors, x, LEVELS, z, "ceiling_star" if (x + z) % 2 == 0 else "ceiling")
			if x == MIDDLE and z == MIDDLE:
				continue  # the shaft is open all the way up
			for storey in range(1, STOREYS):
				_put(_floors, x, storey * 2, z, "gallery")


func _raise_walls() -> void:
	var last := CELLS - 1
	for level in LEVELS:
		var kind := "wall_"
		if level == 0:
			kind = "wall_base_"
		elif level % 2 == 1:
			kind = "wall_band_"  # a moulding under every floor
		kind += str(level % 2)
		_put(_walls, 0, level, 0, kind + "_corner")
		_put(_walls, last, level, 0, kind + "_corner", -PI / 2.0)
		_put(_walls, last, level, last, kind + "_corner", PI)
		_put(_walls, 0, level, last, kind + "_corner", PI / 2.0)
		for i in range(1, last):
			_put(_walls, i, level, 0, kind)
			_put(_walls, i, level, last, kind, PI)
			_put(_walls, 0, level, i, kind, PI / 2.0)
			_put(_walls, last, level, i, kind, -PI / 2.0)
	# Two windows to a storey: east and west on one, north and south on the next.
	for storey in STOREYS:
		var sides: Array = [[0, MIDDLE, PI / 2.0], [last, MIDDLE, -PI / 2.0]]
		if storey % 2 == 1:
			sides = [[MIDDLE, 0, 0.0], [MIDDLE, last, PI]]
		for side: Array in sides:
			_put(_walls, side[0], storey * 2, side[1], "window_bottom", side[2])
			_put(_walls, side[0], storey * 2 + 1, side[1], "window_top", side[2])
	# A doorway takes two cells: it stands where they meet.
	for storey: int in north_doors:
		for part: String in ["low", "high"]:
			var level := storey * 2 + int(part == "high")
			_put(_walls, MIDDLE, level, 0, "door_%s_pos" % part)
			_put(_walls, MIDDLE + 1, level, 0, "door_%s_neg" % part)


## A thin wall round the shaft on all four sides, with a doorway through it
## where a storey opens.
func _shut_in_the_shaft() -> void:
	for side: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		# The wall stands on the edge of the cell beside the shaft, turned to face it.
		var turn := atan2(float(side.x), float(side.y))
		for level in LEVELS:
			var piece := "partition_%d" % (level % 2)
			if DOORS[level / 2] == side:
				piece = "partition_door_low" if level % 2 == 0 else "partition_door_high"
			_put(_fittings, MIDDLE + side.x, level, MIDDLE + side.y, piece, turn)


func _add_props() -> void:
	for storey in STOREYS:
		var floor_at := storey * STOREY
		# A lantern in two corners of each storey, and the light it gives.
		for corner: Vector2 in [Vector2(-3.2, -3.2), Vector2(3.2, 3.2)]:
			var at := Vector3(corner.x, floor_at + 2.05, corner.y)
			var lantern := Sculpt.new(20)
			lantern.block(Vector3(at.x - 0.012, at.y + 0.4, at.z - 0.012), Vector3(at.x + 0.012, floor_at + STOREY - 0.4, at.z + 0.012),
					Pieces.MORTAR)
			lantern.prism(Vector2(at.x, at.z), 0.2, at.y + 0.3, at.y + 0.4, Pieces.BRASS, 6, 0.04, "metal")
			lantern.prism(Vector2(at.x, at.z), 0.17, at.y - 0.02, at.y + 0.3, Color(1.0, 0.8, 0.5), 6, -1.0, "glow")
			lantern.prism(Vector2(at.x, at.z), 0.2, at.y - 0.08, at.y - 0.02, Pieces.BRASS, 6, -1.0, "metal")
			_prop("Lantern", lantern)
			var lamp := OmniLight3D.new()
			lamp.light_color = LAMP
			lamp.light_energy = 1.3
			lamp.omni_range = 6.5
			lamp.position = at + Vector3(0.0, 0.1, 0.0)
			add_child(lamp)
		# A dim light in the shaft at every storey, the colour of the pad's spell.
		var shaft := OmniLight3D.new()
		shaft.light_color = Color(0.45, 0.8, 1.0)
		shaft.light_energy = 0.7
		shaft.omni_range = 3.0
		shaft.position = Vector3(0.0, floor_at + 1.6, 0.0)
		add_child(shaft)
	# What the ring turns over.
	var stand := Sculpt.new(21)
	var at := Vector2(RING_AT.x, RING_AT.z)
	stand.box(RING_AT + Vector3(0.0, 0.04, 0.0), Vector3(0.7, 0.08, 0.7), Pieces.TRIM)
	stand.prism(at, 0.22, RING_AT.y + 0.08, RING_AT.y + 0.7, Pieces.STONE.lightened(0.08))
	stand.prism(at, 0.22, RING_AT.y + 0.7, RING_AT.y + 0.78, Pieces.TRIM, 8, 0.32)
	stand.prism(at, 0.3, RING_AT.y + 0.78, RING_AT.y + 0.8, Pieces.NIGHT, 8)
	_prop("RingStand", stand)

	var air := ReflectionProbe.new()
	air.name = "Air"
	air.size = Vector3(CELLS * 2.0, HEIGHT, CELLS * 2.0)
	air.position.y = HEIGHT / 2.0
	air.interior = true
	air.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	air.ambient_color = Color(0.3, 0.36, 0.55)
	air.ambient_color_energy = 0.3
	air.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(air)


func _prop(prop_name: String, sculpt: Sculpt) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.name = prop_name
	prop.mesh = sculpt.mesh()
	add_child(prop, true)
	return prop
