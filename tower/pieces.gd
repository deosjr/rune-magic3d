extends RefCounted
## The pieces a tower chamber is built from: one mesh for each, sculpted
## here out of simple solids and gathered into a mesh library for a grid
## map to place.
##
## A cell is two metres square and a metre and a half high. A piece's own
## origin is the middle of its cell's floor. Walls, shelves and windows
## stand along the cell's -Z edge and face +Z; columns, the arcade and the
## balustrade stand on its +Z edge. Turned by quarter turns they serve
## every side of a room. Some pieces are taller than their cell: the cells
## above them are then left empty.
##
## Pieces that belong together are cut from one design. The arcade is a
## single row of arches across the room, a pointed arch between two
## columns and a narrower one from each column to the wall, cut into the
## six cells it crosses.

const Sculpt := preload("res://tower/sculpt.gd")

const CELL := Vector3(2.0, 1.5, 2.0)

const STONE := Color(0.37, 0.35, 0.34)
const TRIM := Color(0.56, 0.52, 0.46)
const MORTAR := Color(0.13, 0.12, 0.13)
const FLAG := Color(0.3, 0.29, 0.3)
const WOOD := Color(0.2, 0.12, 0.07)
const WOOD_LIGHT := Color(0.34, 0.22, 0.13)
const BRASS := Color(0.86, 0.64, 0.26)
const NIGHT := Color(0.07, 0.1, 0.27)
const GOLD := Color(1.0, 0.84, 0.45)
const LEAD := Color(0.05, 0.05, 0.07)
const GLASS: Array[Color] = [Color(0.16, 0.32, 0.78), Color(0.1, 0.2, 0.55), Color(0.2, 0.55, 0.62),
		Color(0.5, 0.22, 0.62), Color(0.95, 0.62, 0.2)]
const BOOKS: Array[Color] = [Color(0.42, 0.1, 0.1), Color(0.12, 0.25, 0.16), Color(0.11, 0.16, 0.34),
		Color(0.45, 0.32, 0.16), Color(0.25, 0.12, 0.28), Color(0.5, 0.44, 0.32), Color(0.15, 0.15, 0.17),
		Color(0.55, 0.2, 0.1)]
const POTIONS: Array[Color] = [Color(0.3, 0.9, 0.6), Color(0.4, 0.6, 1.0), Color(0.85, 0.4, 1.0)]

## Where a wall's back is, along Z in its cell. A plain wall of the room
## next door may stand on the cell's edge, its far face at -1.25: the back
## of a piece stays short of that, or the two faces would lie in one plane
## and flicker through each other.
const WALL_BACK := -1.2
const WALL_FACE := -0.72   ## And its face: a little proud of a plain wall a quarter metre thick.
const ARCADE_HEIGHT := 3.0  ## The arcade is two cells high.
const PIER := 3.0           ## How far from the middle of the room each column of the arcade stands (m).

static var _library: MeshLibrary


## The library, made once.
static func library() -> MeshLibrary:
	if _library != null:
		return _library
	_library = MeshLibrary.new()
	for seed_number in 3:
		_add("floor_%d" % seed_number, _floor(seed_number))
	for bond in 2:
		for corner in [false, true]:
			var suffix := "%d%s" % [bond, "_corner" if corner else ""]
			_add("wall_" + suffix, _wall(bond, "plain", corner))
			_add("wall_base_" + suffix, _wall(bond, "base", corner))
			_add("wall_band_" + suffix, _wall(bond, "band", corner))
	for part: String in ["bottom", "middle", "top"]:
		_add("window_" + part, _window(part))
	for side: String in ["pos", "neg"]:
		_add("door_low_" + side, _doorway(false, side == "neg"))
		_add("door_high_" + side, _doorway(true, side == "neg"))
	_add("column_base", _column("base"), _column_shape())
	_add("column_shaft", _column("shaft"), _column_shape())
	_add("column_capital", _column("capital"), _column_shape())
	for cell in 6:
		_add("arcade_%d" % cell, _arcade(cell))
	_add("gallery", _gallery())
	_add("balustrade", _balustrade(0.0), _rail_shape())
	_add("balustrade_end_pos", _balustrade(1.0), _rail_shape())
	_add("balustrade_end_neg", _balustrade(-1.0), _rail_shape())
	for level: String in ["low", "mid", "high"]:
		for seed_number in 3:
			_add("shelf_%s_%d" % [level, seed_number], _shelf(level, seed_number), _shelf_shape())
	for bond in 2:
		_add("partition_%d" % bond, _partition(bond, ""))
	_add("partition_door_low", _partition(0, "low"))
	_add("partition_door_high", _partition(1, "high"))
	_add("ceiling", _ceiling(false))
	_add("ceiling_star", _ceiling(true))
	return _library


## The number a piece goes by in the library.
static func id(piece: String) -> int:
	var found := library().find_item_by_name(piece)
	assert(found >= 0, "no such piece: " + piece)
	return found


static func _add(piece: String, sculpt: Sculpt, shapes: Array = []) -> void:
	var number := _library.get_last_unused_item_id()
	_library.create_item(number)
	_library.set_item_name(number, piece)
	_library.set_item_mesh(number, sculpt.mesh())
	if not shapes.is_empty():
		_library.set_item_shapes(number, shapes)


static func _box_shape(size: Vector3, at: Vector3) -> Array:
	var shape := BoxShape3D.new()
	shape.size = size
	return [shape, Transform3D(Basis.IDENTITY, at)]


static func _column_shape() -> Array:
	return _box_shape(Vector3(0.62, CELL.y, 0.62), Vector3(0.0, CELL.y / 2.0, 1.0))


static func _rail_shape() -> Array:
	return _box_shape(Vector3(2.0, 1.02, 0.2), Vector3(0.0, 0.51, 1.1))


static func _shelf_shape() -> Array:
	return _box_shape(Vector3(2.0, CELL.y, 0.44), Vector3(0.0, CELL.y / 2.0, -0.5))


## Flagstones: the top of the floor is at the bottom of the cell.
static func _floor(seed_number: int) -> Sculpt:
	var s := Sculpt.new(100 + seed_number)
	s.block(Vector3(-1.0, -0.12, -1.0), Vector3(1.0, -0.03, 1.0), MORTAR)
	_flags(s, seed_number, 0.0)
	return s


## Lays flagstones over a cell, their tops at [param top] or just under it.
static func _flags(s: Sculpt, pattern: int, top: float) -> void:
	var rows: Array = []
	if pattern % 3 == 0:
		rows = [[1.0, 1.0], [1.0, 1.0]]
	elif pattern % 3 == 1:
		rows = [[1.2, 0.8], [0.6, 1.4]]
	else:
		rows = [[0.5, 1.0, 0.5], [1.0, 1.0], [0.7, 1.3]]
	var deep := 2.0 / rows.size()
	for r in rows.size():
		var x := -1.0
		for width: float in rows[r]:
			var z := -1.0 + r * deep
			s.block(Vector3(x + 0.012, top - 0.1, z + 0.012),
					Vector3(x + width - 0.012, top - s.chance(0.0, 0.012), z + deep - 0.012), s.vary(FLAG, 0.035))
			x += width


## Courses of cut stone between two heights, across the cell or part of it.
## [param bond] shifts every other course by half a block, so that walls
## stacked a cell above another keep their bond. In a shifted course the
## half block at each edge of the cell is one half of a block that runs on
## into the next cell: it goes right up to the edge, and is the same stone
## on both sides of it, so that no joint runs straight up the wall there.
static func _courses(s: Sculpt, x0: float, x1: float, y0: float, y1: float, bond: int,
		face := WALL_FACE, back := WALL_BACK + 0.4) -> void:
	var row := bond
	var y := y0
	while y < y1 - 0.01:
		var high := minf(0.5, y1 - y)
		var x := x0
		var first := true
		while x < x1 - 0.01:
			var wide := minf(0.5 if (row % 2 == 1 and first) else 1.0, x1 - x)
			var shared_left := row % 2 == 1 and is_equal_approx(x, -1.0)
			var shared_right := row % 2 == 1 and is_equal_approx(x + wide, 1.0)
			var proud := s.chance(0.0, 0.035)
			var stone := s.vary(STONE)
			if shared_left or shared_right:
				proud = 0.018
				stone = STONE.lightened(0.03) if int(round(y * 2.0)) % 2 == 0 else STONE.darkened(0.04)
			s.block(Vector3(x + (0.0 if shared_left else 0.012), y + 0.012, back),
					Vector3(x + wide - (0.0 if shared_right else 0.012), y + high - 0.012, face + proud), stone)
			x += wide
			first = false
		y += high
		row += 1


## A stretch of wall. With [param corner] a second stretch stands along the
## cell's -X edge, for a corner of the room.
static func _wall(bond: int, kind: String, corner: bool) -> Sculpt:
	var s := Sculpt.new(200 + bond + kind.hash() % 50)
	for turn in (2 if corner else 1):
		s.push(Transform3D(Basis(Vector3.UP, turn * PI / 2.0), Vector3.ZERO))
		s.block(Vector3(-1.0, 0.0, WALL_BACK), Vector3(1.0, CELL.y, WALL_FACE - 0.03), MORTAR)
		_courses(s, -1.0, 1.0, 0.0, CELL.y, bond)
		match kind:
			"base":  # a plinth along the floor
				s.block(Vector3(-1.0, 0.0, WALL_FACE), Vector3(1.0, 0.3, WALL_FACE + 0.13), s.vary(TRIM, 0.02))
				s.block(Vector3(-1.0, 0.3, WALL_FACE), Vector3(1.0, 0.36, WALL_FACE + 0.08), s.vary(TRIM, 0.02))
			"band":  # a moulding along its top, on small brackets
				s.block(Vector3(-1.0, 1.3, WALL_FACE), Vector3(1.0, 1.42, WALL_FACE + 0.16), s.vary(TRIM, 0.02))
				s.block(Vector3(-1.0, 1.42, WALL_FACE), Vector3(1.0, CELL.y, WALL_FACE + 0.22), s.vary(TRIM, 0.02))
				for i in 8:
					var x := -0.94 + i * 0.25
					s.block(Vector3(x, 1.16, WALL_FACE), Vector3(x + 0.13, 1.3, WALL_FACE + 0.12), s.vary(TRIM, 0.03))
		s.pop()
	return s


## How high a pointed arch stands at [param away] from its middle, for an
## arch [param half] wide to either side and [param apex] high.
static func _arch(away: float, half: float, apex: float) -> float:
	if away >= half:
		return 0.0
	var beyond := (apex * apex - half * half) / (2.0 * half)  # each side is struck from beyond the middle
	var radius := half + beyond
	return sqrt(maxf(radius * radius - (away + beyond) * (away + beyond), 0.0))


## One cell's height of a tall window of two lights: stained glass set back
## in the wall, lit from outside.
static func _window(part: String) -> Sculpt:
	var s := Sculpt.new(300 + part.hash() % 50)
	var half := 0.58   # of the opening
	var glass := -1.08
	var spring := 0.35  # where the head of the window begins, in its top cell
	var apex := 1.32
	s.block(Vector3(-1.0, 0.0, WALL_BACK), Vector3(1.0, CELL.y, glass - 0.06), MORTAR)
	for side: float in [-1.0, 1.0]:
		s.push(Transform3D(Basis.from_scale(Vector3(side, 1.0, 1.0)), Vector3.ZERO))
		if part == "top":
			# The wall beside and over the head, cut to the arch.
			var outline := PackedVector2Array([Vector2(1.0, 0.0), Vector2(1.0, CELL.y), Vector2(0.0, CELL.y),
					Vector2(0.0, spring + apex - 0.35)])
			for i in 9:
				var x := half * i / 8.0
				outline.append(Vector2(x, spring + _arch(x, half, apex - spring)))
			outline.append(Vector2(half, 0.0))
			s.slab_xy(outline, WALL_BACK + 0.2, WALL_FACE, s.vary(STONE, 0.03))
		else:
			_courses(s, half + 0.07, 1.0, 0.0, CELL.y, 0)
		# The jamb, in lighter stone.
		s.block(Vector3(half, 0.0, glass), Vector3(half + 0.07, spring if part == "top" else CELL.y,
				WALL_FACE + 0.05), s.vary(TRIM, 0.02))
		s.pop()
	var from := 0.0
	if part == "bottom":
		from = 0.45
		_courses(s, -half - 0.07, half + 0.07, 0.0, 0.3, 0)
		s.block(Vector3(-half - 0.14, 0.3, glass), Vector3(half + 0.14, 0.45, WALL_FACE + 0.14), s.vary(TRIM, 0.02))
	# The glass: small panes in a lattice of lead, the same in both lights.
	var to := spring if part == "top" else CELL.y
	var rows := maxi(int(round((to - from) / 0.2625)), 1)
	var pane := (to - from) / rows
	for row in rows:
		for column in 4:
			var x := -half + column * half / 2.0
			var tint: Color = GLASS[(row + (column if column < 2 else 3 - column) + (2 if part == "middle" else 0)) % 3]
			if column in [1, 2] and row % 3 == 1:
				tint = GLASS[4 if part != "middle" else 3]  # a warmer pane now and then, toward the middle
			s.block(Vector3(x + 0.012, from + row * pane + 0.012, glass - 0.01),
					Vector3(x + half / 2.0 - 0.012, from + (row + 1) * pane - 0.012, glass), tint, "glow")
	if part == "top":
		var head := PackedVector2Array([Vector2(-half, spring)])
		for i in 17:
			var x := -half + 2.0 * half * i / 16.0
			head.append(Vector2(x, spring + _arch(absf(x), half, apex - spring)))
		s.slab_xy(head, glass - 0.01, glass, GLASS[3], "glow")
		# A round of amber in the head, and the lead that holds it.
		s.push(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0.0, spring + 0.38, glass + 0.004)))
		s.prism(Vector2.ZERO, 0.2, -0.004, 0.0, GLASS[4], 12, -1.0, "glow")
		s.prism(Vector2.ZERO, 0.23, -0.008, -0.004, LEAD, 12)
		s.pop()
	s.block(Vector3(-half, from, glass - 0.03), Vector3(half, to, glass - 0.012), LEAD)
	# The mullion between the two lights.
	s.block(Vector3(-0.035, from, glass - 0.02), Vector3(0.035, to + (0.3 if part == "top" else 0.0), glass + 0.12),
			s.vary(TRIM, 0.02))
	return s


## Half of a doorway: wall to one side of it, a jamb, and in its upper cell
## the lintel over the opening. The opening is on the cell's +X side, or on
## its -X side if [param mirrored].
static func _doorway(upper: bool, mirrored: bool) -> Sculpt:
	var s := Sculpt.new(400 + int(upper))
	if mirrored:
		s.push(Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3.ZERO))
	var jamb := 0.38  # the opening starts here: a little inside the plain doorway behind it
	var head := 0.68   # where the opening ends in the upper cell
	s.block(Vector3(-1.0, 0.0, WALL_BACK), Vector3(jamb - 0.18, CELL.y, WALL_FACE - 0.03), MORTAR)
	_courses(s, -1.0, jamb - 0.18, 0.0, CELL.y, int(upper))
	if upper:
		s.block(Vector3(jamb - 0.18, head + 0.3, WALL_BACK), Vector3(1.0, CELL.y, WALL_FACE - 0.03), MORTAR)
		_courses(s, jamb - 0.18, 1.0, head + 0.3, CELL.y, 1)
		s.block(Vector3(jamb - 0.18, head, WALL_BACK), Vector3(1.0, head + 0.3, WALL_FACE + 0.08), s.vary(TRIM, 0.02))
		s.block(Vector3(0.82, head - 0.02, WALL_BACK), Vector3(1.0, head + 0.42, WALL_FACE + 0.12), s.vary(TRIM, 0.03))
	s.block(Vector3(jamb - 0.18, 0.0, WALL_BACK), Vector3(jamb, head if upper else CELL.y, WALL_FACE + 0.08),
			s.vary(TRIM, 0.02))
	if mirrored:
		s.pop()
	return s


## A third of a column: its base, a length of shaft, or its capital. It
## stands on the cell's +Z edge.
static func _column(part: String) -> Sculpt:
	var s := Sculpt.new(500)
	var at := Vector2(0.0, 1.0)
	var shaft := s.vary(STONE, 0.02).lightened(0.08)
	match part:
		"base":
			s.box(Vector3(0.0, 0.14, 1.0), Vector3(0.9, 0.28, 0.9), s.vary(TRIM, 0.02))
			s.prism(at, 0.44, 0.28, 0.36, TRIM)
			s.prism(at, 0.44, 0.36, 0.5, TRIM, 8, 0.33)
			s.prism(at, 0.3, 0.5, CELL.y, shaft)
		"shaft":
			s.prism(at, 0.3, 0.0, CELL.y, shaft)
			s.prism(at, 0.34, 0.66, 0.8, TRIM)
		"capital":
			s.prism(at, 0.3, 0.0, 0.72, shaft)
			s.prism(at, 0.35, 0.72, 0.8, TRIM)
			s.prism(at, 0.32, 0.8, 1.22, s.vary(TRIM, 0.02), 8, 0.52)
			s.box(Vector3(0.0, 1.36, 1.0), Vector3(1.12, 0.28, 1.12), s.vary(TRIM, 0.02))
	return s


## How high the underside of the arcade is at [param x] across the room,
## above where its arches spring. Nothing, over a column.
static func _soffit(x: float) -> float:
	var out := absf(x)
	if absf(out - PIER) < 0.42:
		return 0.0
	if out < PIER:
		return _arch(out, PIER - 0.42, 2.66)
	var half := (5.75 - PIER - 0.42) / 2.0
	return _arch(absf(out - (PIER + 0.42 + half)), half, 2.0)


## The part of the arcade that crosses the [param cell]th cell from the
## west wall. It stands on the cell's +Z edge and is two cells high.
static func _arcade(cell: int) -> Sculpt:
	var s := Sculpt.new(600 + cell)
	var middle := -5.0 + cell * 2.0  # of this cell, across the room
	var steps := 40
	var outline := PackedVector2Array()
	for i in steps + 1:
		var x := -1.0 + 2.0 * i / steps
		outline.append(Vector2(x, _soffit(middle + x)))
	outline.append(Vector2(1.0, ARCADE_HEIGHT))
	outline.append(Vector2(-1.0, ARCADE_HEIGHT))
	s.slab_xy(outline, 0.76, 1.24, s.vary(STONE, 0.02))
	# A moulding round each arch, as wide all the way round, and a cornice
	# under the gallery's edge.
	# The moulding's underside hangs a little below the arch's own: two
	# faces in one plane flicker through each other.
	var raised: Array[Vector2] = []
	var lowered: Array[Vector2] = []
	for i in steps + 1:
		var x := -1.0 + 2.0 * i / steps
		var slope := (_soffit(middle + x + 0.01) - _soffit(middle + x - 0.01)) / 0.02
		var out := Vector2(-slope, 1.0).normalized()  # square to the curve, upward
		var lifted := outline[i] + out * 0.17
		raised.append(Vector2(clampf(lifted.x, -1.0, 1.0), minf(lifted.y, ARCADE_HEIGHT - 0.18)))
		var dropped := outline[i] - out * 0.025
		lowered.append(Vector2(clampf(dropped.x, -1.0, 1.0), maxf(dropped.y, 0.0)))
	for i in steps:
		if outline[i].y < 0.02 and outline[i + 1].y < 0.02:
			continue
		var band := PackedVector2Array([lowered[i], lowered[i + 1], raised[i + 1], raised[i]])
		if absf(Geometry2D.triangulate_polygon(band).size()) < 3:
			continue  # too thin to be anything
		s.slab_xy(band, 0.71, 1.29, TRIM)
	# Its top stands a hair proud of the gallery's flagstones, which lap onto it.
	s.block(Vector3(-1.0, ARCADE_HEIGHT - 0.18, 0.69), Vector3(1.0, ARCADE_HEIGHT + 0.004, 1.31), s.vary(TRIM, 0.02))
	s.block(Vector3(-1.0, ARCADE_HEIGHT - 0.26, 0.72), Vector3(1.0, ARCADE_HEIGHT - 0.18, 1.28), s.vary(TRIM, 0.03))
	return s


## The floor of the gallery: flagstones on boards on joists. Its top is at
## the bottom of the cell it is put in.
static func _gallery() -> Sculpt:
	var s := Sculpt.new(700)
	_flags(s, 1, 0.0)
	s.block(Vector3(-1.0, -0.2, -1.0), Vector3(1.0, -0.1, 1.0), WOOD_LIGHT)
	for x: float in [-0.66, 0.0, 0.66]:
		s.block(Vector3(x - 0.09, -0.42, -1.0), Vector3(x + 0.09, -0.2, 1.0), s.vary(WOOD, 0.02))
	return s


## A length of balustrade along the cell's +Z edge. With [param post] it
## ends in a heavier post on that side, where the balustrade stops.
static func _balustrade(post: float) -> Sculpt:
	var s := Sculpt.new(800)
	var z := 1.1
	s.block(Vector3(-1.0, 0.0, z - 0.1), Vector3(1.0, 0.1, z + 0.1), s.vary(TRIM, 0.02))
	s.block(Vector3(-1.0, 0.9, z - 0.11), Vector3(1.0, 1.02, z + 0.11), s.vary(TRIM, 0.02))
	for i in 6:
		var x := -0.833 + i * 0.333
		if post != 0.0 and absf(x - post * 0.83) < 0.2:
			continue
		s.prism(Vector2(x, z), 0.045, 0.1, 0.42, TRIM, 6, 0.085)
		s.prism(Vector2(x, z), 0.085, 0.42, 0.9, TRIM, 6, 0.04)
	if post != 0.0:
		var x := post * 0.83
		s.box(Vector3(x, 0.62, z), Vector3(0.3, 1.24, 0.3), s.vary(TRIM, 0.02).darkened(0.08))
		s.box(Vector3(x, 1.27, z), Vector3(0.38, 0.07, 0.38), TRIM)
		s.prism(Vector2(x, z), 0.03, 1.3, 1.42, BRASS, 8, 0.12, "metal")
		s.prism(Vector2(x, z), 0.12, 1.42, 1.54, BRASS, 8, 0.03, "metal")
	return s


## A cell of bookshelves against the wall: the lowest stands on a closed
## base, the highest ends in a cornice.
static func _shelf(level: String, seed_number: int) -> Sculpt:
	var s := Sculpt.new(900 + seed_number * 7 + level.hash() % 40)
	var back := WALL_FACE + 0.02
	var front := -0.3
	s.block(Vector3(-1.0, 0.0, back), Vector3(1.0, CELL.y, back + 0.03), WOOD.darkened(0.3))
	for x: float in [-1.0, 0.94]:
		s.block(Vector3(x, 0.0, back), Vector3(x + 0.06, CELL.y, front), s.vary(WOOD, 0.015))
	var boards: Array[float] = [0.0, 0.375, 0.75, 1.125]
	if level == "low":
		s.block(Vector3(-0.94, 0.0, back), Vector3(0.94, 0.36, front - 0.03), s.vary(WOOD, 0.015))
		for x: float in [-0.47, 0.47]:  # two panelled doors
			s.block(Vector3(x - 0.38, 0.06, front - 0.03), Vector3(x + 0.38, 0.3, front - 0.01), WOOD_LIGHT)
			s.box(Vector3(x + (0.3 if x < 0.0 else -0.3), 0.18, front), Vector3(0.03, 0.03, 0.03), BRASS, "metal")
		boards = [0.375, 0.75, 1.125]
	if level == "high":
		s.block(Vector3(-1.0, 1.36, back), Vector3(1.0, CELL.y, front + 0.06), s.vary(WOOD, 0.015))
		s.block(Vector3(-1.0, 1.3, back), Vector3(1.0, 1.36, front + 0.02), WOOD_LIGHT)
		boards = [0.0, 0.375, 0.75]
	for board in boards:
		s.block(Vector3(-0.94, board, back), Vector3(0.94, board + 0.04, front), s.vary(WOOD_LIGHT, 0.02))
		var x := -0.92
		var room := 0.3  # between one board and the next
		while x < 0.86:
			var roll := s.chance()
			if roll < 0.07:
				x += s.chance(0.08, 0.22)  # a gap
			elif roll < 0.13:  # a few books lying flat
				var long := s.chance(0.2, 0.26)
				for i in 3:
					s.block(Vector3(x, board + 0.04 + i * 0.05, front - 0.26), Vector3(x + long - i * 0.015,
							board + 0.085 + i * 0.05, front - 0.04), s.vary(s.pick(BOOKS), 0.03))
				x += long + 0.02
			elif roll < 0.17:  # a bottle of something that glows
				s.prism(Vector2(x + 0.06, front - 0.14), 0.05, board + 0.04, board + 0.17, s.pick(POTIONS), 8, 0.05, "glow")
				s.prism(Vector2(x + 0.06, front - 0.14), 0.02, board + 0.17, board + 0.24, Color(0.75, 0.8, 0.85), 6)
				x += 0.14
			else:
				var wide := s.chance(0.04, 0.095)
				var tall := s.chance(0.19, room)
				var face := front - s.chance(0.03, 0.08)
				var cover: Color = s.vary(s.pick(BOOKS), 0.03)
				s.block(Vector3(x, board + 0.04, face - s.chance(0.17, 0.24)), Vector3(x + wide, board + 0.04 + tall, face), cover)
				if s.chance() < 0.3:  # a band of gilt on the spine
					s.block(Vector3(x, board + 0.04 + tall * 0.72, face), Vector3(x + wide, board + 0.04 + tall * 0.8, face + 0.003),
							BRASS, "metal")
				x += wide + 0.004
	return s


## A thin wall with stone on both faces, standing on the cell's -Z edge: it
## divides two rooms, or shuts in a shaft. With [param door] it has a
## doorway through its middle: "low" is the cell the doorway stands in,
## "high" the cell over it, with the lintel.
static func _partition(bond: int, door: String) -> Sculpt:
	var s := Sculpt.new(1100 + bond + door.hash() % 30)
	var half := 0.6    # of the doorway
	var head := 0.7    # where the doorway ends in its upper cell
	for face in 2:
		# The second face is the first seen from the other side of the edge.
		s.push(Transform3D.IDENTITY if face == 0
				else Transform3D(Basis.from_scale(Vector3(1.0, 1.0, -1.0)), Vector3(0.0, 0.0, -2.0)))
		match door:
			"":
				s.block(Vector3(-1.0, 0.0, -1.0), Vector3(1.0, CELL.y, -0.88), MORTAR)
				_courses(s, -1.0, 1.0, 0.0, CELL.y, bond, -0.87, -0.92)
			"low":
				for side: float in [-1.0, 1.0]:
					var from := minf(side * (half + 0.12), side)
					var to := maxf(side * (half + 0.12), side)
					s.block(Vector3(from, 0.0, -1.0), Vector3(to, CELL.y, -0.88), MORTAR)
					_courses(s, from, to, 0.0, CELL.y, bond, -0.87, -0.92)
					s.block(Vector3(minf(side * half, side * (half + 0.12)), 0.0, -1.0),
							Vector3(maxf(side * half, side * (half + 0.12)), CELL.y, -0.82), s.vary(TRIM, 0.02))
			"high":
				for side: float in [-1.0, 1.0]:
					var from := minf(side * (half + 0.12), side)
					var to := maxf(side * (half + 0.12), side)
					s.block(Vector3(from, 0.0, -1.0), Vector3(to, CELL.y, -0.88), MORTAR)
					_courses(s, from, to, 0.0, CELL.y, bond, -0.87, -0.92)
					s.block(Vector3(minf(side * half, side * (half + 0.12)), 0.0, -1.0),
							Vector3(maxf(side * half, side * (half + 0.12)), head, -0.82), s.vary(TRIM, 0.02))
				s.block(Vector3(-half - 0.12, head + 0.26, -1.0), Vector3(half + 0.12, CELL.y, -0.88), MORTAR)
				_courses(s, -half - 0.12, half + 0.12, head + 0.26, CELL.y, 0, -0.87, -0.92)
				s.block(Vector3(-half - 0.2, head, -1.0), Vector3(half + 0.2, head + 0.26, -0.8), s.vary(TRIM, 0.02))
		s.pop()
	return s


## A coffer of the ceiling: beams round a panel painted the blue of the
## night sky, some with a star in gold. It hangs from the bottom of the
## cell it is put in.
static func _ceiling(star: bool) -> Sculpt:
	var s := Sculpt.new(1000 + int(star))
	for turn in 4:
		s.push(Transform3D(Basis(Vector3.UP, turn * PI / 2.0), Vector3.ZERO))
		s.block(Vector3(-1.0, -0.32, -1.0), Vector3(1.0, 0.0, -0.86), s.vary(WOOD, 0.015))
		s.block(Vector3(-0.86, -0.12, -0.86), Vector3(0.86, -0.06, -0.78), WOOD_LIGHT)
		s.pop()
	s.block(Vector3(-0.86, -0.06, -0.86), Vector3(0.86, 0.0, 0.86), NIGHT)
	if star:
		var points := PackedVector2Array()
		for i in 8:
			var angle := TAU * i / 8.0
			points.append(Vector2(cos(angle), sin(angle)) * (0.34 if i % 2 == 0 else 0.09))
		s.slab_xz(points, -0.075, -0.06, GOLD, "glow")
		for at: Vector2 in [Vector2(0.5, 0.45), Vector2(-0.55, -0.3), Vector2(-0.35, 0.55), Vector2(0.45, -0.5)]:
			s.box(Vector3(at.x, -0.065, at.y), Vector3(0.04, 0.012, 0.04), GOLD, "glow")
	else:
		for at: Vector2 in [Vector2(0.3, -0.25), Vector2(-0.4, 0.35), Vector2(0.1, 0.55)]:
			s.box(Vector3(at.x, -0.065, at.y), Vector3(0.03, 0.012, 0.03), GOLD, "glow")
	return s
