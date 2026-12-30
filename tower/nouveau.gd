extends "res://tower/panelled.gd"
## A room panelled as the years round nineteen hundred would have it: no
## straight line where a curved one will do. Its curves are in its big
## shapes and not in lines drawn on the wall. Each wall has one opening with
## a heavy frame of oak that swells at the shoulders and goes over in a
## round head: the doorway, a pair of doors that stay shut, a window of
## coloured glass with three irises in it, and a looking glass. Between
## them the walls are plain and pale over a wainscot of oak, with a green
## band under the ceiling that a pale line wanders along.

const SKIRT := 0.2     ## How high the skirting is.
const DADO := 1.15     ## How high the wainscot is.
const FRIEZE := 3.75   ## Where the green band under the ceiling begins.
const COVE := 4.2      ## And where it ends.
const BAND := 0.3      ## How wide the frame round an opening is.
const PROUD := 0.14    ## How far it stands out from the wall.
const OAK := Color(0.56, 0.36, 0.18)
const SHADE := Color(1.0, 0.86, 0.56)   ## The glass of the lamps.
const SKY := Color(0.98, 0.94, 0.74)    ## The window's glass: above,
const WATER := Color(0.66, 0.88, 0.8)   ## below,
const PETAL := Color(0.62, 0.46, 0.92)  ## in its flowers
const BLADE := Color(0.34, 0.68, 0.4)   ## and in their leaves.
const MIRROR := Color(0.66, 0.82, 0.9)
const PAVING := Color(0.4, 0.4, 0.4)
const OVAL := Vector2(1.9, 1.3)  ## Half as long and half as wide as the oval in the ceiling is, and the one in the floor under it.


func _dress_wall(wall: Sculpt, side: String, length: float) -> void:
	var door := _backing(wall, side, length, PEAR)
	var middle := length / 2.0
	var wood := Sculpt.drawn(OAK, 1)

	# The green band, the rail under it, the line that wanders along it, and the cove above.
	wall.block(Vector3(0.0, FRIEZE, 0.0), Vector3(length, COVE, 0.02), Sculpt.drawn(SAGE, 2))
	wall.block(Vector3(0.0, FRIEZE - 0.06, 0.0), Vector3(length, FRIEZE, 0.05), wood)
	var level := (FRIEZE + COVE) / 2.0
	var wave := PackedVector2Array()
	for i in roundi(length / 0.05) + 1:
		wave.append(Vector2(i * 0.05, level + 0.09 * sin(i * 0.05 * PI)))
	wall.stroke(wave, [0.05], 0.02, 0.03, Sculpt.drawn(IVORY, 3))
	for i in roundi(length):  # a leaf where it turns, up and down by turns
		var up := 1.0 if i % 2 == 0 else -1.0
		wall.stroke(Sculpt.whip(Vector2(i + 0.5, level + up * 0.09), up * 1.0, [Vector2(0.24, -up * 4.0)]), [0.03, 0.1, 0.0], 0.02, 0.03,
				Sculpt.drawn(IVORY, 3))
	wall.block(Vector3(0.0, COVE, 0.0), Vector3(length, size.y, 0.1), IVORY)
	wall.block(Vector3(0.0, size.y - 0.12, 0.0), Vector3(length, size.y, 0.2), IVORY)

	var gap := Vector2.ZERO  # where the wainscot leaves off and takes up again
	var half := DOOR.x / 2.0
	if side == door_side:
		var opening := _casing(wall, middle, half, 0.0, DOOR.y - 0.5, 0.5, BAND)
		# The opening is square behind: its corners are filled in, and its sides lined.
		var corners := opening.slice(1, opening.size() - 1)
		corners.append_array([Vector2(door.y, DOOR.y), Vector2(door.x, DOOR.y)])
		wall.slab_xy(corners, -REVEAL, 0.0, OAK)
		for jamb: float in [door.x, door.y]:
			wall.block(Vector3(jamb, 0.0, -REVEAL), Vector3(jamb + signf(middle - jamb) * 0.015, DOOR.y - 0.5, 0.0), OAK)
		gap = Vector2(middle - half - BAND - 0.05, middle + half + BAND + 0.05)
	elif side == feature_side:
		_window(wall, middle)
	elif side == "north":
		_doors(wall, _casing(wall, middle, half, 0.0, DOOR.y - 0.5, 0.5, BAND), middle)
		gap = Vector2(middle - half - BAND - 0.05, middle + half + BAND + 0.05)
	else:
		# A looking glass, with a streak of light across it.
		var glass := _casing(wall, middle, 0.7, DADO + 0.07, 2.3, 0.75, 0.17)
		wall.slab_xy(glass, 0.0, 0.02, MIRROR)
		wall.stroke(PackedVector2Array([Vector2(middle - 0.45, 1.75), Vector2(middle + 0.2, 2.85)]), [0.0, 0.16, 0.0], 0.02, 0.024,
				IVORY)
		wall.stroke(PackedVector2Array([Vector2(middle - 0.1, 1.6), Vector2(middle + 0.4, 2.45)]), [0.0, 0.07, 0.0], 0.02, 0.024,
				IVORY)

	if gap == Vector2.ZERO:
		_wainscot(wall, 0.0, length)
	else:
		_wainscot(wall, 0.0, gap.x)
		_wainscot(wall, gap.y, length)
	for at: float in [middle - 2.55, middle + 2.55]:
		_sconce(wall, at, 2.4)


## A stretch of wainscot: oak, with a skirting, a rail along its top and a
## row of panels, each with a head that rises a little in the middle.
func _wainscot(wall: Sculpt, from: float, to: float) -> void:
	var wood := Sculpt.drawn(OAK, 1)
	wall.block(Vector3(from, 0.0, 0.0), Vector3(to, DADO, 0.04), wood)
	wall.block(Vector3(from, 0.0, 0.0), Vector3(to, SKIRT, 0.07), wood)
	wall.block(Vector3(from, DADO, 0.0), Vector3(to, DADO + 0.07, 0.08), wood)
	var count := maxi(1, roundi(to - from))
	var pitch := (to - from) / count
	var top := DADO - 0.22
	for i in count:
		var left := from + i * pitch + 0.12
		var right := from + (i + 1) * pitch - 0.12
		var third := (right - left) / 3.0
		var panel := PackedVector2Array([Vector2(left, SKIRT + 0.12)])
		panel.append_array(Sculpt.sweep(Vector2(left, top), Vector2(left + third, top + 0.14), Vector2(right - third, top + 0.14),
				Vector2(right, top), 10))
		panel.append(Vector2(right, SKIRT + 0.12))
		wall.slab_xy(panel, 0.04, 0.055, Sculpt.drawn(HONEY, 0))


## The frame round an opening: a band of oak that goes up both sides and
## over in a round head, swelling outward at the shoulders, with a bead of
## paler wood along its inner edge and a bud carved at its top. The opening
## is [param half] wide on each side of [param middle]; its sides stand
## from [param foot] to [param shoulder] and its head rises [param rise]
## above that. Returns the outline of the opening, from its left foot over
## to its right.
func _casing(wall: Sculpt, middle: float, half: float, foot: float, shoulder: float, rise: float, band: float) -> PackedVector2Array:
	var wood := Sculpt.drawn(OAK, 1)
	var opening := PackedVector2Array([Vector2(middle - half, foot)])
	opening.append_array(Sculpt.sweep(Vector2(middle - half, shoulder), Vector2(middle - half, shoulder + rise / 0.75),
			Vector2(middle + half, shoulder + rise / 0.75), Vector2(middle + half, shoulder), 28))
	opening.append(Vector2(middle + half, foot))

	var out := half + band
	var swell := band * 0.75
	var top := shoulder + rise + band + 0.08
	var ear := Vector2(middle - out - swell, shoulder + rise * 0.55)  # where it is widest
	var outline := PackedVector2Array([Vector2(middle - out, foot)])
	outline.append_array(Sculpt.sweep(Vector2(middle - out, shoulder - 0.4), Vector2(middle - out, shoulder - 0.05),
			Vector2(ear.x, shoulder + rise * 0.2), ear, 12))
	outline.append_array(Sculpt.sweep(ear, Vector2(ear.x, lerpf(ear.y, top, 0.75)), Vector2(middle - half * 0.8, top), Vector2(middle, top), 20).slice(1))
	for i in range(outline.size() - 2, -1, -1):
		outline.append(Vector2(2.0 * middle - outline[i].x, outline[i].y))
	for i in range(opening.size() - 1, -1, -1):
		outline.append(opening[i])
	wall.slab_xy(outline, 0.0, PROUD, wood)

	var bead := PackedVector2Array([Vector2(middle - half - 0.1, foot)])
	bead.append_array(Sculpt.sweep(Vector2(middle - half - 0.1, shoulder), Vector2(middle - half - 0.1, shoulder + (rise + 0.08) / 0.75),
			Vector2(middle + half + 0.1, shoulder + (rise + 0.08) / 0.75), Vector2(middle + half + 0.1, shoulder), 28))
	bead.append(Vector2(middle + half + 0.1, foot))
	wall.stroke(bead, [0.05], PROUD, PROUD + 0.02, Sculpt.drawn(HONEY, 3))
	if foot == 0.0:
		for side: float in [-1.0, 1.0]:  # it stands on two blocks
			wall.block(Vector3(middle + side * half, 0.0, 0.0), Vector3(middle + side * (out + 0.04), 0.3, PROUD + 0.03), wood)
	else:
		wall.block(Vector3(middle - out - 0.08, foot - 0.07, 0.0), Vector3(middle + out + 0.08, foot, PROUD + 0.06), wood)  # or on a sill
	if band > 0.25:
		var bud := Vector2(middle, shoulder + rise + 0.13)
		for side: float in [-1.0, 1.0]:
			wall.stroke(Sculpt.whip(bud, PI / 2.0 + side * 0.6, [Vector2(0.16, side * 6.0), Vector2(0.12, side * 22.0)]), [0.04, 0.06, 0.045, 0.0],
					PROUD, PROUD + 0.02, Sculpt.drawn(HONEY, 3))
		wall.stroke(PackedVector2Array([bud, bud + Vector2(0.0, 0.2)]), [0.03, 0.1, 0.0], PROUD, PROUD + 0.025, Sculpt.drawn(HONEY, 3))
	return opening


## A pair of doors, shut, in the opening whose outline is given. Each has a
## low panel and a tall one, and the tall ones lean away from each other as
## they rise, so that what is left between them has the shape of a tulip.
func _doors(wall: Sculpt, opening: PackedVector2Array, middle: float) -> void:
	var wood := Sculpt.drawn(OAK, 1)
	wall.slab_xy(opening, 0.0, 0.05, Sculpt.drawn(HONEY, 0))
	wall.block(Vector3(middle - 0.02, 0.0, 0.05), Vector3(middle + 0.02, DOOR.y - 0.02, 0.058), wood)
	for side: float in [-1.0, 1.0]:
		wall.push(Transform3D(Basis.from_scale(Vector3(side, 1.0, 1.0)), Vector3(middle, 0.0, 0.0)))
		var low := PackedVector2Array([Vector2(0.12, 0.32)])
		low.append_array(Sculpt.sweep(Vector2(0.12, 0.95), Vector2(0.3, 1.08), Vector2(0.5, 1.08), Vector2(0.68, 0.95), 10))
		low.append(Vector2(0.68, 0.32))
		wall.slab_xy(low, 0.05, 0.065, wood)
		var tall := PackedVector2Array([Vector2(0.68, 1.28)])
		tall.append_array(Sculpt.sweep(Vector2(0.1, 1.28), Vector2(0.1, 1.78), Vector2(0.54, 1.8), Vector2(0.38, 2.2), 16))
		tall.append_array(Sculpt.sweep(Vector2(0.38, 2.2), Vector2(0.5, 2.24), Vector2(0.68, 2.12), Vector2(0.68, 1.95), 10).slice(1))
		wall.slab_xy(tall, 0.05, 0.065, wood)
		wall.stroke(PackedVector2Array([Vector2(0.065, 1.0), Vector2(0.065, 1.24)]), [0.0, 0.05, 0.035, 0.0], 0.05, 0.08, Sculpt.drawn(BRASS, 4))
		wall.pop()


## The window: glass lit from behind, pale above and green below, with
## three irises in it, one still a bud. Every piece of the picture has
## lead round it, and bars of lead cross the whole.
func _window(wall: Sculpt, middle: float) -> void:
	var half := 1.2
	var foot := DADO + 0.07
	var shoulder := 2.15
	var opening := _casing(wall, middle, half, foot, shoulder, 1.2, BAND - 0.04)
	wall.slab_xy(opening, 0.0, 0.02, SKY, "glow")
	var shore := Sculpt.sweep(Vector2(middle - half, 2.0), Vector2(middle - 0.45, 2.5), Vector2(middle + 0.25, 1.4), Vector2(middle + half, 1.85), 24)
	var water := PackedVector2Array([Vector2(middle - half, foot)])
	water.append_array(shore)
	water.append(Vector2(middle + half, foot))
	wall.slab_xy(water, 0.02, 0.024, WATER, "glow")
	wall.stroke(shore, [0.045], 0.024, 0.028, EBONY)

	var z := 0.03
	for blade: Vector3 in [Vector3(-0.22, 112.0, 1.25), Vector3(0.3, 70.0, 1.0), Vector3(-0.38, 124.0, 0.8), Vector3(0.12, 80.0, 1.35)]:
		var bend := 0.6 if blade.y > 90.0 else -0.7
		_leaded(wall, Sculpt.whip(Vector2(middle + blade.x, foot), deg_to_rad(blade.y), [Vector2(blade.z * 0.6, bend * 0.6), Vector2(blade.z * 0.4, bend * 4.0)]),
				[0.06, 0.15, 0.12, 0.0], z, BLADE)
		z += 0.004
	_iris(wall, Vector2(middle - 0.12, foot), deg_to_rad(96.0), [Vector2(0.7, -0.3), Vector2(0.65, 0.42)], z)
	_iris(wall, Vector2(middle + 0.2, foot), deg_to_rad(82.0), [Vector2(0.55, -0.5), Vector2(0.45, 0.9)], z + 0.012)
	_iris(wall, Vector2(middle - 0.3, foot), deg_to_rad(104.0), [Vector2(0.5, 0.5), Vector2(0.35, -0.9)], z + 0.024, true)

	for at: float in [middle - 0.4, middle + 0.4]:
		wall.block(Vector3(at - 0.025, foot, 0.0), Vector3(at + 0.025, _height(opening, at), 0.12), EBONY)
	wall.block(Vector3(middle - half, shoulder - 0.025, 0.0), Vector3(middle + half, shoulder + 0.025, 0.12), EBONY)


## How high an outline that goes from left to right is at [param x].
func _height(outline: PackedVector2Array, x: float) -> float:
	for i in range(1, outline.size()):
		if outline[i].x >= x and outline[i].x > outline[i - 1].x:
			return lerpf(outline[i - 1].y, outline[i].y, (x - outline[i - 1].x) / (outline[i].x - outline[i - 1].x))
	return outline[outline.size() - 1].y


## A piece of coloured glass with lead round it: a line drawn with a brush,
## as Sculpt.stroke makes one, lit from behind.
func _leaded(wall: Sculpt, path: PackedVector2Array, widths: Array, z: float, color: Color) -> void:
	var lead := []
	for width: float in widths:
		lead.append(width + 0.05)
	wall.stroke(path, lead, z, z + 0.002, EBONY)
	wall.stroke(path, widths, z, z + 0.004, color, "glow")


## An iris in glass: a stem that bends as it rises, and at its head a petal
## that stands and two that fall to either side. A bud has one petal, closed.
func _iris(wall: Sculpt, foot: Vector2, heading: float, bends: Array, z: float, bud := false) -> void:
	var stem := Sculpt.whip(foot, heading, bends)
	_leaded(wall, stem, [0.05, 0.04], z, BLADE.darkened(0.25))
	var head := stem[stem.size() - 1]
	var up := (head - stem[stem.size() - 4]).angle()
	if bud:
		_leaded(wall, Sculpt.whip(head, up, [Vector2(0.44, 0.6)]), [0.06, 0.18, 0.13, 0.0], z + 0.004, PETAL)
		return
	for side: float in [-1.0, 1.0]:
		_leaded(wall, Sculpt.whip(head, up + side * 0.95, [Vector2(0.27, side * 3.2), Vector2(0.27, side * 9.5)]), [0.07, 0.24, 0.16, 0.0],
				z + 0.004, PETAL)
	_leaded(wall, Sculpt.whip(head, up, [Vector2(0.5, 0.0)]), [0.08, 0.26, 0.18, 0.0], z + 0.008, PETAL.lightened(0.35))


## A lamp on the wall: a plate of brass, an arm that comes out, turns up and
## hooks over, and a bell of glass hanging from the hook.
func _sconce(wall: Sculpt, x: float, y: float) -> void:
	wall.stroke(PackedVector2Array([Vector2(x, y - 0.36), Vector2(x, y + 0.28)]), [0.0, 0.15, 0.11, 0.0], 0.0, 0.02, Sculpt.drawn(BRASS, 4))
	var arm := Sculpt.sweep(Vector2(0.0, y - 0.07), Vector2(0.3, y - 0.33), Vector2(0.46, y - 0.14), Vector2(0.46, y + 0.08), 14)
	arm.append_array(Sculpt.whip(arm[arm.size() - 1], PI / 2.0, [Vector2(0.22, -14.0)], -14.0).slice(1))
	wall.push(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x, 0.0, 0.0)))  # it lies in the plane that comes straight out of the wall
	wall.stroke(arm, [0.06, 0.05, 0.045], -0.025, 0.025, BRASS)
	wall.pop()
	var hook := arm[arm.size() - 1]
	var rings: Array[Vector2] = [Vector2(0.2, hook.y - 0.34), Vector2(0.16, hook.y - 0.25), Vector2(0.09, hook.y - 0.09), Vector2(0.03, hook.y)]
	wall.cut(Vector2(x, hook.x), rings, SHADE, 8)


## An oval about the middle, as a line that closes on itself.
func _oval(reach: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i in 50:
		path.append(Vector2(cos(i * TAU / 48.0), sin(i * TAU / 48.0)) * reach)
	return path


## A pale floor of stone, with a green band round it that turns the
## corners in a curve, and an oval under the lamp.
func _dress_floor(ground: Sculpt) -> void:
	var half := Vector2(size.x, size.z) / 2.0
	ground.block(Vector3(-half.x, -half.y, -0.1), Vector3(half.x, half.y, 0.0), PAVING)
	var reach := half - Vector2(0.75, 0.75)
	var round_off := 1.1
	var band := PackedVector2Array()
	for corner in 4:
		var turn := corner * PI / 2.0
		var at := Vector2(reach.x - round_off, reach.y - round_off) * Vector2(1.0 if corner in [0, 3] else -1.0, 1.0 if corner < 2 else -1.0)
		band.append_array(Sculpt.arc(at, round_off, turn, turn + PI / 2.0, 12))
	band.append_array(PackedVector2Array([band[0], band[1]]))
	ground.stroke(band, [0.3], 0.0, 0.004, Sculpt.drawn(SAGE, 2))
	ground.stroke(band, [0.06], 0.004, 0.007, Sculpt.drawn(IVORY, 3))
	ground.stroke(_oval(OVAL), [0.12], 0.0, 0.004, Sculpt.drawn(SAGE, 2))


## A pale ceiling with an oval of green in its middle, a moulding round the
## oval, and four lines of plaster that leave the moulding for the corners
## and curl up there.
func _dress_ceiling(above: Sculpt) -> void:
	var half := Vector2(size.x, size.z) / 2.0
	above.block(Vector3(-half.x, -half.y, -0.1), Vector3(half.x, half.y, 0.0), IVORY)
	above.slab_xy(_oval(OVAL).slice(0, 48), 0.0, 0.01, Sculpt.drawn(Color(0.62, 0.74, 0.56), 2))
	above.stroke(_oval(OVAL), [0.18], 0.01, 0.035, Sculpt.drawn(IVORY, 3))
	for across: float in [-1.0, 1.0]:
		for deep: float in [-1.0, 1.0]:
			above.push(Transform3D(Basis.from_scale(Vector3(across, deep, 1.0)), Vector3.ZERO))
			above.stroke(Sculpt.whip(Vector2(cos(0.7), sin(0.7)) * (OVAL + Vector2(0.06, 0.06)), 0.5,
					[Vector2(1.1, 0.9), Vector2(0.7, -1.2), Vector2(0.45, -5.0), Vector2(0.3, -14.0), Vector2(0.2, -26.0)]),
					[0.13, 0.11, 0.09, 0.07, 0.05, 0.0], 0.0, 0.03, Sculpt.drawn(IVORY, 3))
			above.pop()
	above.slab_xy(Sculpt.arc(Vector2.ZERO, 0.3, 0.0, TAU, 24).slice(1), 0.01, 0.05, Sculpt.drawn(BRASS, 4))


## The lamp: three bells of glass, each on a stem of brass that drops from
## the ceiling, swings out and hooks over, no two at the same height.
func _dress_lamp(fitting: Sculpt) -> float:
	var top := size.y - 0.05
	var drops: Array[float] = [0.75, 1.05, 0.9]
	for i in 3:
		var drop := drops[i]
		var turned := Transform3D(Basis(Vector3.UP, i * TAU / 3.0 + 0.5), Vector3.ZERO)
		var stem := Sculpt.sweep(Vector2(0.03, top), Vector2(0.0, top - drop * 1.25), Vector2(0.55, top - drop * 1.35), Vector2(0.6, top - drop + 0.1), 24)
		stem.append_array(Sculpt.whip(stem[stem.size() - 1], PI / 2.0, [Vector2(0.25, -12.5)], -12.5).slice(1))
		fitting.push(turned)
		fitting.stroke(stem, [0.06, 0.05, 0.045], -0.025, 0.025, BRASS)
		fitting.pop()
		var hook := stem[stem.size() - 1]
		var at := turned * Vector3(hook.x, 0.0, 0.0)
		var rings: Array[Vector2] = [Vector2(0.23, hook.y - 0.36), Vector2(0.17, hook.y - 0.27), Vector2(0.1, hook.y - 0.1), Vector2(0.03, hook.y)]
		fitting.cut(Vector2(at.x, at.z), rings, SHADE, 8)
	return top - 1.35
