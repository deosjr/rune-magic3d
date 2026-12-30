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

## What takes the light. The world is drawn as in a comic: a surface has
## the colour of the light it stands in or it has not. Light does not fade
## across it, it stops at an edge, and what the surface is in the shade is
## the colour of the air about it. Lines of ink are drawn round everything
## by the eye: see main.gd.
##
## A mesh's own colours are multiplied by [code]tint[/code], for a mesh that
## has none of its own, and [code]glow[/code] is light the surface gives off
## itself, for a thing that is pointed at.
##
## Every surface is clear: nothing is filled with a pattern. A shape can be
## drawn, though: see [method drawn]. Which shape a surface belongs to is
## handed on, as how rough it is, to the eye that draws the lines of ink,
## and that draws a line wherever one shape ends and another begins.
const INKED := """
shader_type spatial;
render_mode specular_disabled;

uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float enough = 0.15;  // the light it takes to be lit
uniform float gain = 0.74;    // how bright lit is

void vertex() {
	// The colours given are as they should look.
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92),
			lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	ALBEDO = COLOR.rgb * tint;
	ROUGHNESS = COLOR.a;  // which drawn shape it is part of, for the lines of ink: nothing here is rough or smooth
	SPECULAR = 0.0;
	EMISSION = glow;
}

void light() {
	vec3 given = LIGHT_COLOR / PI;
	float strength = max(given.r, max(given.g, given.b));
	float amount = ATTENUATION * strength * step(0.0001, dot(NORMAL, LIGHT));
	float lit = smoothstep(enough, enough * 1.05, amount);
	// A strong light gives its colour in full; a weak one gives only what it has.
	DIFFUSE_LIGHT += lit * gain * given / max(strength, 1.0);
}
"""

static var _materials := {}
static var _inked: Shader
static var _stones: Gradient

## Whether the colours of what is made are kept as they are given. The
## world's palette has no white and no grey in it: every grey becomes
## sandstone. A thing that is to be white all the same, and stand out from
## the world for it, sets this before it makes anything.
var as_given := false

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


## A colour for a shape that is drawn: a line of ink goes round it, wherever
## it borders what is not part of it. Shapes side by side that should each
## have their own line are given a different [param which], from 0 to 4.
## The shape goes by how solid the colour is, which nothing else looks at.
static func drawn(color: Color, which := 0) -> Color:
	return Color(color.r, color.g, color.b, 0.3 + 0.12 * clampi(which, 0, 4))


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
	if (surface == "stone" or surface == "metal") and not as_given:
		color = inked(color)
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


## A line drawn with a brush, in the XY plane: it follows [param path] and
## is as wide as [param widths] say, which are spread evenly along it, so
## that two of them make a line that tapers and three one that swells. It is
## given thickness from [param z0] to [param z1]. A leaf or a petal is a
## short line that swells from nothing and comes to a point again.
func stroke(path: PackedVector2Array, widths: Array, z0: float, z1: float, color: Color, surface := "stone") -> void:
	if path.size() < 2:
		return
	if widths.size() > 2:
		# A line with few points in it is cut finer, or it could not swell between them.
		var length := 0.0
		for i in range(1, path.size()):
			length += path[i].distance_to(path[i - 1])
		var finer := PackedVector2Array([path[0]])
		for i in range(1, path.size()):
			var pieces := maxi(1, ceili(path[i].distance_to(path[i - 1]) / (length / (6.0 * (widths.size() - 1)))))
			for piece in range(1, pieces + 1):
				finer.append(path[i - 1].lerp(path[i], float(piece) / pieces))
		path = finer
	var count := path.size()
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var run := PackedFloat32Array([0.0])  # how far along the line each point of it is
	for i in range(1, count):
		run.append(run[i - 1] + path[i].distance_to(path[i - 1]))
	for i in count:
		var along := (path[mini(i + 1, count - 1)] - path[maxi(i - 1, 0)]).normalized()
		var across := Vector2(-along.y, along.x)
		var place := run[i] / maxf(run[count - 1], 0.0001) * (widths.size() - 1)
		var before := mini(int(place), widths.size() - 1)
		var half: float = lerpf(widths[before], widths[mini(before + 1, widths.size() - 1)], place - before) / 2.0
		left.append(path[i] + across * half)
		right.append(path[i] - across * half)
	for i in count - 1:
		var a := Vector3(left[i].x, left[i].y, z1)
		var b := Vector3(left[i + 1].x, left[i + 1].y, z1)
		var c := Vector3(right[i + 1].x, right[i + 1].y, z1)
		var d := Vector3(right[i].x, right[i].y, z1)
		var deep := Vector3(0.0, 0.0, z0 - z1)
		if a.distance_to(d) > 0.0001:
			tri(a, b, d, Vector3.BACK, color, surface)
		if b.distance_to(c) > 0.0001:
			tri(b, c, d, Vector3.BACK, color, surface)
		var along := (path[i + 1] - path[i]).normalized()
		var out := Vector3(-along.y, along.x, 0.0)
		quad(a, b, b + deep, a + deep, color, surface, out)
		quad(d, c, c + deep, d + deep, color, surface, -out)
	for end: int in [0, count - 1]:  # its two ends, where it does not come to a point
		if left[end].distance_to(right[end]) < 0.0001:
			continue
		var along := (path[1] - path[0]).normalized() if end == 0 else (path[count - 1] - path[count - 2]).normalized()
		var out := Vector3(along.x, along.y, 0.0) * (-1.0 if end == 0 else 1.0)
		quad(Vector3(left[end].x, left[end].y, z0), Vector3(right[end].x, right[end].y, z0),
				Vector3(right[end].x, right[end].y, z1), Vector3(left[end].x, left[end].y, z1), color, surface, out)


## A line that bends as it goes, as a whip does: from [param from], setting
## out at the angle [param heading] and turning by [param curl] radians for
## every metre, through one bend after another. Each of [param bends] is how
## far the line runs and how fast it is turning by the end of that, the
## turning changing evenly on the way: more and more for a line that curls
## up, and through nothing for one that bends back the other way. Turning
## is to the left where it is more than nothing.
static func whip(from: Vector2, heading: float, bends: Array, curl := 0.0, step := 0.02) -> PackedVector2Array:
	var path := PackedVector2Array([from])
	var at := from
	for bend: Vector2 in bends:
		var count := maxi(1, ceili(bend.x / step))
		var each := bend.x / count
		for i in count:
			var turning := lerpf(curl, bend.y, (i + 0.5) / count)
			heading += turning * each / 2.0
			at += Vector2.from_angle(heading) * each
			heading += turning * each / 2.0
			path.append(at)
		curl = bend.y
	return path


## A line from [param from] to [param to] that leaves the one toward
## [param leaving] and comes to the other from [param coming], in
## [param count] straight pieces.
static func sweep(from: Vector2, leaving: Vector2, coming: Vector2, to: Vector2, count := 24) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in count + 1:
		path.append(from.bezier_interpolate(leaving, coming, to, float(i) / count))
	return path


## Part of a circle round [param middle], from one angle to another.
static func arc(middle: Vector2, radius: float, from: float, to: float, count := 24) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in count + 1:
		path.append(middle + Vector2.from_angle(lerpf(from, to, float(i) / count)) * radius)
	return path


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
static func material(surface: String) -> Material:
	if _materials.has(surface):
		return _materials[surface]
	if surface == "stone" or surface == "metal":
		var flat := ShaderMaterial.new()
		flat.shader = inked_shader()
		_materials[surface] = flat
		return flat
	var made := StandardMaterial3D.new()
	made.vertex_color_use_as_albedo = true
	made.vertex_color_is_srgb = true  # the colours given are as they should look
	made.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if surface == "shaft":
		made.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		made.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		made.cull_mode = BaseMaterial3D.CULL_DISABLED
		made.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_materials[surface] = made
	return made


## The shader of everything that takes the light, made once.
static func inked_shader() -> Shader:
	if _inked == null:
		_inked = Shader.new()
		_inked.code = INKED
	return _inked


## The colour a thing has in the world's palette, for the colour it was
## given. Stone of every grey is sandstone, from a dark sand to cream, and
## the differences between one block and the next are kept small. Iron,
## lead and any dark bluish grey are the blue-black of ink. Wood is
## vermilion. Any other colour is itself, and stronger.
static func inked(color: Color) -> Color:
	var most := maxf(color.r, maxf(color.g, color.b))
	var least := minf(color.r, minf(color.g, color.b))
	var strength := (most - least) / most if most > 0.001 else 0.0
	var made: Color
	if strength < 0.22:
		var light := color.get_luminance()
		if light < 0.3 and color.b > color.r + 0.012:
			made = Color(0.1, 0.1, 0.22).lerp(Color(0.24, 0.26, 0.48), clampf(light / 0.3, 0.0, 1.0))
		else:
			if _stones == null:
				_stones = Gradient.new()
				_stones.offsets = PackedFloat32Array([0.0, 0.1, 0.2, 0.29, 0.36, 0.43, 0.54, 1.0])
				_stones.colors = PackedColorArray([Color(0.3, 0.2, 0.22), Color(0.6, 0.44, 0.36), Color(0.72, 0.56, 0.44),
						Color(0.86, 0.73, 0.56), Color(0.9, 0.78, 0.6), Color(0.93, 0.82, 0.64), Color(0.98, 0.91, 0.76),
						Color(1.0, 0.98, 0.92)])
			made = _stones.sample(light)
	elif color.h > 0.02 and color.h < 0.12 and most < 0.5:
		made = Color.from_hsv(0.022, 0.74, clampf(0.22 + most * 1.5, 0.0, 0.9))
	else:
		made = Color.from_hsv(color.h, minf(1.0, color.s * 1.15), minf(1.0, color.v * 1.12 + 0.04))
	made.a = color.a
	return made
