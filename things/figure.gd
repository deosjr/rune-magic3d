extends Node3D
## A statue of a man on a pedestal, in the manner of the nineteen-twenties:
## one white stone throughout and one mass, broad at the shoulder and
## narrow at the hip, his back against a slab that steps up behind his
## head. He wears a banded cap with a wing at either side. Below the belt
## he is a single pier that narrows to the pedestal, a leg cut on either
## side of a band of chevrons. It faces along local -Z and stands at the
## level of the floor.
##
## It is made in parts, so that it can point. Each arm turns at the
## shoulder and bends at the elbow, and the head turns on the neck. An arm
## that has something to point at keeps its upper half by his side and
## points with the forearm, a finger out, and lifts from the shoulder only
## for what is high up. An arm that has nothing to point at holds its
## closed hand to his chest. See [method point_at].
##
## The front of the pedestal is a plate for an inscription, as wide as the
## runes it has room for. This is a likeness only: it shows runes but it
## casts nothing, sees nothing and has no gemstone.

const Sculpt := preload("res://tower/sculpt.gd")
const Runes := preload("res://magic/runes.gd")
const Glyph := preload("res://magic/glyph.gd")

const GLYPH_SIZE := 0.36   ## As on every statue.
const PEDESTAL := 0.95     ## How high the pedestal is.
const DEPTH := 0.72        ## How deep its shaft is, front to back.
const SIZE := 1.05         ## How big the man is, against the measures he is modelled in: he stands 2.2 m, more than life.
const SHOULDER := Vector3(0.355, 1.53, 0.0)  ## Where his right arm turns; his left is across from it.
const UPPER_ARM := 0.36    ## How far it is from there to the elbow.
const REACH := 0.62        ## And from the elbow to the tip of the finger.
const INDEX := 0.047       ## How far to the side of the middle of the hand the finger it points with is: toward his body.
const HELD := Vector3(0.15, 1.34, -0.2)     ## Where his right hand lies when it is held to his chest.
const NECK := 1.74         ## How high his head turns.
const ROUND := 24          ## How many sides a round form has: enough that no line is drawn where two of them meet.
const TURN_OF_HEAD := Vector2(0.6, 1.25)   ## How far he can tip his head up or down, and turn it to a side (rad).
const MARBLE := Color(0.94, 0.94, 0.94)  ## White, with no colour in it: kept as it is, outside the world's palette, which has no white.
const EBONY := Color(0.1, 0.1, 0.22)     ## The plate the runes are on, so that they can be read: the palette's ink.
const PIER := [Vector2(0.165, 0.08), Vector2(0.215, 0.94)]  ## The pier he rises from: how far it is from its middle to a corner, at its foot and at his hips, and how high each is.
const CHEST := [Vector2(0.31, 1.39), Vector2(0.345, 1.54)]  ## And his chest, the same.
const FLAT := Vector2(0.76, 0.68)  ## How much flatter front to back than across the pier is, and the chest.
const SLAB := 0.12         ## How far behind his middle the face of the slab at his back is.
const INK := Color(1.0, 0.62, 0.1)  ## What runes are written in.

## What he is made of. Everything else in the world takes the colour of the
## light that falls on it and, in the shade, of the air about it, and so
## would he: in a warm room white stone is cream. This takes how much light
## there is and not what colour: he is his own colour in the light and a
## darker shade of it out of the light, wherever he stands, with the same
## hard edge between as everything else. A drawn shape is handed on to the
## eye that draws the lines of ink in the same way: see Sculpt.drawn.
const UNTINTED := """
shader_type spatial;
render_mode specular_disabled, ambient_light_disabled;

uniform float enough = 0.15;  // the light it takes to be lit
uniform float lit = 1.0;      // how bright it is in the light
uniform float shaded = 0.3;   // and out of it

void vertex() {
	// The colours given are as they should look.
	COLOR.rgb = mix(pow((COLOR.rgb + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), COLOR.rgb * (1.0 / 12.92),
			lessThan(COLOR.rgb, vec3(0.04045)));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = COLOR.a;
	SPECULAR = 0.0;
	EMISSION = COLOR.rgb * shaded;
}

void light() {
	vec3 given = LIGHT_COLOR / PI;
	float strength = max(given.r, max(given.g, given.b));
	float amount = ATTENUATION * strength * step(0.0001, dot(NORMAL, LIGHT));
	// Lit is lit, by however many lights.
	DIFFUSE_LIGHT = max(DIFFUSE_LIGHT, vec3(smoothstep(enough, enough * 1.05, amount) * (lit - shaded)));
}
"""

static var _untinted: ShaderMaterial

var sockets := 3            ## How many runes the plate has room for.
var inscription: Array = [] ## Rune ids to show on it, left to right.
var stone := MARBLE         ## What he and his pedestal are cut from.

var _man: Node3D
var _head: Node3D
var _arms := {}     ## &"right" and &"left" -> the upper arm, which turns at the shoulder.
var _fore := {}     ## The forearm of each, which turns at the elbow.
var _fingers := {}  ## The finger of each, which is out only while it points,
var _curled := {}   ## and the same finger closed, for when it does not.
var _aims := {&"right": null, &"left": null}  ## What each arm points at: a place, a Node3D, or nothing.
var _gaze: Variant = null  ## What he looks at, the same.
var _one: Variant = null   ## The one thing he points at, if it is one: he changes hands as it goes round him.
var _asked: Array = []     ## What he was told to point at before he stood anywhere.
var _seen_at: Array = []   ## Where he and what he follows were when he last moved.


func _ready() -> void:
	_add_pedestal()
	_man = Node3D.new()
	_man.name = "Man"
	_man.position.y = PEDESTAL
	_man.scale = Vector3.ONE * SIZE
	add_child(_man)
	_part(_man, "Body", _body())
	_head = Node3D.new()
	_head.name = "Head"
	_head.position.y = NECK
	_man.add_child(_head)
	_part(_head, "Skull", _skull())
	for hand: StringName in [&"right", &"left"]:
		var side := 1.0 if hand == &"right" else -1.0
		var arm := Node3D.new()
		arm.name = "Arm" + String(hand).capitalize()
		arm.position = SHOULDER * Vector3(side, 1.0, 1.0)
		_man.add_child(arm)
		_part(arm, "Upper", _upper_arm())
		var fore := Node3D.new()
		fore.name = "Forearm"
		fore.position.z = -UPPER_ARM
		arm.add_child(fore)
		_part(fore, "Lower", _forearm(side))
		_arms[hand] = arm
		_fore[hand] = fore
		_fingers[hand] = _part(fore, "Finger", _finger(side, true))
		_curled[hand] = _part(fore, "Curled", _finger(side, false))

	# Solid enough not to be walked through.
	var body := StaticBody3D.new()
	body.name = "Solid"
	add_child(body)
	for box: Array in [[Vector3(_width() + 0.2, PEDESTAL, DEPTH + 0.2), Vector3(0.0, PEDESTAL / 2.0, 0.0)],
			[Vector3(1.0, 2.3, 0.6), Vector3(0.0, PEDESTAL + 1.15, 0.06)]]:
		var shape := BoxShape3D.new()
		shape.size = box[0]
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = box[1]
		body.add_child(collider)
	if _asked.is_empty():
		_pose()
	else:
		point_at(_asked)


## Runs only while something he points at or looks at can move: see _pose.
## He is left alone until it has moved, since a lamp draws the shadows of
## whatever stirs anew.
func _process(_delta: float) -> void:
	var where := [global_position]
	for target: Variant in [_aims[&"right"], _aims[&"left"], _gaze]:
		if _there(target):
			where.append(_place(target))
	if where != _seen_at:
		_seen_at = where
		_pose()


## Has him point: at nothing, at one thing or at two. Each is a place in the
## world or a Node3D, and a Node3D he follows as it moves. One thing he
## points at with the arm on its side of him, changing hands if it goes
## round to his other side, and looks at; two he points at with an arm
## each, without crossing them, and looks at the first.
func point_at(targets: Array) -> void:
	if _man == null:
		_asked = targets  # which arm is for which depends on where he stands
		return
	_aims = {&"right": null, &"left": null}
	_gaze = null
	_one = null
	if targets.size() == 1:
		_one = targets[0]
		_aims[&"right" if _aside(_one) >= 0.0 else &"left"] = _one
		_gaze = _one
	elif targets.size() >= 2:
		var first_is_right := _aside(targets[0]) >= _aside(targets[1])
		_aims[&"right"] = targets[0] if first_is_right else targets[1]
		_aims[&"left"] = targets[1] if first_is_right else targets[0]
		_gaze = targets[0]
	_pose()


## Has one arm, &"right" or &"left", point at a place or a Node3D, or hold
## its hand to his chest if it is given nothing.
func aim(hand: StringName, at: Variant) -> void:
	_one = null
	_aims[hand] = at
	_pose()


## Has him look at a place or a Node3D, as far as his neck turns, or
## straight ahead if he is given nothing.
func look(at: Variant) -> void:
	_gaze = at
	_pose()


## Where the tip of a hand's finger is, in the world: where what it points
## with begins.
func fingertip(hand: StringName) -> Vector3:
	return _fore[hand].to_global(Vector3(-INDEX if hand == &"right" else INDEX, 0.012, -REACH))


## How far to his right a thing is, by his own reckoning.
func _aside(target: Variant) -> float:
	return (global_transform.affine_inverse() * _place(target)).x if is_inside_tree() else 0.0


func _place(target: Variant) -> Vector3:
	return target.global_position if target is Node3D else target


## Whether there is something to point at: a place, or a thing that is still there.
func _there(target: Variant) -> bool:
	if typeof(target) == TYPE_OBJECT:
		return is_instance_valid(target)
	return target != null


## Puts his arms and his head where they should be for what he points at
## and looks at.
func _pose() -> void:
	if _man == null or not is_inside_tree():
		return
	if _there(_one):
		# The one thing he points at has the arm on its own side, and keeps it until it is well past his middle.
		var aside := _aside(_one)
		var hand := &"right" if _aims[&"right"] != null else &"left"
		if (hand == &"right" and aside < -0.2) or (hand == &"left" and aside > 0.2):
			_aims[hand] = null
			_aims[&"left" if hand == &"right" else &"right"] = _one
	var upright := _man.global_basis.orthonormalized()
	var follows := false
	for hand: StringName in _arms:
		var side := 1.0 if hand == &"right" else -1.0
		var arm: Node3D = _arms[hand]
		var fore: Node3D = _fore[hand]
		var target: Variant = _aims[hand]
		var points := _there(target) and _place(target).distance_to(arm.global_position) > 0.6
		# The upper arm hangs by his side, a little forward if the arm points.
		var hangs := upright * Vector3(side * (0.1 if points else 0.05), -1.0, -0.12 if points else 0.03).normalized()
		var toward := Vector3.ZERO
		if points:
			toward = _place(target)
			# For what is higher than his shoulder it lifts, the more the higher that is.
			var straight := (toward - arm.global_position).normalized()
			var lift := clampf((straight.angle_to(upright * Vector3.DOWN) - deg_to_rad(80.0)) / deg_to_rad(80.0), 0.0, 1.0) * 0.9
			hangs = hangs.slerp(straight, lift).normalized()
			follows = follows or target is Node3D
		else:
			toward = _man.to_global(HELD * Vector3(side, 1.0, 1.0))
		arm.look_at(arm.global_position + hangs, _up_for(hangs, upright))
		fore.look_at(toward, _up_for(toward - fore.global_position, upright))
		_fingers[hand].visible = points
		_curled[hand].visible = not points
	_head.rotation = Vector3.ZERO
	if _there(_gaze):
		var toward: Vector3 = _man.global_transform.affine_inverse() * _place(_gaze) - Vector3(0.0, NECK + 0.15, 0.0)
		_head.rotation = Vector3(clampf(atan2(toward.y, Vector2(toward.x, toward.z).length()), -TURN_OF_HEAD.x, TURN_OF_HEAD.x),
				clampf(atan2(-toward.x, -toward.z), -TURN_OF_HEAD.y, TURN_OF_HEAD.y), 0.0)
		follows = follows or _gaze is Node3D
	set_process(follows)


## Which way is up for something that is to lie along [param along]: up,
## unless it lies that way itself, and then the way he faces.
func _up_for(along: Vector3, upright: Basis) -> Vector3:
	return Vector3.UP if absf(along.normalized().dot(Vector3.UP)) < 0.98 else upright * Vector3.FORWARD


func _part(under: Node3D, part_name: String, sculpt: Sculpt) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = sculpt.mesh()
	if _untinted == null:
		_untinted = ShaderMaterial.new()
		_untinted.shader = Shader.new()
		_untinted.shader.code = UNTINTED
	part.material_override = _untinted
	under.add_child(part)
	return part


## Something to carve a part of him from: its colour is kept as it is given.
func _stone_of(seed_number: int) -> Sculpt:
	var sculpt := Sculpt.new(seed_number)
	sculpt.as_given = true
	return sculpt


## A form turned on a lathe and then cut flat: one ring over another, each a
## radius and a height, with [param sides] sides all the way up.
func _turned(sculpt: Sculpt, at: Vector2, rings: Array[Vector2], color: Color, sides: int) -> void:
	for i in rings.size() - 1:
		sculpt.prism(at, rings[i].x, rings[i].y, rings[i + 1].y, color, sides, rings[i + 1].x)


## A ball, round enough that no line is drawn on it.
func _ball(sculpt: Sculpt, middle: Vector3, radius: float, color: Color) -> void:
	var rings: Array[Vector2] = []
	for i in 13:
		var up := -PI / 2.0 + i * PI / 12.0
		rings.append(Vector2(maxf(0.002, cos(up) * radius), middle.y + sin(up) * radius))
	_turned(sculpt, Vector2(middle.x, middle.z), rings, color, ROUND)


## One of the two slanting faces at the front of a form with six sides and
## an edge down its front: the one on his right. [param ends] are the form
## at its foot and at its head, each how far it is from its middle to a
## corner and how high, and it is [param flat] times as deep as it is wide.
## Returns where the face is, and after that where on it its three other
## corners lie, the first being at its foot on the front edge: the head of
## that edge, and the foot and the head of the edge at its side.
func _face(ends: Array, flat: float) -> Array:
	var corners: Array[Vector3] = []
	for end: Vector2 in ends:
		corners.append(Vector3(0.0, end.y, -end.x * flat))
		corners.append(Vector3(end.x * cos(PI / 6.0), end.y, -end.x * sin(PI / 6.0) * flat))
	var across := (corners[1] - corners[0]).normalized()
	var out := across.cross(corners[2] - corners[0]).normalized()
	if out.dot(Vector3(corners[1].x, 0.0, corners[1].z)) < 0.0:
		out = -out
	var up := out.cross(across)
	if up.y < 0.0:
		up = -up
	var frame := Transform3D(Basis(across, up, out), corners[0])
	var back := frame.affine_inverse()
	return [frame, back * corners[2], back * corners[1], back * corners[3], ends[0].y, ends[1].y]


## An outline on such a face. Each point of it is how far across the face it
## is, from the front edge (0) to the side edge (1), and how high.
func _on(face: Array, points: Array) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for point: Vector2 in points:
		var up: float = (point.y - face[4]) / (face[5] - face[4])
		var edge: Vector3 = Vector3.ZERO.lerp(face[1], up)
		var side: Vector3 = (face[2] as Vector3).lerp(face[3], up)
		var at := edge.lerp(side, point.x)
		outline.append(Vector2(at.x, at.y))
	return outline


## How wide the pedestal's shaft is: the plate, and a margin.
func _width() -> float:
	return maxf(0.9, sockets * GLYPH_SIZE * 1.25 + 0.34)


## The pedestal: a foot, a step, a shaft with the plate on its front and a
## stepped fin on either side, a band and a top. The plate is dark, in a
## frame, for runes to be read on.
func _add_pedestal() -> void:
	var half := Vector2(_width(), DEPTH) / 2.0
	var drawn := Sculpt.drawn(stone, 4)
	var block := _stone_of(70)
	block.block(Vector3(-half.x - 0.1, 0.0, -half.y - 0.1), Vector3(half.x + 0.1, 0.1, half.y + 0.1), stone)
	block.block(Vector3(-half.x - 0.05, 0.1, -half.y - 0.05), Vector3(half.x + 0.05, 0.18, half.y + 0.05), stone)
	block.block(Vector3(-half.x, 0.18, -half.y), Vector3(half.x, 0.8, half.y), stone)
	block.block(Vector3(-half.x - 0.04, 0.8, -half.y - 0.04), Vector3(half.x + 0.04, 0.86, half.y + 0.04), drawn)
	block.block(Vector3(-half.x, 0.86, -half.y), Vector3(half.x, PEDESTAL, half.y), stone)
	for side: float in [-1.0, 1.0]:
		for step: Vector3 in [Vector3(0.06, 0.62, 0.22), Vector3(0.12, 0.42, 0.13)]:  # how far out, how high, half how deep
			block.block(Vector3(side * half.x, 0.18, -step.z), Vector3(side * (half.x + step.x), step.y, step.z), drawn)
	var plate := Vector2(sockets * GLYPH_SIZE * 1.25 + 0.1, 0.5) / 2.0
	var middle := 0.49
	var front := -half.y
	block.block(Vector3(-plate.x - 0.035, middle - plate.y - 0.035, front), Vector3(plate.x + 0.035, middle + plate.y + 0.035, front - 0.012), drawn)
	block.block(Vector3(-plate.x, middle - plate.y, front), Vector3(plate.x, middle + plate.y, front - 0.016), EBONY)
	_part(self, "Pedestal", block)

	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.cull_mode = BaseMaterial3D.CULL_DISABLED
	ink.albedo_color = INK
	for i in mini(inscription.size(), sockets):
		var glyph := MeshInstance3D.new()
		glyph.name = "Rune%d" % (i + 1)
		glyph.mesh = Glyph.mesh(Runes.strokes(inscription[i]), GLYPH_SIZE, GLYPH_SIZE * 0.1)
		glyph.material_override = ink
		glyph.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# It is read from in front: the first rune is at his right hand.
		glyph.position = Vector3(((sockets - 1) / 2.0 - i) * GLYPH_SIZE * 1.25, middle, front - 0.022)
		glyph.rotation.y = PI
		add_child(glyph)


## Everything of him but his head and arms, in one piece with the slab at
## his back.
##
## Below the belt he is a pier of six sides that narrows to its foot, with
## one edge down its front. A cloth hangs from the belt over that edge and
## runs on down as a band, with chevrons on it, and on either side of the
## band a leg is one long flat plane. Above, the trunk has six sides too, an
## edge down the middle of the chest, a ledge under the chest and a plate
## on each side of it. The round of each shoulder is part of the trunk, and
## the arm turns inside it.
func _body() -> Sculpt:
	var body := _stone_of(71)
	var drawn := Sculpt.drawn(stone, 4)
	var foot: Vector2 = PIER[0]
	var hips: Vector2 = PIER[1]
	body.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, FLAT.x)), Vector3.ZERO))
	_turned(body, Vector2.ZERO, [Vector2(foot.x + 0.04, 0.0), Vector2(foot.x + 0.04, 0.05), Vector2(foot.x, foot.y), hips,
			Vector2(hips.x + 0.005, 1.04), Vector2(0.19, 1.12)], stone, 6)
	_turned(body, Vector2.ZERO, [Vector2(0.232, 1.05), Vector2(0.212, 1.13)], drawn, 6)
	body.pop()
	body.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, FLAT.y)), Vector3.ZERO))
	_turned(body, Vector2.ZERO, [Vector2(0.19, 1.12), Vector2(0.245, 1.34), CHEST[0], CHEST[1], Vector2(0.335, 1.61), Vector2(0.12, 1.7)],
			stone, 6)
	body.pop()
	body.prism(Vector2.ZERO, 0.078, 1.62, 1.77, stone, ROUND)
	for side: float in [-1.0, 1.0]:
		_ball(body, SHOULDER * Vector3(side, 1.0, 1.0), 0.118, stone)

	# What is cut on the pier and on the chest, on the face to his right of the front edge and on the one to his left.
	var pier := _face(PIER, FLAT.x)
	var chest := _face(CHEST, FLAT.y)
	for side: float in [1.0, -1.0]:
		body.push(Transform3D(Basis.from_scale(Vector3(side, 1.0, 1.0)), Vector3.ZERO))
		body.push(pier[0])
		body.slab_xy(_on(pier, [Vector2(0.5, 0.1), Vector2(0.5, 0.9), Vector2(0.96, 0.9), Vector2(0.96, 0.1)]), 0.0, 0.02, Sculpt.drawn(stone, 0))
		body.slab_xy(_on(pier, [Vector2(0.0, 1.08), Vector2(0.62, 1.08), Vector2(0.62, 0.84), Vector2(0.4, 0.84), Vector2(0.4, 0.17),
				Vector2(0.0, 0.1)]), 0.0, 0.035, drawn)
		for i in 5:
			var low := 0.2 + i * 0.135
			body.slab_xy(_on(pier, [Vector2(0.0, low), Vector2(0.4, low + 0.07), Vector2(0.4, low + 0.125), Vector2(0.0, low + 0.055)]),
					0.035, 0.047, Sculpt.drawn(stone, 2))
		body.pop()
		body.push(chest[0])
		body.slab_xy(_on(chest, [Vector2(0.07, 1.405), Vector2(0.07, 1.53), Vector2(0.8, 1.53), Vector2(0.95, 1.5), Vector2(0.95, 1.46),
				Vector2(0.7, 1.405)]), 0.0, 0.022, Sculpt.drawn(stone, 0))
		body.pop()
		body.pop()

	# The slab at his back: widest and lowest at its sides, and stepping up and forward to behind his head.
	for step: Vector3 in [Vector3(0.43, 0.98, 0.0), Vector3(0.36, 1.6, 0.02), Vector3(0.22, 2.16, 0.04)]:  # half how wide, how high, how far forward
		body.block(Vector3(-step.x, 0.0, SLAB - step.z), Vector3(step.x, step.y, SLAB + 0.2), stone)
		body.block(Vector3(-step.x, step.y - 0.035, SLAB - step.z - 0.012), Vector3(step.x, step.y, SLAB + 0.2), Sculpt.drawn(stone, 1))
	return body


## His head, from where it turns on the neck: smooth and long, with a ledge
## for a brow, a wedge for a nose, a line for a mouth and a square chin,
## under a cap with a band round it and a wing at either side that sweeps
## back in three feathers.
func _skull() -> Sculpt:
	var skull := _stone_of(72)
	var drawn := Sculpt.drawn(stone, 4)
	skull.push(Transform3D(Basis.from_scale(Vector3(1.0, 1.0, 1.14)), Vector3.ZERO))
	_turned(skull, Vector2.ZERO, [Vector2(0.05, -0.02), Vector2(0.085, 0.03), Vector2(0.108, 0.12), Vector2(0.112, 0.2), Vector2(0.105, 0.27)],
			stone, ROUND)
	_turned(skull, Vector2.ZERO, [Vector2(0.126, 0.2), Vector2(0.124, 0.255)], drawn, ROUND)
	_turned(skull, Vector2.ZERO, [Vector2(0.118, 0.255), Vector2(0.11, 0.3), Vector2(0.092, 0.335), Vector2(0.065, 0.358), Vector2(0.03, 0.37)],
			stone, ROUND)
	skull.pop()
	skull.block(Vector3(-0.088, 0.178, -0.152), Vector3(0.088, 0.205, -0.09), stone)   # his brow
	skull.block(Vector3(-0.036, 0.052, -0.134), Vector3(0.036, 0.066, -0.09), Sculpt.drawn(stone, 1))  # his mouth
	skull.block(Vector3(-0.048, -0.025, -0.128), Vector3(0.048, 0.03, -0.05), stone)   # his chin
	skull.push(Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3.ZERO))  # what follows lies in planes that run from front to back
	skull.slab_xy(PackedVector2Array([Vector2(-0.118, 0.2), Vector2(-0.14, 0.2), Vector2(-0.172, 0.105), Vector2(-0.118, 0.092)]), -0.017, 0.017,
			stone)  # his nose
	var wing := PackedVector2Array([Vector2(-0.05, 0.2), Vector2(-0.05, 0.31), Vector2(0.02, 0.37), Vector2(0.22, 0.46), Vector2(0.13, 0.345),
			Vector2(0.21, 0.36), Vector2(0.12, 0.265), Vector2(0.17, 0.26), Vector2(0.07, 0.2)])
	for side: float in [-1.0, 1.0]:
		skull.slab_xy(wing, side * 0.12, side * 0.144, drawn)
	skull.pop()
	return skull


## An upper arm, from where it turns in the round of the shoulder, lying
## along -Z: thick at the shoulder, with a band round it, and a ball at the
## elbow for the forearm to turn in.
func _upper_arm() -> Sculpt:
	var limb := _stone_of(73)
	limb.push(Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO))  # what is turned upright lies along the arm
	_turned(limb, Vector2.ZERO, [Vector2(0.1, 0.0), Vector2(0.106, 0.1), Vector2(0.086, UPPER_ARM)], stone, ROUND)
	_turned(limb, Vector2.ZERO, [Vector2(0.11, 0.17), Vector2(0.105, 0.25)], Sculpt.drawn(stone, 4), ROUND)
	_ball(limb, Vector3(0.0, UPPER_ARM, 0.0), 0.088, stone)
	limb.pop()
	return limb


## A forearm, from the elbow, lying along -Z, with a cuff, and a closed
## hand: the palm, three fingers curled under it and the thumb along the
## side toward his body. The finger it points with is apart: see _finger.
func _forearm(side: float) -> Sculpt:
	var limb := _stone_of(74)
	limb.push(Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO))
	_turned(limb, Vector2.ZERO, [Vector2(0.082, 0.0), Vector2(0.09, 0.1), Vector2(0.066, 0.3)], stone, ROUND)
	_turned(limb, Vector2.ZERO, [Vector2(0.078, 0.22), Vector2(0.073, 0.295)], Sculpt.drawn(stone, 4), ROUND)
	limb.box(Vector3(0.0, 0.365, 0.0), Vector3(0.126, 0.13, 0.096), stone)
	for i in range(1, 4):
		limb.box(Vector3(-side * (INDEX - i * 0.0313), 0.455, -0.012), Vector3(0.029, 0.062, 0.086), Sculpt.drawn(stone, i % 3))
	limb.box(Vector3(-side * 0.076, 0.385, 0.0), Vector3(0.03, 0.105, 0.046), Sculpt.drawn(stone, 1))
	limb.pop()
	return limb


## The finger a hand points with, out along the arm past the closed hand,
## or the same finger curled like the others.
func _finger(side: float, out: bool) -> Sculpt:
	var finger := _stone_of(75)
	finger.push(Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO))
	if out:
		finger.prism(Vector2(-side * INDEX, 0.012), 0.023, 0.43, REACH, Sculpt.drawn(stone, 3), 4, 0.016, "stone", PI / 4.0)
	else:
		finger.box(Vector3(-side * INDEX, 0.455, -0.012), Vector3(0.029, 0.062, 0.086), Sculpt.drawn(stone, 3))
	finger.pop()
	return finger
