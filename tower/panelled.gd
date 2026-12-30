extends Node3D
## A room panelled in wood, to be looked at: four walls, a floor, a ceiling
## and a lamp hanging in its middle. The node is at the middle of the room,
## at the level of its floor, and it only dresses the room: whoever adds it
## makes the room solid.
##
## What the panelling is like is for the room that extends this to say. A
## wall is dressed as if you stood before it: x runs along it from its left
## end, y is up, and z comes out of it into the room. The floor and the
## ceiling are dressed the same way, seen from above and from below, about
## the middle of the room.

const Sculpt := preload("res://tower/sculpt.gd")

const SIDES: Array[String] = ["north", "east", "south", "west"]
const DOOR := Vector2(1.6, 2.5)  ## How wide and how high the doorway is.
const REVEAL := 0.2              ## How deep the room's half of the doorway is: half the wall it goes through.
const BAY := 2.0                 ## How far apart the uprights of the panelling stand.

const EBONY := Color(0.05, 0.05, 0.07)
const MAHOGANY := Color(0.2, 0.12, 0.07)
const HONEY := Color(0.72, 0.5, 0.33)
const PEAR := Color(0.5, 0.5, 0.5)
const IVORY := Color(0.62, 0.62, 0.62)
const BRASS := Color(0.86, 0.64, 0.26)
const SAGE := Color(0.46, 0.56, 0.4)

var size := Vector3(8.0, 4.5, 8.0)  ## How far it is across, west to east; how high; and how deep, north to south.
var door_side := ""                 ## The wall the doorway is in, in its middle: none if this is left empty.
var feature_side := ""              ## The wall that has the room's showpiece.
var air := Color(0.42, 0.34, 0.46)  ## The colour everything in it is in the shade.
var lamp_color := Color(1.0, 0.9, 0.72)

var _lamp: OmniLight3D


func _ready() -> void:
	for side in SIDES:
		var wall := Sculpt.new(SIDES.find(side) + 1)
		wall.push(_wall(side))
		_dress_wall(wall, side, _length(side))
		_prop("Wall" + side.capitalize(), wall)
	var ground := Sculpt.new(11)
	ground.push(Transform3D(Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP), Vector3.ZERO))
	_dress_floor(ground)
	_prop("Floor", ground)
	var above := Sculpt.new(12)
	above.push(Transform3D(Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0.0, size.y, 0.0)))
	_dress_ceiling(above)
	_prop("Ceiling", above)
	var fitting := Sculpt.new(13)
	var hangs := _dress_lamp(fitting)
	_prop("LampFitting", fitting).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = lamp_color
	lamp.light_energy = 2.2
	lamp.omni_range = 14.0
	lamp.position = Vector3(0.0, hangs, 0.0)
	add_child(lamp)
	_lamp = lamp

	var probe := ReflectionProbe.new()
	probe.name = "Air"
	probe.size = Vector3(size.x + 2.0 * REVEAL, size.y, size.z + 2.0 * REVEAL)
	probe.position.y = size.y / 2.0
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = air
	probe.ambient_color_energy = 0.9
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	add_child(probe)


## The lamp lights whoever looks on only while they stand in this room. In
## a doorway the lamp of the room beyond would reach them as well, and what
## two lamps light is brighter than lit: so each lamp leaves the first
## render layer, which is theirs, alone until they are in its own room.
func _process(_delta: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var at := to_local(eye.global_position)
	var here := absf(at.x) <= size.x / 2.0 + REVEAL and absf(at.z) <= size.z / 2.0 + REVEAL
	var lights := (_lamp.light_cull_mask & ~1) | int(here)
	if lights != _lamp.light_cull_mask:
		_lamp.light_cull_mask = lights


## How long the wall on a side is.
func _length(side: String) -> float:
	return size.x if side == "north" or side == "south" else size.z


## Where the wall on a side is: what takes a place on it, as you stand
## before it, to that place in the room.
func _wall(side: String) -> Transform3D:
	var half := size / 2.0
	match side:
		"north":
			return Transform3D(Basis.IDENTITY, Vector3(-half.x, 0.0, -half.z))
		"south":
			return Transform3D(Basis(Vector3.UP, PI), Vector3(half.x, 0.0, half.z))
		"west":
			return Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(-half.x, 0.0, half.z))
	return Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(half.x, 0.0, -half.z))


## The wall itself, behind its panelling: flat, with the doorway through it
## if it has one. Returns where the doorway begins and ends along the wall,
## or nothing twice.
func _backing(wall: Sculpt, side: String, length: float, color: Color) -> Vector2:
	if side != door_side:
		wall.block(Vector3(0.0, 0.0, -REVEAL), Vector3(length, size.y, 0.0), color)
		return Vector2.ZERO
	var door := Vector2(length / 2.0 - DOOR.x / 2.0, length / 2.0 + DOOR.x / 2.0)
	wall.block(Vector3(0.0, 0.0, -REVEAL), Vector3(door.x, size.y, 0.0), color)
	wall.block(Vector3(door.y, 0.0, -REVEAL), Vector3(length, size.y, 0.0), color)
	wall.block(Vector3(door.x, DOOR.y, -REVEAL), Vector3(door.y, size.y, 0.0), color)
	return door


func _dress_wall(_wall_made: Sculpt, _side: String, _length_of: float) -> void:
	pass


func _dress_floor(_ground: Sculpt) -> void:
	pass


func _dress_ceiling(_above: Sculpt) -> void:
	pass


## Makes the lamp and returns how high its light hangs.
func _dress_lamp(_fitting: Sculpt) -> float:
	return size.y - 1.0


func _prop(prop_name: String, sculpt: Sculpt) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.name = prop_name
	prop.mesh = sculpt.mesh()
	add_child(prop, true)
	return prop
