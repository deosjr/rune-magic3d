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
const BAND := Color(0.34, 0.22, 0.13, 0.54)   ## What is painted round a column: vermilion, and drawn round in ink (see Sculpt.drawn).
const CRACK := Color(0.05, 0.05, 0.07, 0.78)  ## A crack: ink, and drawn round in ink.
const DRAWN_WALLS := 3      ## How many kinds of plain wall have stones drawn on them: with one stone, two and three.
const PIER := 3.0           ## How far from the middle of the room each column of the arcade stands (m).

static var _library: MeshLibrary


## The library, made once.
static func library() -> MeshLibrary:
	if _library != null:
		return _library
	_library = MeshLibrary.new()
	_add("floor", _floor(false))
	_add("floor_drawn", _floor(true))
	_add("floor_cracked", _floor(false, true))
	for bond in 2:
		for corner in [false, true]:
			var suffix := "%d%s" % [bond, "_corner" if corner else ""]
			_add("wall_" + suffix, _wall(bond, "plain", corner))
			if not corner:
				for stones in range(1, DRAWN_WALLS + 1):
					_add("wall_%s_drawn_%d" % [suffix, stones], _wall(bond, "plain", corner, stones))
				_add("wall_%s_cracked" % suffix, _wall(bond, "plain", corner, 0, true))
			_add("wall_base_" + suffix, _wall(bond, "base", corner))
			_add("wall_band_" + suffix, _wall(bond, "band", corner))
	for part: String in ["bottom", "middle", "top"]:
		_add("window_" + part, _window(part))
	for side: String in ["pos", "neg"]:
		_add("door_low_" + side, _doorway(false, side == "neg"))
		_add("door_high_" + side, _doorway(true, side == "neg"))
	_add("column_base", _column("base"), _column_shape())
	_add("column_shaft", _column("shaft"), _column_shape())
	_add("column_shaft_cracked", _column("shaft", true), _column_shape())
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


## Flagstones: the top of the floor is at the bottom of the cell. The floor
## is one clear colour; on a piece that is [param drawn], one flag is a
## little darker than the rest and drawn round in ink, to say what the
## floor is made of.
static func _floor(drawn: bool, cracked := false) -> Sculpt:
	var s := Sculpt.new(100 + int(drawn))
	_flags(s, drawn, 0.0)
	if cracked:
		for path: Array in [[Vector2(-0.7, -0.5), Vector2(-0.3, -0.3), Vector2(0.0, -0.45), Vector2(0.35, -0.1), Vector2(0.62, 0.22)],
				[Vector2(0.0, -0.45), Vector2(0.12, -0.72), Vector2(0.32, -0.84)]]:
			s.slab_xz(_crack(path, 0.014), 0.0, 0.004, CRACK)
	return s


## The outline of a crack that runs along [param path]: a sliver, nothing
## wide at its two ends and [param widest] in between.
static func _crack(path: Array, widest: float) -> PackedVector2Array:
	var one_side := PackedVector2Array()
	var other_side := PackedVector2Array()
	var last := path.size() - 1
	for i in range(1, last):
		var along: Vector2 = (path[i + 1] - path[i - 1]).normalized()
		var out := Vector2(-along.y, along.x) * widest / 2.0 * (0.45 + 0.55 * sin(PI * i / last))
		one_side.append(path[i] + out)
		other_side.append(path[i] - out)
	var outline := PackedVector2Array([path[0]])
	outline.append_array(one_side)
	outline.append(path[last])
	other_side.reverse()
	outline.append_array(other_side)
	return outline


## Lays flagstones over a cell, their tops at [param top].
static func _flags(s: Sculpt, drawn: bool, top: float) -> void:
	s.block(Vector3(-1.0, top - 0.12, -1.0), Vector3(1.0, top, 1.0), FLAG.darkened(0.12))
	if drawn:
		s.block(Vector3(-0.4, top - 0.1, -1.0), Vector3(0.8, top + 0.004, 0.0), Sculpt.drawn(FLAG.darkened(0.22)))


## Which floor piece lies in a cell of a room: a drawn one here and there,
## never two side by side, and a cracked one more seldom still.
static func floor_for(x: int, z: int) -> String:
	if (x * 5 + z * 11) % 23 == 9:
		return "floor_cracked"
	return "floor_drawn" if (x * 5 + z * 11) % 9 == 4 else "floor"


## A wall of cut stone between two heights, across the cell or part of it.
## The wall is one clear colour. [param drawn] is how many stones of it are
## a little darker or lighter than the rest and drawn round in ink, to say
## what the wall is made of: never one that runs on into the next cell.
## [param bond] shifts every other course by half a block, so that walls
## stacked a cell above another keep their bond.
static func _courses(s: Sculpt, x0: float, x1: float, y0: float, y1: float, bond: int,
		face := WALL_FACE, back := WALL_BACK + 0.4, drawn := 0) -> void:
	s.block(Vector3(x0, y0, back), Vector3(x1, y1, face), STONE)
	if drawn == 0:
		return
	# Every whole stone that does not run on into the next cell: some of them, darker and lighter by turns.
	var whole: Array[Vector2] = []
	var row := bond
	var y := y0
	while y < y1 - 0.01:
		var x := x0 + (0.5 if row % 2 == 1 else 0.0)
		while x + 1.0 < x1 + 0.01 - (0.5 if row % 2 == 1 else 0.0):
			whole.append(Vector2(x, y))
			x += 1.0
		y += 0.5
		row += 1
	var tones: Array[Color] = [STONE.darkened(0.2), STONE.lightened(0.16), STONE.darkened(0.1)]
	for which in drawn:
		if whole.is_empty():
			break
		var at: Vector2 = whole.pop_at(int(s.chance(0.0, whole.size() - 0.001)))
		s.block(Vector3(at.x, at.y, back), Vector3(at.x + 1.0, at.y + 0.5, face + 0.006),
				Sculpt.drawn(tones[which % tones.size()], which))


## A stretch of wall. With [param corner] a second stretch stands along the
## cell's -X edge, for a corner of the room.
static func _wall(bond: int, kind: String, corner: bool, drawn := 0, cracked := false) -> Sculpt:
	var s := Sculpt.new(200 + bond + kind.hash() % 50 + drawn * 17)
	if cracked:
		# One crack for each bond, with a branch: down from near the top, or up from near the foot.
		var paths: Array = [[Vector2(-0.3, 1.36), Vector2(-0.22, 1.12), Vector2(-0.36, 0.9), Vector2(-0.2, 0.66), Vector2(-0.27, 0.4)],
				[Vector2(-0.36, 0.9), Vector2(-0.54, 0.82), Vector2(-0.62, 0.66)]]
		if bond == 1:
			paths = [[Vector2(0.5, 0.14), Vector2(0.42, 0.4), Vector2(0.56, 0.62), Vector2(0.46, 0.86), Vector2(0.52, 1.1)],
					[Vector2(0.56, 0.62), Vector2(0.74, 0.7), Vector2(0.84, 0.88)]]
		for path: Array in paths:
			s.slab_xy(_crack(path, 0.014), WALL_FACE, WALL_FACE + 0.004, CRACK)
	for turn in (2 if corner else 1):
		s.push(Transform3D(Basis(Vector3.UP, turn * PI / 2.0), Vector3.ZERO))
		s.block(Vector3(-1.0, 0.0, WALL_BACK), Vector3(1.0, CELL.y, WALL_FACE - 0.03), STONE)
		_courses(s, -1.0, 1.0, 0.0, CELL.y, bond, WALL_FACE, WALL_BACK + 0.4, drawn)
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
static func _column(part: String, cracked := false) -> Sculpt:
	var s := Sculpt.new(500)
	var at := Vector2(0.0, 1.0)
	var shaft := STONE.lightened(0.08)
	if cracked:
		# Down one face of it: a face of the shaft is as far from its middle as its corners are, less a little.
		s.push(Transform3D(Basis.IDENTITY, Vector3(at.x, 0.0, at.y)))
		s.slab_xy(_crack([Vector2(0.03, 1.34), Vector2(-0.03, 1.1), Vector2(0.05, 0.92), Vector2(-0.01, 0.74), Vector2(0.02, 0.56)],
				0.012), 0.3 * cos(PI / 8.0), 0.3 * cos(PI / 8.0) + 0.004, CRACK)
		s.pop()
	match part:
		"base":
			s.box(Vector3(0.0, 0.14, 1.0), Vector3(0.9, 0.28, 0.9), TRIM)
			s.prism(at, 0.44, 0.28, 0.36, TRIM)
			s.prism(at, 0.44, 0.36, 0.5, TRIM, 8, 0.33)
			s.prism(at, 0.3, 0.5, CELL.y, shaft)
		"shaft":
			s.prism(at, 0.3, 0.0, CELL.y, shaft)
			s.prism(at, 0.34, 0.66, 0.8, TRIM)
			s.prism(at, 0.303, 0.34, 0.5, BAND)  # a band painted round it, under the ring
		"capital":
			s.prism(at, 0.3, 0.0, 0.72, shaft)
			s.prism(at, 0.35, 0.72, 0.8, TRIM)
			s.prism(at, 0.32, 0.8, 1.22, TRIM, 8, 0.52)
			s.box(Vector3(0.0, 1.36, 1.0), Vector3(1.12, 0.28, 1.12), TRIM)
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
	_flags(s, false, 0.0)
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
## night sky, and nothing else, but for a star in gold on a few of them. It
## hangs from the bottom of the cell it is put in.
static func _ceiling(star: bool) -> Sculpt:
	var s := Sculpt.new(1000 + int(star))
	for turn in 4:
		s.push(Transform3D(Basis(Vector3.UP, turn * PI / 2.0), Vector3.ZERO))
		s.block(Vector3(-1.0, -0.32, -1.0), Vector3(1.0, 0.0, -0.86), WOOD)
		s.pop()
	s.block(Vector3(-0.86, -0.06, -0.86), Vector3(0.86, 0.0, 0.86), NIGHT)
	if star:
		var points := PackedVector2Array()
		for i in 8:
			var angle := TAU * i / 8.0
			points.append(Vector2(cos(angle), sin(angle)) * (0.34 if i % 2 == 0 else 0.09))
		s.slab_xz(points, -0.075, -0.06, GOLD, "glow")
	return s
