extends "res://tower/panelled.gd"
## A room panelled as the nineteen-twenties would have it: straight lines,
## and everything stepped. Honey-coloured panels between black pilasters,
## each panel with a head that steps in as a tower does, lines of brass let
## into the wood, a zigzag along the frieze and a cornice that steps out to
## the ceiling. Its showpiece is a hearth with the sun rising over it.

const SKIRT := 0.32      ## How high the skirting is.
const RAIL := 3.5        ## Where the panels end and the frieze begins.
const FRIEZE := 4.0      ## Where the frieze ends and the cornice begins.
const PILASTER := 0.44   ## How wide a pilaster is.
const PORTAL := 0.36     ## How wide the doorway's surround is, on each side of it.
const BREAST := 1.6      ## How far the hearth's chimney breast reaches on each side of its middle.
const PROUD := 0.3       ## How far it stands out from the wall.
const FIRE := Color(1.0, 0.42, 0.1)
const FLAME := Color(1.0, 0.82, 0.3)
const SHADE := Color(1.0, 0.92, 0.72)  ## The glass of the lamp.


func _dress_wall(wall: Sculpt, side: String, length: float) -> void:
	var door := _backing(wall, side, length, HONEY)
	var bays := roundi(length / BAY)
	var middle := bays / 2

	for stretch: Vector2 in ([Vector2(0.0, length)] if door == Vector2.ZERO else [Vector2(0.0, door.x), Vector2(door.y, length)]):
		wall.block(Vector3(stretch.x, 0.0, 0.0), Vector3(stretch.y, SKIRT, 0.05), EBONY)
		wall.block(Vector3(stretch.x, SKIRT, 0.0), Vector3(stretch.y, SKIRT + 0.025, 0.055), BRASS)

	# The frieze, with its zigzag, and the cornice stepping out above it.
	wall.block(Vector3(0.0, RAIL, 0.0), Vector3(length, FRIEZE, 0.03), Sculpt.drawn(MAHOGANY, 1))
	var zigzag := PackedVector2Array()
	for i in roundi(length / 0.5) + 1:
		zigzag.append(Vector2(i * 0.5, RAIL + 0.11 if i % 2 == 0 else FRIEZE - 0.11))
	wall.stroke(zigzag, [0.06], 0.03, 0.04, Sculpt.drawn(IVORY, 2))
	wall.block(Vector3(0.0, FRIEZE, 0.0), Vector3(length, FRIEZE + 0.14, 0.08), EBONY)
	wall.block(Vector3(0.0, FRIEZE + 0.14, 0.0), Vector3(length, FRIEZE + 0.32, 0.17), IVORY)
	wall.block(Vector3(0.0, FRIEZE + 0.32, 0.0), Vector3(length, size.y, 0.28), IVORY)

	for i in bays + 1:
		if i == middle and (side == door_side or side == feature_side):
			continue  # the doorway is there, or the hearth
		_pilaster(wall, i * BAY, length)
	for i in bays:
		var from := i * BAY + PILASTER / 2.0
		var to := (i + 1) * BAY - PILASTER / 2.0
		if side == feature_side and (i == middle - 1 or i == middle):
			continue
		if side == door_side and i == middle - 1:
			to = door.x - PORTAL - 0.1
		if side == door_side and i == middle:
			from = door.y + PORTAL + 0.1
		_panel(wall, from, to, i)
	if side == door_side:
		_portal(wall, door)
	if side == feature_side:
		_hearth(wall, length / 2.0)


## A pilaster: black, from the floor to the cornice, with three lines of
## brass let into it that stop at different heights, the middle one highest.
func _pilaster(wall: Sculpt, x: float, length: float) -> void:
	var half := PILASTER / 2.0
	var from := maxf(0.0, x - half)
	var to := minf(length, x + half)
	wall.block(Vector3(from, 0.0, 0.0), Vector3(to, FRIEZE, 0.08), Sculpt.drawn(EBONY, 3))
	wall.block(Vector3(maxf(0.0, x - half - 0.04), 0.0, 0.0), Vector3(minf(length, x + half + 0.04), SKIRT + 0.12, 0.11),
			Sculpt.drawn(EBONY, 3))
	# Its head: two steps out, the upper one brass.
	wall.block(Vector3(maxf(0.0, x - half - 0.03), RAIL - 0.16, 0.0), Vector3(minf(length, x + half + 0.03), RAIL - 0.05, 0.105),
			Sculpt.drawn(EBONY, 3))
	wall.block(Vector3(maxf(0.0, x - half - 0.07), RAIL - 0.05, 0.0), Vector3(minf(length, x + half + 0.07), RAIL + 0.05, 0.13),
			Sculpt.drawn(BRASS, 4))
	for line in 3:
		var at := x + (line - 1) * 0.12
		if at < 0.03 or at > length - 0.03:
			continue
		wall.block(Vector3(at - 0.019, SKIRT + 0.3, 0.08), Vector3(at + 0.019, RAIL - (0.36 if line == 1 else 0.6), 0.088), BRASS)


## A panel, from [param from] to [param to] along the wall: a sheet of
## lighter wood whose head steps in three times, with a line of brass let in
## just inside its edge. High up in it is a fan of rays, or three chevrons,
## turn and turn about; the rest of it is clear.
func _panel(wall: Sculpt, from: float, to: float, which: int) -> void:
	var wide := to - from
	var low := SKIRT + 0.14
	var veneer := Sculpt.drawn(HONEY.lightened(0.14), 0)
	if wide < 1.0:  # too narrow for a head that steps, or for anything in it
		wall.block(Vector3(from + 0.08, low, 0.0), Vector3(to - 0.08, RAIL - 0.2, 0.012), veneer)
		_inlay(wall, PackedVector2Array([Vector2(from + 0.17, low + 0.09), Vector2(from + 0.17, RAIL - 0.29),
				Vector2(to - 0.17, RAIL - 0.29), Vector2(to - 0.17, low + 0.09)]), 0.012)
		return
	var middle := (from + to) / 2.0
	var shoulder := RAIL - 0.72
	for layer in 2:  # the sheet, and the line of brass inside its edge
		var inset := 0.08 + 0.09 * layer
		var step := Vector2((wide - 0.16) * 0.13, 0.17)
		var outline := PackedVector2Array([Vector2(from + inset, low + inset - 0.08), Vector2(from + inset, shoulder - (inset - 0.08))])
		for i in 3:
			outline.append(Vector2(from + inset + (i + 1) * step.x, outline[outline.size() - 1].y))
			outline.append(Vector2(from + inset + (i + 1) * step.x, outline[outline.size() - 1].y + step.y))
		for i in range(outline.size() - 1, -1, -1):
			outline.append(Vector2(2.0 * middle - outline[i].x, outline[i].y))
		if layer == 0:
			wall.slab_xy(outline, 0.0, 0.012, veneer)
		else:
			_inlay(wall, outline, 0.012)

	var root := Vector2(middle, shoulder - 0.62)
	if which % 2 == 0:
		# A fan: five rays from a black half disc, brass and ivory by turns.
		var disc := Sculpt.arc(root, 0.1, 0.0, PI, 10)
		wall.slab_xy(disc, 0.012, 0.024, Sculpt.drawn(EBONY, 3))
		var reach: Array[float] = [0.66, 0.84, 1.0, 0.84, 0.66]
		for i in 5:
			var out := Vector2.from_angle(deg_to_rad(90.0 + (i - 2) * 26.0))
			wall.stroke(PackedVector2Array([root + out * 0.15, root + out * reach[i]]), [0.014, 0.075], 0.012, 0.02,
					Sculpt.drawn(BRASS if i % 2 == 0 else IVORY, 4 if i % 2 == 0 else 2))
	else:
		# Three chevrons, one over the other, the lowest widest.
		for i in 3:
			var reach := 0.36 - i * 0.09
			var at := root + Vector2(0.0, 0.1 + i * 0.27)
			wall.stroke(PackedVector2Array([at + Vector2(-reach, 0.0), at + Vector2(0.0, reach * 0.9), at + Vector2(reach, 0.0)]),
					[0.06], 0.012, 0.02, Sculpt.drawn(BRASS if i % 2 == 0 else IVORY, 4 if i % 2 == 0 else 2))


## A thin line of brass along a closed outline whose every side is upright
## or level.
func _inlay(wall: Sculpt, outline: PackedVector2Array, z: float, color := BRASS) -> void:
	for i in outline.size():
		var a := outline[i]
		var b := outline[(i + 1) % outline.size()]
		wall.block(Vector3(minf(a.x, b.x) - 0.016, minf(a.y, b.y) - 0.016, z), Vector3(maxf(a.x, b.x) + 0.016, maxf(a.y, b.y) + 0.016, z + 0.005),
				color)


## The doorway's surround: black, then red wood a step back, a crown of
## three tiers over it, and the upper corners of the opening itself filled
## with steps.
func _portal(wall: Sculpt, door: Vector2) -> void:
	var middle := (door.x + door.y) / 2.0
	var top := DOOR.y
	for side: float in [-1.0, 1.0]:
		var jamb := door.x if side < 0.0 else door.y
		wall.block(Vector3(jamb, 0.0, 0.0), Vector3(jamb + side * 0.2, top + 0.2, 0.12), Sculpt.drawn(EBONY, 3))
		wall.block(Vector3(jamb + side * 0.2, 0.0, 0.0), Vector3(jamb + side * PORTAL, top + 0.36, 0.07), Sculpt.drawn(MAHOGANY, 1))
		wall.block(Vector3(jamb + side * 0.2, 0.0, 0.07), Vector3(jamb + side * 0.225, top + 0.225, 0.076), BRASS)
		# The opening is lined in black, and its corners are stepped.
		wall.block(Vector3(jamb, 0.0, -REVEAL), Vector3(jamb - side * 0.02, top, 0.12), EBONY)
		wall.block(Vector3(jamb, top - 0.2, -REVEAL), Vector3(jamb - side * 0.2, top, 0.12), EBONY)
		wall.block(Vector3(jamb, top - 0.4, -REVEAL), Vector3(jamb - side * 0.1, top - 0.2, 0.12), EBONY)
	wall.block(Vector3(door.x - 0.2, top, 0.0), Vector3(door.y + 0.2, top + 0.2, 0.12), Sculpt.drawn(EBONY, 3))
	wall.block(Vector3(door.x, top - 0.02, -REVEAL), Vector3(door.y, top, 0.12), EBONY)
	wall.block(Vector3(door.x - PORTAL, top + 0.2, 0.0), Vector3(door.y + PORTAL, top + 0.36, 0.07), Sculpt.drawn(MAHOGANY, 1))
	wall.block(Vector3(door.x - 0.225, top + 0.2, 0.07), Vector3(door.y + 0.225, top + 0.225, 0.076), BRASS)
	var tiers: Array[Color] = [Sculpt.drawn(EBONY, 3), Sculpt.drawn(IVORY, 2), Sculpt.drawn(BRASS, 4)]
	for i in 3:
		var reach := 0.8 - i * 0.28
		wall.block(Vector3(middle - reach, top + 0.36 + i * 0.16, 0.0), Vector3(middle + reach, top + 0.52 + i * 0.16, 0.1 - i * 0.015),
				tiers[i])


## The hearth: a chimney breast that steps in as it rises, a fire in a
## black opening with stepped corners, a shelf over it, and over the shelf
## the sun coming up, its rays brass and ivory by turns.
func _hearth(wall: Sculpt, middle: float) -> void:
	var stone := Sculpt.drawn(HONEY.lightened(0.14), 0)
	var mouth := Vector2(0.6, 1.0)  # half as wide as the fire's opening is, and how high
	for side: float in [-1.0, 1.0]:
		wall.block(Vector3(middle + side * mouth.x, 0.0, 0.0), Vector3(middle + side * BREAST, mouth.y, PROUD), stone)
		wall.block(Vector3(middle + side * mouth.x, 0.0, PROUD), Vector3(middle + side * (mouth.x + 0.18), mouth.y + 0.18, PROUD + 0.03),
				Sculpt.drawn(EBONY, 3))
		wall.block(Vector3(middle + side * mouth.x, 0.0, 0.0), Vector3(middle + side * (mouth.x - 0.02), mouth.y, PROUD), EBONY)
		wall.block(Vector3(middle + side * mouth.x, mouth.y - 0.3, 0.0), Vector3(middle + side * (mouth.x - 0.15), mouth.y, PROUD + 0.03), EBONY)
		wall.block(Vector3(middle + side * (mouth.x - 0.15), mouth.y - 0.15, 0.0), Vector3(middle + side * (mouth.x - 0.3), mouth.y, PROUD + 0.03),
				EBONY)
	wall.block(Vector3(middle - BREAST, mouth.y, 0.0), Vector3(middle + BREAST, 3.1, PROUD), stone)
	wall.block(Vector3(middle - mouth.x - 0.18, mouth.y, PROUD), Vector3(middle + mouth.x + 0.18, mouth.y + 0.18, PROUD + 0.03),
			Sculpt.drawn(EBONY, 3))
	wall.block(Vector3(middle - mouth.x, 0.0, 0.0), Vector3(middle + mouth.x, mouth.y, 0.02), EBONY)
	wall.block(Vector3(middle - 1.0, mouth.y + 0.18, 0.0), Vector3(middle + 1.0, mouth.y + 0.26, PROUD + 0.12), Sculpt.drawn(EBONY, 3))
	wall.block(Vector3(middle - 0.92, mouth.y + 0.15, PROUD + 0.03), Vector3(middle + 0.92, mouth.y + 0.18, PROUD + 0.08), BRASS)
	# The breast steps in three times above, each step with a line of brass along its top.
	var tiers: Array[Vector3] = [Vector3(1.2, 3.5, 0.26), Vector3(0.8, 3.85, 0.22), Vector3(0.4, 4.15, 0.18)]
	var foot := 3.1
	wall.block(Vector3(middle - BREAST, foot - 0.03, PROUD), Vector3(middle + BREAST, foot, PROUD + 0.006), BRASS)
	for tier in tiers:
		wall.block(Vector3(middle - tier.x, foot, 0.0), Vector3(middle + tier.x, tier.y, tier.z), stone)
		wall.block(Vector3(middle - tier.x, tier.y - 0.03, tier.z), Vector3(middle + tier.x, tier.y, tier.z + 0.006), BRASS)
		foot = tier.y

	# The fire: three flames, each a kite with a brighter one inside it.
	for flame: Vector3 in [Vector3(-0.26, 0.46, 0.13), Vector3(0.0, 0.72, 0.16), Vector3(0.25, 0.54, 0.12)]:
		var at := middle + flame.x
		for inner: float in [1.0, 0.55]:
			wall.slab_xy(PackedVector2Array([Vector2(at - flame.z * inner, 0.06 + flame.y * 0.3 * inner), Vector2(at, 0.06 + flame.y * inner),
					Vector2(at + flame.z * inner, 0.06 + flame.y * 0.3 * inner), Vector2(at, 0.06)]), 0.1, 0.11 + 0.01 * (1.0 - inner),
					FIRE if inner == 1.0 else FLAME, "glow")

	# The sun over the shelf.
	var sun := Vector2(middle, mouth.y + 0.26)
	wall.slab_xy(Sculpt.arc(sun, 0.3, 0.0, PI, 16), PROUD, PROUD + 0.02, Sculpt.drawn(BRASS, 4))
	for i in 9:
		var out := Vector2.from_angle(deg_to_rad(lerpf(12.0, 168.0, i / 8.0)))
		wall.stroke(PackedVector2Array([sun + out * 0.38, sun + out * (1.5 if i % 2 == 0 else 1.05)]), [0.02, 0.11], PROUD, PROUD + 0.012,
				Sculpt.drawn(BRASS if i % 2 == 0 else IVORY, 4 if i % 2 == 0 else 2))


## A dark floor with a black band round it, edged in brass, and a star of
## eight points let into its middle, under the lamp.
func _dress_floor(ground: Sculpt) -> void:
	var half := Vector2(size.x, size.z) / 2.0
	ground.block(Vector3(-half.x, -half.y, -0.1), Vector3(half.x, half.y, 0.0), MAHOGANY)
	var inset := 0.5
	var band := 0.2
	for layer in 2:
		var reach := half - Vector2(inset, inset) - Vector2(0.03, 0.03) * layer
		var width := band - 0.06 * layer
		var color := BRASS if layer == 0 else Sculpt.drawn(EBONY, 3)
		var top := 0.003 + 0.003 * layer
		for side: float in [-1.0, 1.0]:
			ground.block(Vector3(-reach.x, side * reach.y, 0.0), Vector3(reach.x, side * (reach.y - width), top), color)
			ground.block(Vector3(side * reach.x, -reach.y, 0.0), Vector3(side * (reach.x - width), reach.y, top), color)
	_star(ground, 0.95, 0.0, 0.004, Sculpt.drawn(HONEY, 0), 0.0)
	_star(ground, 0.95, 0.004, 0.008, Sculpt.drawn(EBONY, 3), PI / 4.0)
	_star(ground, 0.36, 0.008, 0.012, Sculpt.drawn(BRASS, 4), 0.0)


## A square about the middle, [param reach] from there to each corner.
func _star(sculpt: Sculpt, reach: float, z0: float, z1: float, color: Color, turn: float) -> void:
	var outline := PackedVector2Array()
	for i in 4:
		outline.append(Vector2.from_angle(turn + i * PI / 2.0) * reach)
	sculpt.slab_xy(outline, z0, z1, color)


## A pale ceiling with squares stepping down from it round the lamp, each
## turned an eighth against the one before.
func _dress_ceiling(above: Sculpt) -> void:
	var half := Vector2(size.x, size.z) / 2.0
	above.block(Vector3(-half.x, -half.y, -0.1), Vector3(half.x, half.y, 0.0), IVORY)
	_star(above, 1.7, 0.0, 0.05, Sculpt.drawn(IVORY, 2), PI / 4.0)
	_star(above, 1.35, 0.05, 0.1, Sculpt.drawn(HONEY, 0), 0.0)
	_star(above, 0.8, 0.1, 0.15, Sculpt.drawn(EBONY, 3), PI / 4.0)
	_star(above, 0.42, 0.15, 0.17, Sculpt.drawn(BRASS, 4), 0.0)


## The lamp: three tiers of glass, each smaller than the one above it, with
## a plate of brass between them.
func _dress_lamp(fitting: Sculpt) -> float:
	var top := size.y - 0.17
	fitting.prism(Vector2.ZERO, 0.03, top - 0.3, top, EBONY, 8)
	var at := top - 0.3
	for wide: float in [0.9, 0.64, 0.4]:
		fitting.box(Vector3(0.0, at - 0.015, 0.0), Vector3(wide + 0.06, 0.03, wide + 0.06), BRASS)
		fitting.box(Vector3(0.0, at - 0.1, 0.0), Vector3(wide, 0.14, wide), SHADE, "glow")
		at -= 0.17
	fitting.box(Vector3(0.0, at - 0.015, 0.0), Vector3(0.2, 0.03, 0.2), BRASS)
	return at - 0.35
