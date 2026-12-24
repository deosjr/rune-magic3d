extends Node3D
## Builds the whole game in code: a row of puzzle rooms running north (-Z),
## each closed by a door that is the goal of that room, plus the player and
## the HUD. Nothing here is precious; move things into scenes in the editor
## once you know what you want to keep.

const Player := preload("res://player.gd")
const Pickable := preload("res://pickable.gd")
const Door := preload("res://things/door.gd")
const Plate := preload("res://things/plate.gd")
const Statue := preload("res://things/statue.gd")
const Tablet := preload("res://things/tablet.gd")
const Runes := preload("res://magic/runes.gd")
const Slate := preload("res://ui/slate.gd")

const ROOM_SIZE := 12.0
const WALL_HEIGHT := 7.0
const WALL_THICKNESS := 0.5
const DOORWAY_WIDTH := 1.3

const AWAY := 1     ## Door swings out of the room: push it from inside.
const TOWARD := -1  ## Door swings into the room: pull it from inside.

const FLOOR_COLOR := Color(0.35, 0.35, 0.38)
const WALL_COLOR := Color(0.75, 0.72, 0.65)
const LEDGE_COLOR := Color(0.5, 0.48, 0.45)

var _room_count := 0


func _ready() -> void:
	_add_lighting()

	# South wall of the first room; every room after that shares a wall with
	# the room before it.
	_add_static_box("WallSouth", Vector3(ROOM_SIZE, WALL_HEIGHT, WALL_THICKNESS),
			Vector3(0.0, WALL_HEIGHT / 2.0, ROOM_SIZE / 2.0), WALL_COLOR)

	_room_push()
	_room_pull()
	_room_statue()
	_room_plate()
	_room_end()

	var slate := _add_hud()
	_spawn_player(slate)


## Room 1: the door swings away. `push this`.
func _room_push() -> void:
	var room := _add_room(0.0, AWAY)
	_add_tablet(room + Vector3(2.2, 1.6, -5.72), [Runes.PUSH, Runes.THIS])
	_add_cube(room + Vector3(-2.5, 0.4, -1.5), 0.8, Color(0.2, 0.55, 0.85))
	_add_cube(room + Vector3(2.5, 0.3, -2.0), 0.6, Color(0.25, 0.75, 0.35))


## Room 2: the door swings toward you. `pull this`.
func _room_pull() -> void:
	var room := _add_room(0.0, TOWARD)
	_add_tablet(room + Vector3(2.2, 1.6, -5.72), [Runes.PULL])
	_add_cube(room + Vector3(3.0, 0.35, 1.0), 0.7, Color(0.85, 0.25, 0.2))


## Room 3: the door is up on a ledge, next to a statue. Inscribe the statue
## and set it off: `pull caster` brings you to it, `pull origin` does nothing.
## Walking into its gaze with `pull this` on it works too.
func _room_statue() -> void:
	var ledge := 2.2
	var room := _add_room(ledge, AWAY)
	_add_tablet(room + Vector3(2.5, 1.3, -1.97), [Runes.CASTER, Runes.ORIGIN])  # on the ledge face
	var statue := Statue.new()
	statue.name = "Statue"
	statue.position = room + Vector3(-3.0, ledge, -3.5)
	statue.rotation.y = PI  # look south, into the room
	add_child(statue)


## Room 4: a higher ledge and a pressure plate. `push this` on the plate makes
## a launch pad for whatever lands on it.
func _room_plate() -> void:
	var room := _add_room(2.5, AWAY)
	var plate := Plate.new()
	plate.name = "Plate"
	plate.position = room + Vector3(0.0, 0.0, 0.0)
	add_child(plate)
	_add_cube(room + Vector3(-3.0, 0.3, 2.0), 0.6, Color(0.9, 0.75, 0.2))


func _room_end() -> void:
	_add_room(0.0, 0)


## Adds the shell of the next room to the north and returns its centre at
## floor level. The north wall gets a doorway with a door on a ledge of
## [param ledge_height] (0 for none); pass 0 for [param door_opens] for a
## solid wall instead.
func _add_room(ledge_height: float, door_opens: int) -> Vector3:
	var index := _room_count
	_room_count += 1
	var room := Vector3(0.0, 0.0, -index * ROOM_SIZE)
	var half := ROOM_SIZE / 2.0
	var north := room.z - half
	var label := "Room%d" % (index + 1)

	_add_static_box(label + "Floor", Vector3(ROOM_SIZE, WALL_THICKNESS, ROOM_SIZE),
			room + Vector3(0.0, -WALL_THICKNESS / 2.0, 0.0), FLOOR_COLOR)
	_add_static_box(label + "Ceiling", Vector3(ROOM_SIZE, WALL_THICKNESS, ROOM_SIZE),
			room + Vector3(0.0, WALL_HEIGHT + WALL_THICKNESS / 2.0, 0.0), Color.TRANSPARENT)
	_add_static_box(label + "WallWest", Vector3(WALL_THICKNESS, WALL_HEIGHT, ROOM_SIZE),
			room + Vector3(-half, WALL_HEIGHT / 2.0, 0.0), WALL_COLOR)
	_add_static_box(label + "WallEast", Vector3(WALL_THICKNESS, WALL_HEIGHT, ROOM_SIZE),
			room + Vector3(half, WALL_HEIGHT / 2.0, 0.0), WALL_COLOR)

	if ledge_height > 0.0:
		var depth := 4.0
		_add_static_box(label + "Ledge", Vector3(ROOM_SIZE, ledge_height, depth),
				Vector3(0.0, ledge_height / 2.0, north + depth / 2.0), LEDGE_COLOR)

	if door_opens == 0:
		_add_static_box(label + "WallNorth", Vector3(ROOM_SIZE, WALL_HEIGHT, WALL_THICKNESS),
				Vector3(0.0, WALL_HEIGHT / 2.0, north), WALL_COLOR)
		return room

	# North wall in pieces around the doorway: left, right, above, below.
	var side := (ROOM_SIZE - DOORWAY_WIDTH) / 2.0
	var side_x := DOORWAY_WIDTH / 2.0 + side / 2.0
	var top := ledge_height + Door.HEIGHT
	_add_static_box(label + "WallNorthLeft", Vector3(side, WALL_HEIGHT, WALL_THICKNESS),
			Vector3(-side_x, WALL_HEIGHT / 2.0, north), WALL_COLOR)
	_add_static_box(label + "WallNorthRight", Vector3(side, WALL_HEIGHT, WALL_THICKNESS),
			Vector3(side_x, WALL_HEIGHT / 2.0, north), WALL_COLOR)
	_add_static_box(label + "Lintel", Vector3(DOORWAY_WIDTH, WALL_HEIGHT - top, WALL_THICKNESS),
			Vector3(0.0, (WALL_HEIGHT + top) / 2.0, north), WALL_COLOR)
	if ledge_height > 0.0:
		_add_static_box(label + "Sill", Vector3(DOORWAY_WIDTH, ledge_height, WALL_THICKNESS),
				Vector3(0.0, ledge_height / 2.0, north), LEDGE_COLOR)

	var door := Door.new()
	door.name = label + "Door"
	door.opens = door_opens
	door.position = Vector3(-Door.WIDTH / 2.0, ledge_height, north)
	add_child(door)
	return room


func _add_lighting() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	add_child(sun)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.65, 0.75)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.4
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


## Adds an immovable box. A fully transparent colour makes it an invisible wall.
func _add_static_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	_attach_box(body, size, color)
	add_child(body)


func _add_cube(pos: Vector3, edge: float, color: Color) -> void:
	var cube := Pickable.new()
	cube.position = pos
	cube.mass = edge * edge * edge * 10.0
	_attach_box(cube, Vector3.ONE * edge, color)
	add_child(cube, true)


## Adds a tablet facing south that shows the given runes with their names.
func _add_tablet(pos: Vector3, runes: Array) -> void:
	var tablet := Tablet.new()
	tablet.runes = runes
	tablet.position = pos
	add_child(tablet, true)


func _spawn_player(slate: Slate) -> void:
	var player := Player.new()
	player.name = "Player"
	player.slate = slate
	player.position = Vector3(0.0, 1.0, 4.0)
	add_child(player)


func _add_hud() -> Slate:
	var layer := CanvasLayer.new()
	add_child(layer)

	var slate := Slate.new()
	slate.name = "Slate"
	layer.add_child(slate)

	var dot := ColorRect.new()
	dot.color = Color.WHITE
	dot.size = Vector2(4.0, 4.0)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)

	var hint := Label.new()
	hint.text = ("WASD move · Space jump · Left click grab/drop · Tab spellbook · "
			+ "Right click cast · E inscribe · F set off · Esc free mouse")
	hint.position = Vector2(12.0, 8.0)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hint)
	return slate


## Gives a physics body a box collider and, unless the colour is fully
## transparent, a matching box mesh.
func _attach_box(body: PhysicsBody3D, size: Vector3, color: Color) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)

	if color.a == 0.0:
		return
	var box := BoxMesh.new()
	box.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = box
	mesh.material_override = material
	body.add_child(mesh)
