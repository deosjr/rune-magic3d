extends RefCounted
## Builds a mesh out of simple solids, for a piece of the tower.
##
## Every solid is given a colour and goes on one of a few surfaces, which
## differ in what they are made of: stone and wood take the light, metal
## shines, glow is lit from within and shaft is a beam of light in dusty
## air. Faces are flat, each with its own normal, so pieces read as cut
## stone and not as something soft.
##
## A transform can be pushed, and everything made until it is popped is
## moved by it: that is how a piece is mirrored or a part of it set askew.

const SURFACES := ["stone", "metal", "glow", "shaft"]

static var _materials := {}

var _faces := {}  ## Surface -> [vertices, normals, colours].
var _moves: Array[Transform3D] = [Transform3D.IDENTITY]
var _rng := RandomNumberGenerator.new()


func _init(seed_number := 1) -> void:
	_rng.seed = seed_number
	for surface: String in SURFACES:
		_faces[surface] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]


## A number between [param low] and [param high], the same every time for
## the same seed and the same calls before it.
func chance(low := 0.0, high := 1.0) -> float:
	return _rng.randf_range(low, high)


func pick(options: Array) -> Variant:
	return options[_rng.randi_range(0, options.size() - 1)]


## A colour a little lighter or darker than [param color], as one stone
## differs from the next.
func vary(color: Color, amount := 0.06) -> Color:
	var shift := _rng.randf_range(-amount, amount)
	return Color(clampf(color.r + shift, 0.0, 1.0), clampf(color.g + shift, 0.0, 1.0),
			clampf(color.b + shift * 0.9, 0.0, 1.0), color.a)


func push(move: Transform3D) -> void:
	_moves.append(_moves.back() * move)


func pop() -> void:
	_moves.pop_back()


## One triangle, facing the way [param normal] points.
func tri(a: Vector3, b: Vector3, c: Vector3, normal: Vector3, color: Color, surface := "stone") -> void:
	var move: Transform3D = _moves.back()
	a = move * a
	b = move * b
	c = move * c
	normal = (move.basis.inverse().transposed() * normal).normalized()
	# Front faces are wound clockwise as seen from in front.
	if (b - a).cross(c - a).dot(normal) > 0.0:
		var swap := b
		b = c
		c = swap
	var into: Array = _faces[surface]
	for corner: Vector3 in [a, b, c]:
		into[0].append(corner)
		into[1].append(normal)
		into[2].append(color)


## A flat four-sided face. Its corners go round it in order.
func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, surface := "stone",
		normal := Vector3.ZERO) -> void:
	if normal == Vector3.ZERO:
		normal = (b - a).cross(d - a).normalized()
	tri(a, b, c, normal, color, surface)
	tri(a, c, d, normal, color, surface)


## A box by its middle and its size.
func box(middle: Vector3, size: Vector3, color: Color, surface := "stone") -> void:
	var h := size / 2.0
	for axis in 3:
		for side: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = side
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = h[(axis + 1) % 3]
			v[(axis + 2) % 3] = h[(axis + 2) % 3]
			var at := middle + normal * h[axis]
			quad(at - u - v, at + u - v, at + u + v, at - u + v, color, surface, normal)


## A box by its two opposite corners.
func block(low: Vector3, high: Vector3, color: Color, surface := "stone") -> void:
	box((low + high) / 2.0, (high - low).abs(), color, surface)


## An upright column with [param sides] sides: [param radius] wide at
## [param y0] and [param radius_top] at [param y1], closed at both ends.
func prism(at: Vector2, radius: float, y0: float, y1: float, color: Color, sides := 8,
		radius_top := -1.0, surface := "stone", turn := 0.0) -> void:
	if radius_top < 0.0:
		radius_top = radius
	var low: Array[Vector3] = []
	var high: Array[Vector3] = []
	for i in sides:
		var angle := turn + TAU * (i + 0.5) / sides
		var out := Vector2(cos(angle), sin(angle))
		low.append(Vector3(at.x + out.x * radius, y0, at.y + out.y * radius))
		high.append(Vector3(at.x + out.x * radius_top, y1, at.y + out.y * radius_top))
	var middle_low := Vector3(at.x, y0, at.y)
	var middle_high := Vector3(at.x, y1, at.y)
	for i in sides:
		var j := (i + 1) % sides
		var outward := (low[i] + low[j] + high[i] + high[j]) / 4.0 - (middle_low + middle_high) / 2.0
		var face := (low[j] - low[i]).cross(high[i] - low[i]).normalized()
		if face.dot(outward) < 0.0:
			face = -face
		quad(low[i], low[j], high[j], high[i], color, surface, face)
		tri(middle_low, low[i], low[j], Vector3.DOWN, color, surface)
		tri(middle_high, high[i], high[j], Vector3.UP, color, surface)


## A straight bar from [param a] to [param b]. Its section is
## [param section].x across and [param section].y the way [param facing]
## points, as near as a bar that runs that way can.
func bar(a: Vector3, b: Vector3, section: Vector2, color: Color, surface := "stone", facing := Vector3.BACK) -> void:
	var along := (b - a).normalized()
	var across := along.cross(facing)
	if across.length() < 0.001:
		across = along.cross(Vector3.RIGHT)
	across = across.normalized()
	push(Transform3D(Basis(across, along, across.cross(along)), (a + b) / 2.0))
	box(Vector3.ZERO, Vector3(section.x, a.distance_to(b), section.y), color, surface)
	pop()


## A cut stone, upright, with [param sides] sides. [param rings] is its
## outline from the lowest point up: each a radius and a height, and a
## radius of nothing is a point. Each facet is a little lighter or darker
## than the next, so that it reads as cut on a surface that takes no light.
func cut(at: Vector2, rings: Array[Vector2], color: Color, sides := 6, surface := "glow", turn := 0.0) -> void:
	for ring in rings.size() - 1:
		var low := rings[ring]
		var high := rings[ring + 1]
		for i in sides:
			var from := turn + TAU * i / sides
			var to := turn + TAU * (i + 1) / sides
			var out := Vector2.from_angle((from + to) / 2.0)
			var normal := Vector3(out.x * (high.y - low.y), low.x - high.x, out.y * (high.y - low.y)).normalized()
			var facet := color.darkened(0.14 * ((i + ring * 2) % 3))
			quad(Vector3(at.x + cos(from) * low.x, low.y, at.y + sin(from) * low.x),
					Vector3(at.x + cos(to) * low.x, low.y, at.y + sin(to) * low.x),
					Vector3(at.x + cos(to) * high.x, high.y, at.y + sin(to) * high.x),
					Vector3(at.x + cos(from) * high.x, high.y, at.y + sin(from) * high.x), facet, surface, normal)


## A flat outline in the XY plane, given thickness from [param z0] to
## [param z1]. The outline may be any simple polygon.
func slab_xy(outline: PackedVector2Array, z0: float, z1: float, color: Color, surface := "stone") -> void:
	var corners := Geometry2D.triangulate_polygon(outline)
	for i in range(0, corners.size(), 3):
		var a := outline[corners[i]]
		var b := outline[corners[i + 1]]
		var c := outline[corners[i + 2]]
		tri(Vector3(a.x, a.y, z1), Vector3(b.x, b.y, z1), Vector3(c.x, c.y, z1), Vector3.BACK, color, surface)
		tri(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(c.x, c.y, z0), Vector3.FORWARD, color, surface)
	var middle := Vector2.ZERO
	for point in outline:
		middle += point / outline.size()
	var clockwise := Geometry2D.is_polygon_clockwise(outline)
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		var along := b - a
		var out := Vector2(along.y, -along.x).normalized() * (-1.0 if clockwise else 1.0)
		quad(Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1),
				color, surface, Vector3(out.x, out.y, 0.0))


## A flat outline in the XZ plane, lying from [param y0] up to [param y1].
func slab_xz(outline: PackedVector2Array, y0: float, y1: float, color: Color, surface := "stone") -> void:
	push(Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))  # XY onto XZ: y becomes z, z becomes -y
	slab_xy(outline, -y1, -y0, color, surface)
	pop()


## The mesh of everything made so far.
func mesh() -> ArrayMesh:
	var made := ArrayMesh.new()
	for surface: String in SURFACES:
		var faces: Array = _faces[surface]
		if faces[0].is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = faces[0]
		arrays[Mesh.ARRAY_NORMAL] = faces[1]
		arrays[Mesh.ARRAY_COLOR] = faces[2]
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		made.surface_set_material(made.get_surface_count() - 1, material(surface))
	return made


## What a surface is made of. Each takes its colour from the solids on it.
static func material(surface: String) -> StandardMaterial3D:
	if _materials.has(surface):
		return _materials[surface]
	var made := StandardMaterial3D.new()
	made.vertex_color_use_as_albedo = true
	made.vertex_color_is_srgb = true  # the colours given are as they should look
	match surface:
		"stone":
			made.roughness = 0.95
		"metal":
			made.metallic = 0.85
			made.roughness = 0.35
		"glow":
			made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"shaft":
			made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			made.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			made.cull_mode = BaseMaterial3D.CULL_DISABLED
			made.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_materials[surface] = made
	return made
