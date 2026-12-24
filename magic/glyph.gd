extends RefCounted
## Draws rune glyphs, on a 2D canvas and as flat 3D meshes.


## Draws strokes (unit square, y down) into [param rect] on a CanvasItem.
static func draw(item: CanvasItem, strokes: Array, rect: Rect2, color: Color, width: float) -> void:
	for stroke in strokes:
		var points := PackedVector2Array()
		for p: Vector2 in stroke:
			points.append(rect.position + p * rect.size)
		item.draw_polyline(points, color, width, true)


## Builds a flat mesh of the strokes in the local XY plane, centred on the
## origin, [param size] across, facing +Z.
static func mesh(strokes: Array, size: float, width: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	for stroke in strokes:
		for i in stroke.size() - 1:
			var a := _to_local(stroke[i], size)
			var b := _to_local(stroke[i + 1], size)
			var along := (b - a).normalized() * width / 2.0
			var side := Vector3(-along.y, along.x, 0.0)
			# Extend each segment by half a width so corners meet.
			a -= along
			b += along
			vertices.append_array(PackedVector3Array(
					[a - side, b - side, b + side, a - side, b + side, a + side]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result


static func _to_local(p: Vector2, size: float) -> Vector3:
	return Vector3((p.x - 0.5) * size, (0.5 - p.y) * size, 0.0)
