extends "res://tower/grid.gd"
## A plain room of the castle, dressed from the tower's pieces: a floor,
## four walls with their doorways and windows, and a coffered ceiling. It
## can have square pillars standing in it, from the floor to the ceiling.

var levels := 5  ## How many cells high it is.
var floor_piece := "gallery"  ## "gallery" for an upper floor, with its joists showing in the room below, or "floor" for flagstones on the ground.
var doorways: Array = []  ## Each a side, a cell along it and a level: see _doorway.
var windows: Array = []   ## Each a side, a cell along it, a level, and how many cells high.
var pillars: Array[Vector2] = []  ## Where each pillar stands, from the middle of the room.


func _ready() -> void:
	for x in cells.x:
		for z in cells.y:
			if floor_piece == "floor":
				_put("Floors", x, 0, z, Pieces.floor_for(x, z), (x + z) % 4 * PI / 2.0)
			else:
				_put("Floors", x, 0, z, "gallery")
			# A star on one coffer in seven: the rest of the sky is clear.
			_put("Floors", x, levels, z, "ceiling_star" if (x * 3 + z * 5) % 7 == 0 else "ceiling")
	_raise_walls(0, levels)
	for window: Array in windows:
		_window(window[0], window[1], window[2], window[3])
	for doorway: Array in doorways:
		_doorway(doorway[0], doorway[1], doorway[2])

	var top := levels * Pieces.CELL.y
	for i in pillars.size():
		var at := pillars[i]
		var pillar := Sculpt.new(600 + i)
		var stone := Pieces.STONE.lightened(0.08)
		for end: float in [0.0, 1.0]:  # its foot, and the same turned over for its head
			var y := end * top
			var up := 1.0 - 2.0 * end
			pillar.box(Vector3(at.x, y + up * 0.15, at.y), Vector3(0.96, 0.3, 0.96), Pieces.TRIM)
			pillar.box(Vector3(at.x, y + up * 0.36, at.y), Vector3(0.88, 0.12, 0.88), Pieces.TRIM)
		pillar.box(Vector3(at.x, top / 2.0, at.y), Vector3(0.8, top - 0.84, 0.8), stone)
		pillar.box(Vector3(at.x, 2.1, at.y), Vector3(0.806, 0.2, 0.806), Pieces.BAND)  # a band painted round it
		_prop("Pillar", pillar)
	_air(top)
