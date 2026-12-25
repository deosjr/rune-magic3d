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

const SOUTH := PI          ## Yaw that makes a statue look back into its room.
const EAST := -PI / 2.0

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
	_room_inscribe()
	_room_plate()
	_room_gaze()
	_room_cast()
	_room_caster()
	_room_incantation()
	_room_end()

	_spawn_player(_add_hud())


## Room 1: a spell. A statue by the entrance carries `push this` and shoves
## you as you cross its gaze. The tablet names those runes; the door swings
## away, so the same spell opens it.
func _room_push() -> void:
	var room := _add_room(0.0, AWAY)
	_add_statue("Room1Statue", room + Vector3(-5.4, 0.0, 0.5), EAST, -8.0,
			[Runes.PUSH, Runes.THIS])
	_add_tablet(room + Vector3(2.2, 1.6, -5.72), [Runes.PUSH, Runes.THIS])
	_add_cube(room + Vector3(-2.5, 0.4, -2.5), 0.8, Color(0.2, 0.55, 0.85))
	_add_cube(room + Vector3(2.5, 0.3, -3.0), 0.6, Color(0.25, 0.75, 0.35))


## Room 2: pull, by contrast. The same statue with one rune changed yanks you
## toward it. The door swings toward you.
func _room_pull() -> void:
	var room := _add_room(0.0, TOWARD)
	_add_statue("Room2Statue", room + Vector3(-5.4, 0.0, 2.5), EAST, -8.0,
			[Runes.PULL, Runes.THIS])
	_add_tablet(room + Vector3(2.2, 1.6, -5.72), [Runes.PULL])
	_add_cube(room + Vector3(3.0, 0.35, -1.0), 0.7, Color(0.85, 0.25, 0.2))


## Room 3: writing. A statue carries a long spell and stares at a blank
## plate. The first thing to leave its gaze makes it see the plate anew, and
## it writes `push this` there for all to see. The tablet names the two new
## runes; the written plate is the way up to the door.
func _room_inscribe() -> void:
	var room := _add_room(2.5, AWAY)
	_add_statue("Room3Statue", room + Vector3(-5.4, 0.0, 0.0), EAST, -15.8,
			[Runes.INSCRIBE, Runes.THIS, Runes.QUOTE, Runes.PUSH, Runes.THIS])
	_add_plate("Room3Plate", room)
	_add_tablet(room + Vector3(2.5, 1.4, -1.97), [Runes.INSCRIBE, Runes.QUOTE])  # on the ledge face


## Room 4: writing it yourself. The same ledge and a blank plate, but no
## statue to write on it: the spell from the room before, copied as it was.
func _room_plate() -> void:
	var room := _add_room(2.5, TOWARD)
	_add_plate("Room4Plate", room)
	_add_cube(room + Vector3(-3.0, 0.3, 2.0), 0.6, Color(0.9, 0.75, 0.2))


## Room 5: a different holder. The door is up on a ledge beside a blank
## statue whose gaze rests on the floor. The copied spell with one rune
## changed puts `pull this` on it; then step into the gaze: its `this` is
## what it sees.
func _room_gaze() -> void:
	var ledge := 2.2
	var room := _add_room(ledge, AWAY)
	_add_statue("Room5Statue", room + Vector3(-3.0, ledge, -3.5), SOUTH, -30.0, [])


## Room 6: cast. The statue on the ledge stares at the sky, so nothing can
## step into its gaze, and its spell is carved in: `pull` and a rune not met
## yet. The tablet names cast. `cast this` at the statue sets its spell off,
## and that spell brings you up.
func _room_cast() -> void:
	var ledge := 2.2
	var room := _add_room(ledge, AWAY)
	_add_statue("Room6Statue", room + Vector3(-3.0, ledge, -3.5), SOUTH, 20.0,
			[Runes.PULL, Runes.CASTER])
	_add_tablet(room + Vector3(2.5, 1.3, -1.97), [Runes.CAST])  # on the ledge face


## Room 7: caster and origin. The same ledge, but the statue is blank and
## stares at a cube on a high shelf. The tablet names the rune from the room
## before and its mirror image. `pull caster` brings you up, `pull origin`
## does nothing, and `pull this` only fetches the cube.
func _room_caster() -> void:
	var ledge := 2.2
	var room := _add_room(ledge, AWAY)
	_add_statue("Room7Statue", room + Vector3(-3.0, ledge, -3.5), SOUTH, 0.0, [])
	_add_tablet(room + Vector3(2.5, 1.3, -1.97), [Runes.CASTER, Runes.ORIGIN])  # on the ledge face
	_add_static_box("Room7Shelf", Vector3(1.2, 0.2, 1.0),
			room + Vector3(-3.0, 3.7, 5.25), LEDGE_COLOR)  # too high to jump onto
	_add_cube(room + Vector3(-3.0, 4.2, 5.25), 0.8, Color(0.6, 0.35, 0.8))


## Room 8: a longer spell. The statue by the entrance shoves you just as the
## first one did, but with two more runes in front. Nothing explains them;
## the spell can be copied and works as written.
func _room_incantation() -> void:
	var room := _add_room(0.0, AWAY)
	_add_statue("Room8Statue", room + Vector3(-5.4, 0.0, 0.5), EAST, -8.0,
			[Runes.CAST, Runes.QUOTE, Runes.PUSH, Runes.THIS])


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


## Adds a statue looking along [param yaw], its gaze tilted by [param pitch]
## degrees (negative is down), carrying [param spell]. It has two sockets,
## or as many as its spell needs.
func _add_statue(node_name: String, pos: Vector3, yaw: float, pitch: float, spell: Array) -> void:
	var statue := Statue.new()
	statue.name = node_name
	statue.position = pos
	statue.rotation.y = yaw
	statue.gaze_pitch = deg_to_rad(pitch)
	statue.spell = spell
	statue.sockets = maxi(statue.sockets, spell.size())
	add_child(statue)


func _add_plate(node_name: String, pos: Vector3) -> void:
	var plate := Plate.new()
	plate.name = node_name
	plate.position = pos
	add_child(plate)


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


## Builds the HUD and returns the spellbook.
func _add_hud() -> Slate:
	var layer := CanvasLayer.new()
	add_child(layer)

	var dot := ColorRect.new()
	dot.color = Color.WHITE
	dot.size = Vector2(4.0, 4.0)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)

	# Above the crosshair, so the open book covers it.
	var slate := Slate.new()
	slate.name = "Slate"
	layer.add_child(slate)

	var hint := Label.new()
	hint.text = ("WASD move · Space jump · Left click grab/drop · Tab spellbook · "
			+ "1-5 choose spell · Right click cast · Esc free mouse")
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
