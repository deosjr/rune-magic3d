extends "res://tower/grid.gd"
## The courtyard: flagged ground under the sky, walled in on four sides.
## Its east side is the faces of the two towers, which stand higher than
## the walls, with the door of the big tower in it. A gate in the south
## wall is shut. Everything has battlements.
##
## It is made of the tower's pieces, as meshes of their own, so that the
## sun lights it. This node only dresses it.

const WALL := 5  ## How many cells high the walls are.

var towers: Array = []   ## Each a first and a last cell of the east side, and how many cells high a tower's face stands there.
var door := 5            ## The door in the east side stands where this cell and the next meet.
var gate := 5            ## And the gate in the south wall.
var tower_windows: Array = []  ## Each a cell of the east side, a level, and how many cells high.


func _ready() -> void:
	open_air = true
	for x in cells.x:
		for z in cells.y:
			_put("Floors", x, 0, z, "floor_%d" % ((x * 7 + z * 3) % 3), (x + z) % 4 * PI / 2.0)
	_raise_walls(0, WALL)
	var top := Sculpt.new(41)
	for side in SIDES:
		for along in _length(side):
			if side != "east" or _tower_at(along) == 0:
				_merlon(top, side, along, WALL)
	for tower: Array in towers:
		for along in range(tower[0], tower[1] + 1):
			# Where a tower stands the wall has no moulding of its own: the tower goes on up.
			if along > 0 and along < cells.y - 1:
				_wall_piece("east", along, WALL - 1, _kind(WALL - 1, 0, -1))
			for level in range(WALL, tower[2]):
				_wall_piece("east", along, level, _kind(level, 0, tower[2] - 1))
			_merlon(top, "east", along, tower[2])
	for window: Array in tower_windows:
		_window("east", window[0], window[1], window[2])
	_doorway("east", door, 0)
	_doorway("south", gate, 0)
	_prop("Battlements", top)

	# The gate: two leaves of wood, barred.
	var leaves := Sculpt.new(42)
	var x := -cells.x + (gate + 1) * Pieces.CELL.x
	var z := cells.y - 1.0 - Pieces.WALL_FACE + 0.1  # set back in the doorway
	leaves.block(Vector3(x - 0.64, 0.0, z), Vector3(x + 0.64, 2.2, z + 0.1), Pieces.WOOD)
	for side: float in [-1.0, 1.0]:
		for plank in 3:
			var at := x + side * (0.11 + plank * 0.2)
			leaves.block(Vector3(at - 0.09, 0.02, z - 0.02), Vector3(at + 0.09, 2.16, z), leaves.vary(Pieces.WOOD_LIGHT, 0.03))
	for y: float in [0.5, 1.6]:
		leaves.block(Vector3(x - 0.62, y, z - 0.05), Vector3(x + 0.62, y + 0.12, z - 0.02), Pieces.LEAD)
	_prop("Gate", leaves)


## How many cells high the tower is that stands at a cell of the east side,
## or 0 where there is only the wall.
func _tower_at(along: int) -> int:
	for tower: Array in towers:
		if along >= tower[0] and along <= tower[1]:
			return tower[2]
	return 0


## One merlon of the battlements: half a cell of wall standing on top of
## the wall, over a cell of it.
func _merlon(sculpt: Sculpt, side: String, along: int, level: int) -> void:
	var at := _wall_cell(side, along)
	sculpt.push(Transform3D(Basis(Vector3.UP, at[2]), Vector3(-cells.x + at[0] * Pieces.CELL.x + 1.0,
			level * Pieces.CELL.y, -cells.y + at[1] * Pieces.CELL.z + 1.0)))
	sculpt.block(Vector3(-1.0, 0.0, Pieces.WALL_BACK), Vector3(0.0, 0.8, Pieces.WALL_FACE), sculpt.vary(Pieces.STONE, 0.03))
	sculpt.pop()
