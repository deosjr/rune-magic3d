extends "res://tower/grid.gd"
## The reception hall on the ground floor of the big tower: three cells
## high, with its floor a cell below the ground outside. Along its south
## wall, two cells deep, a gallery lies at the level of the ground, and you
## come in onto it: by the door in the west wall, from the courtyard, and
## by the door in the south wall, from the small tower. Stairs go down from
## the gallery's west end, along the west wall. Two columns stand in the
## hall, and its ceiling is the floor of the room above.
##
## This node only dresses it, from the tower's pieces: whoever adds it makes
## it solid and puts in what a spell has to do with.

const LEVELS := 3
const GALLERY_ROWS := 2    ## How many rows of cells along the south wall the gallery takes.
const EDGE := 0.12         ## How far north of those rows the gallery's front wall stands out (m).
const STEPS := 6
const STEP := Vector2(0.6, 0.25)  ## How deep each step of the stairs is, and how high.
const STAIR_WIDTH := 1.5
const COLUMNS: Array[int] = [1, 4]  ## The cells across that a column stands in.
const COLUMN_ROW := 2      ## And the row: on its south edge.
const LAMP := Color(1.0, 0.86, 0.66)

var stands: Array[Vector3] = []  ## Where a stand is, each from the middle of the hall at the level of its floor.


func _ready() -> void:
	var front := cells.y - GALLERY_ROWS  # the first row of the gallery
	for x in cells.x:
		for z in cells.y:
			_put("Floors", x, 1 if z >= front else 0, z, Pieces.floor_for(x, z), (x + z) % 4 * PI / 2.0)
		_put("Fittings", x, 0, front, "partition_0")  # the gallery's front wall, on the north edge of its first row
	_raise_walls(0, LEVELS)
	# Round the gallery the walls begin at its floor: the plinth is there.
	for along in range(1, cells.x - 1):
		_wall_piece("south", along, 1, "wall_base_1")
	for along in range(front, cells.y - 1):
		_wall_piece("west", along, 1, "wall_base_1")
		_wall_piece("east", along, 1, "wall_base_1")
	_put("Walls", cells.x - 1, 1, cells.y - 1, "wall_base_1_corner", PI)
	_put("Walls", 0, 1, cells.y - 1, "wall_base_1_corner", PI / 2.0)
	for along: int in [2, 3]:
		_window("north", along, 1)
	_window("east", 1, 1)
	_doorway("west", 4, 1)
	_doorway("south", 2, 1)
	for x: int in COLUMNS:
		_put("Fittings", x, 0, COLUMN_ROW, "column_base")
		_put("Fittings", x, 1, COLUMN_ROW, "column_shaft_cracked" if x == COLUMNS[0] else "column_shaft")
		_put("Fittings", x, 2, COLUMN_ROW, "column_capital")

	# The stairs, down from the gallery along the west wall.
	var top := Pieces.CELL.y
	var west := -cells.x + 1.0 + Pieces.WALL_FACE
	var edge := -cells.y + front * Pieces.CELL.z - EDGE
	var stairs := Sculpt.new(31)
	for i in STEPS:
		stairs.block(Vector3(west, 0.0, edge - (i + 1) * STEP.x), Vector3(west + STAIR_WIDTH, top - (i + 1) * STEP.y, edge - i * STEP.x),
				stairs.vary(Pieces.TRIM, 0.03))
	_prop("Stairs", stairs)
	if not stands.is_empty():
		var set_out := Sculpt.new(32)
		for at: Vector3 in stands:
			_stand(set_out, at)
		_prop("Stands", set_out)
	_air(LEVELS * Pieces.CELL.y)
	# Day comes in at the north windows and falls on what is set out below them, and at the east one.
	for x: float in [-1.0, 1.0]:
		_daylight(Vector3(x, 4.3, -cells.y - 0.9), Vector3(x * 1.2, 0.8, -3.2))
	_daylight(Vector3(cells.x + 0.9, 4.3, -3.0), Vector3(2.6, 0.0, -1.2))


## Daylight through a window: a beam from outside it, [param from], slanting
## down to [param onto], where it falls as a patch of light with a hard
## edge. It is not stopped by the wall it comes through, nor by anything in
## its way.
func _daylight(from: Vector3, onto: Vector3) -> void:
	var beam := SpotLight3D.new()
	beam.name = "Daylight"
	beam.light_color = Color(1.0, 0.88, 0.66)
	beam.light_energy = 2.4
	beam.spot_range = 12.0
	beam.spot_angle = 12.0
	beam.spot_angle_attenuation = 0.12
	beam.spot_attenuation = 0.0  # as bright at its far end as at its near one
	beam.position = from
	beam.basis = Basis.looking_at(onto - from, Vector3.UP)
	add_child(beam)
