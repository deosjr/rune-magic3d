extends Node3D
## A chamber of the tower, built on a grid from the pieces in the library:
## a hall twelve metres square and twelve high, with a gallery across its
## north side carried on an arcade of two columns, a wall of books under
## the gallery, a tall window of stained glass in each side wall and a
## coffered ceiling painted with stars.
##
## Three grid maps share the room, since a cell of one map holds one piece:
## one for floors and ceiling, one for walls, one for what stands in front
## of them. Cell (0, 0, 0) is the room's north-west corner at floor level.
##
## What is not on the grid hangs or lies in the room as a prop: the inlaid
## floor round the plate, a carpet from the entrance, two banners, the
## moonlight from the windows and two lanterns under the gallery.
##
## This node only dresses the room. The floor, walls and gallery are solid
## by plain boxes the wing adds, and the plate, the braziers and the gate
## are the wing's too. Columns, balustrade and shelves are solid by the
## shapes their pieces carry.

const Pieces := preload("res://tower/pieces.gd")
const Sculpt := preload("res://tower/sculpt.gd")
const Glyph := preload("res://magic/glyph.gd")
const Runes := preload("res://magic/runes.gd")

const CELLS := 6          ## Across the room, each way.
const LEVELS := 8         ## Up to the ceiling.
const GALLERY_LEVEL := 5  ## The level whose floor is the gallery's.
const HEIGHT := LEVELS * 1.5   ## The ceiling, above the floor (m).
const GALLERY := GALLERY_LEVEL * 1.5  ## The gallery's floor, above the hall's (m).
const MOON := Color(0.6, 0.74, 1.0)
const LAMP := Color(1.0, 0.72, 0.4)

var plate_at := Vector3(0.0, 0.0, 0.6)  ## Where the plate lies, from the middle of the room: the inlay goes round it.

var _floors: GridMap
var _walls: GridMap
var _fittings: GridMap


func _ready() -> void:
	_floors = _map("Floors")
	_walls = _map("Walls")
	_fittings = _map("Fittings")
	_lay_floors()
	_raise_walls()
	_fit_out()
	_add_props()
	_add_lights()


func _map(map_name: String) -> GridMap:
	var map := GridMap.new()
	map.name = map_name
	map.mesh_library = Pieces.library()
	map.cell_size = Pieces.CELL
	map.cell_center_y = false
	map.position = Vector3(-CELLS, 0.0, -CELLS)  # so that cell (0, 0, 0) is the north-west corner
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
			if z < 2:
				_put(_floors, x, GALLERY_LEVEL, z, "gallery")


func _raise_walls() -> void:
	var last := CELLS - 1
	for level in LEVELS:
		var kind := "wall_"
		if level == 0:
			kind = "wall_base_"
		elif level == GALLERY_LEVEL - 1 or level == LEVELS - 1:
			kind = "wall_band_"
		kind += str(level % 2)
		# The corners: a wall on two sides, turned to each corner in turn.
		_put(_walls, 0, level, 0, kind + "_corner")
		_put(_walls, last, level, 0, kind + "_corner", -PI / 2.0)
		_put(_walls, last, level, last, kind + "_corner", PI)
		_put(_walls, 0, level, last, kind + "_corner", PI / 2.0)
		for i in range(1, last):
			_put(_walls, i, level, 0, kind)                 # north
			_put(_walls, i, level, last, kind, PI)          # south
			_put(_walls, 0, level, i, kind, PI / 2.0)       # west
			_put(_walls, last, level, i, kind, -PI / 2.0)   # east
	# A tall window in each side wall, over the middle of the hall.
	for side: Array in [[0, PI / 2.0], [last, -PI / 2.0]]:
		_put(_walls, side[0], 3, 3, "window_bottom", side[1])
		_put(_walls, side[0], 4, 3, "window_middle", side[1])
		_put(_walls, side[0], 5, 3, "window_top", side[1])
	# The way in, in the middle of the south wall.
	_put(_walls, 2, 0, last, "door_low_neg", PI)
	_put(_walls, 3, 0, last, "door_low_pos", PI)
	_put(_walls, 2, 1, last, "door_high_neg", PI)
	_put(_walls, 3, 1, last, "door_high_pos", PI)


func _fit_out() -> void:
	for x: int in [1, 4]:
		_put(_fittings, x, 0, 1, "column_base")
		_put(_fittings, x, 1, 1, "column_shaft")
		_put(_fittings, x, 2, 1, "column_capital")
	for x in CELLS:
		_put(_fittings, x, 3, 1, "arcade_%d" % x)
		for level in 3:
			_put(_fittings, x, level, 0, "shelf_%s_%d" % [["low", "mid", "high"][level], (x + level * 2) % 3])
	# A balustrade along the gallery's edge, open in the middle.
	_put(_fittings, 0, GALLERY_LEVEL, 1, "balustrade")
	_put(_fittings, 1, GALLERY_LEVEL, 1, "balustrade_end_pos")
	_put(_fittings, 4, GALLERY_LEVEL, 1, "balustrade_end_neg")
	_put(_fittings, 5, GALLERY_LEVEL, 1, "balustrade")


func _add_props() -> void:
	# The floor round the plate, inlaid: rings of pale stone, night blue and brass.
	var inlay := Sculpt.new(11)
	var middle := Vector2(plate_at.x, plate_at.z)
	inlay.prism(middle, 2.3, 0.0, 0.012, Pieces.TRIM, 16)
	inlay.prism(middle, 2.12, 0.012, 0.018, Pieces.NIGHT, 16)
	inlay.prism(middle, 1.5, 0.018, 0.024, Pieces.BRASS, 16, -1.0, "metal")
	inlay.prism(middle, 1.42, 0.024, 0.03, Pieces.FLAG.darkened(0.25), 16)
	for i in 8:
		var angle := TAU * (i + 0.5) / 8.0
		inlay.prism(middle + Vector2(cos(angle), sin(angle)) * 1.8, 0.1, 0.018, 0.026, Pieces.BRASS, 8, -1.0, "metal")
	_prop("Inlay", inlay)

	# A carpet from the door to the inlay.
	var carpet := Sculpt.new(12)
	carpet.block(Vector3(-0.8, 0.0, 3.0), Vector3(0.8, 0.008, 5.5), Pieces.BRASS.darkened(0.35))
	carpet.block(Vector3(-0.7, 0.008, 3.1), Vector3(0.7, 0.012, 5.4), Color(0.36, 0.06, 0.08))
	carpet.block(Vector3(-0.45, 0.012, 3.3), Vector3(0.45, 0.014, 5.2), Color(0.28, 0.04, 0.07))
	_prop("Carpet", carpet)

	# A banner over each column, with a rune on it.
	for side: float in [-1.0, 1.0]:
		var banner := Sculpt.new(13)
		var x := side * Pieces.PIER
		var z := -1.68
		banner.block(Vector3(x - 0.62, GALLERY - 0.36, z - 0.02), Vector3(x + 0.62, GALLERY - 0.3, z + 0.04), Pieces.BRASS, "metal")
		banner.block(Vector3(x - 0.5, GALLERY - 2.7, z), Vector3(x + 0.5, GALLERY - 0.32, z + 0.02), Pieces.NIGHT)
		banner.slab_xy(PackedVector2Array([Vector2(x - 0.5, GALLERY - 2.7), Vector2(x + 0.5, GALLERY - 2.7),
				Vector2(x, GALLERY - 3.25)]), z, z + 0.02, Pieces.NIGHT)
		for edge: float in [-0.5, 0.44]:
			banner.block(Vector3(x + edge, GALLERY - 2.7, z + 0.02), Vector3(x + edge + 0.06, GALLERY - 0.32, z + 0.026),
					Pieces.BRASS, "metal")
		_prop("Banner", banner)
		var rune := MeshInstance3D.new()
		rune.mesh = Glyph.mesh(Runes.strokes(Runes.TAP if side < 0.0 else Runes.CAST), 0.62, 0.06)
		rune.material_override = Sculpt.material("glow").duplicate()
		rune.material_override.vertex_color_use_as_albedo = false
		rune.material_override.cull_mode = BaseMaterial3D.CULL_DISABLED
		rune.material_override.albedo_color = Pieces.GOLD
		rune.position = Vector3(x, GALLERY - 1.4, z + 0.03)
		add_child(rune)

	# A lantern on a chain under each end of the gallery.
	for side: float in [-1.0, 1.0]:
		var lantern := Sculpt.new(14)
		var at := Vector3(side * 4.6, 3.5, -3.9)
		lantern.block(Vector3(at.x - 0.012, at.y + 0.4, at.z - 0.012), Vector3(at.x + 0.012, GALLERY - 0.4, at.z + 0.012),
				Pieces.MORTAR)
		lantern.prism(Vector2(at.x, at.z), 0.2, at.y + 0.3, at.y + 0.4, Pieces.BRASS, 6, 0.04, "metal")
		lantern.prism(Vector2(at.x, at.z), 0.17, at.y - 0.02, at.y + 0.3, Color(1.0, 0.8, 0.5), 6, -1.0, "glow")
		lantern.prism(Vector2(at.x, at.z), 0.2, at.y - 0.08, at.y - 0.02, Pieces.BRASS, 6, -1.0, "metal")
		for i in 6:
			var angle := TAU * i / 6.0
			lantern.box(at + Vector3(cos(angle) * 0.18, 0.14, sin(angle) * 0.18), Vector3(0.025, 0.36, 0.025), Pieces.BRASS, "metal")
		_prop("Lantern", lantern)

	# Moonlight through each window: a beam in the dusty air, down across
	# the hall to the floor by the plate. The two cross there.
	for side: float in [-1.0, 1.0]:
		var beam := Sculpt.new(15)
		var wall := side * 5.6
		var slope := -side * 4.3 / 6.0  # how far it goes across for each metre it comes down
		var top := 8.7
		var bottom := 5.0
		var z0 := 0.45
		var z1 := 1.55
		var bright := Color(MOON, 0.04)
		var faded := Color(MOON, 0.0)
		var corners: Array[Vector3] = [
			Vector3(wall, top, z0), Vector3(wall, top, z1), Vector3(wall, bottom, z1), Vector3(wall, bottom, z0)]
		for i in 4:
			var a := corners[i]
			var b := corners[(i + 1) % 4]
			var a_down := Vector3(a.x + slope * a.y, 0.02, a.z)
			var b_down := Vector3(b.x + slope * b.y, 0.02, b.z)
			var normal := (b - a).cross(a_down - a).normalized()
			# Two triangles with their own colours: bright at the window, gone at the floor.
			beam.tri(a, b, b_down, normal, bright, "shaft")
			beam.tri(a, b_down, a_down, normal, bright, "shaft")
			_fade_last(beam, 6, bright, faded)
		_prop("Moonbeam", beam).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Sets the colours of the last [param count] corners put on the shaft
## surface: [param bright] up at the window, [param faded] down at the floor.
func _fade_last(sculpt: Sculpt, count: int, bright: Color, faded: Color) -> void:
	var colors: PackedColorArray = sculpt._faces["shaft"][2]
	var positions: PackedVector3Array = sculpt._faces["shaft"][0]
	for i in count:
		var at := colors.size() - count + i
		# Whichever order the corners ended up in, the ones up at the window are the bright ones.
		colors[at] = bright if positions[at].y > 1.0 else faded
	sculpt._faces["shaft"][2] = colors


func _prop(prop_name: String, sculpt: Sculpt) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.name = prop_name
	prop.mesh = sculpt.mesh()
	add_child(prop, true)
	return prop


func _add_lights() -> void:
	# Moonlight: a cool pool where each beam lands.
	for side: float in [-1.0, 1.0]:
		var moon := SpotLight3D.new()
		moon.light_color = MOON
		moon.light_energy = 5.0
		moon.spot_range = 13.0
		moon.spot_angle = 13.0
		moon.spot_attenuation = 0.6
		moon.position = Vector3(side * 5.5, 6.9, 1.0)
		add_child(moon)
		moon.look_at(to_global(Vector3(side * 5.5 - side * 4.3 * 1.15, 0.0, 1.0)), Vector3.FORWARD)
	# The lanterns: a little warm light on the books.
	for side: float in [-1.0, 1.0]:
		var lamp := OmniLight3D.new()
		lamp.light_color = LAMP
		lamp.light_energy = 1.1
		lamp.omni_range = 6.0
		lamp.position = Vector3(side * 4.6, 3.6, -3.9)
		add_child(lamp)
	# Up on the gallery: the glow of the gate, and a lamp to each side of it.
	var gate_glow := OmniLight3D.new()
	gate_glow.light_color = Color(1.0, 0.62, 0.2)
	gate_glow.light_energy = 1.6
	gate_glow.omni_range = 7.0
	gate_glow.position = Vector3(0.0, GALLERY + 1.4, -4.9)
	add_child(gate_glow)
	# The night sky painted overhead gives a little back, to the upper walls.
	var sky := OmniLight3D.new()
	sky.light_color = MOON
	sky.light_energy = 0.9
	sky.omni_range = 11.0
	sky.omni_attenuation = 0.6
	sky.position = Vector3(0.0, HEIGHT - 1.6, 1.0)
	add_child(sky)
	# The room's own dim air, in place of the daylight outside.
	var air := ReflectionProbe.new()
	air.name = "Air"
	air.size = Vector3(CELLS * 2.0, HEIGHT, CELLS * 2.0)
	air.position.y = HEIGHT / 2.0
	air.interior = true
	air.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	air.ambient_color = Color(0.3, 0.36, 0.55)
	air.ambient_color_energy = 0.35
	air.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(air)
