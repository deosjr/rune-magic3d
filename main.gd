extends Node3D
## Builds the whole game in code, plus the player and the HUD. There are two
## worlds to build, and [member world] says which.
##
## The castle is where the game starts: a courtyard, the reception hall on
## the ground floor of the big tower, the small tower with the jumping pad
## against it, and the floor above the hall. It is laid out as planned in
## design/plan.js, as far as that goes.
##
## The rooms are what was built before it, kept for trying things out: a
## hub with wings leading off it, and a trial of the small tower. Start the
## game with `--rooms` after a `--` to get them, or set [member world].
##
## The rooms: a hub with wings leading off it. A wing is a row of rooms, each closed by a door that
## is the goal of that room. Lessons run north of the hub and puzzles east,
## so a player who knows the runes can walk straight to the puzzles. West
## and south are workshops: each a room for trying one thing out without
## the walk.
##
## Every wing is built as if it ran north (-Z) and then turned as a whole, so
## room code can keep saying north, south, east and west.
## Nothing here is precious; move things into scenes in the editor once you
## know what you want to keep.

const Player := preload("res://player.gd")
const Pickable := preload("res://pickable.gd")
const Door := preload("res://things/door.gd")
const Plate := preload("res://things/plate.gd")
const Statue := preload("res://things/statue.gd")
const Tablet := preload("res://things/tablet.gd")
const Orrery := preload("res://things/orrery.gd")
const Gate := preload("res://things/gate.gd")
const Bar := preload("res://things/bar.gd")
const Brazier := preload("res://things/brazier.gd")
const Chamber := preload("res://tower/chamber.gd")
const Shaft := preload("res://tower/shaft.gd")
const Ring := preload("res://things/ring.gd")
const Rings := preload("res://magic/rings.gd")
const Bird := preload("res://things/bird.gd")
const Lodestone := preload("res://things/lodestone.gd")
const Mote := preload("res://things/mote.gd")
const Turtle := preload("res://things/turtle.gd")
const Stele := preload("res://things/stele.gd")
const Lamp := preload("res://things/lamp.gd")
const Gem := preload("res://things/gem.gd")
const Book := preload("res://things/book.gd")
const Tome := preload("res://things/tome.gd")
const Cart := preload("res://things/cart.gd")
const Hall := preload("res://tower/hall.gd")
const Room := preload("res://tower/room.gd")
const Yard := preload("res://tower/yard.gd")
const Deco := preload("res://tower/deco.gd")
const Nouveau := preload("res://tower/nouveau.gd")
const Figure := preload("res://things/figure.gd")
const Runes := preload("res://magic/runes.gd")
const Slate := preload("res://ui/slate.gd")
const Sculpt := preload("res://tower/sculpt.gd")
const Flat := preload("res://tower/flat.gd")

const ROOM_SIZE := 12.0
const WALL_HEIGHT := 8.0
const WALL_THICKNESS := 0.5
const DOORWAY_WIDTH := 1.3
const HUB := Vector3(0.0, 0.0, ROOM_SIZE)  ## Centre of the hub's floor.
const TOWER := Vector3(60.0, 0.0, 84.0)    ## Where the small tower stands, clear of every wing.

const BIG_TOWER := Vector3(1.0, 0.0, 0.0)      ## The castle: the middle of the big tower, at the level of the ground outside.
const SMALL_TOWER := Vector3(0.0, 0.0, 11.25)  ## The middle of the small tower, against the big tower's south side.
const YARD := Vector3(-17.0, 0.0, 4.0)         ## The middle of the courtyard, west of both towers.
const PIT := 1.5           ## How far the floor of the reception hall lies below the ground: one cell of the grid.
const GALLERY := 1.88      ## Where the hall's gallery ends and the hall below begins: south of this is at ground level.
const HALL_DOOR := 4.0     ## Where along the hall's west wall the door from the courtyard is.
const FACE := 0.28         ## How far in from the middle of a wall the face of a dressed room's wall stands.
const UPPER_HEIGHT := 7.5  ## How high the rooms on the floor above the hall are: five cells.
const CRATE := Vector3(1.4, 2.05, 1.0)  ## The heavy box before the small tower's door.
const CRATE_MASS := 960.0  ## What the box weighs (kg): so that it takes about twelve mana to get it over a hump, more than the one ring has.
const CHOCK := Vector3(1.5, 0.3, 1.0)   ## One of the two humps it stands between, as long as it is wide.
const WOOD_COLOR := Color(0.34, 0.22, 0.13)
const AVIARY_CELLS := 10   ## How many cells of two metres the aviary is across, and deep.
const AVIARY_LEVELS := 6   ## And how many of a metre and a half it is high.
const AVIARY_BIRDS := 24
const TURTLE_START := Vector3(-1.5, 0.0, -3.0)   ## Where the turtle stands to begin with, in its hall, looking east.
const TURTLE_FLOOR := Rect2(-3.4, -9.3, 12.7, 14.6)  ## The floor it keeps to: clear of the stones, x and z.
const TURN_STONES := 6    ## How many grey stones there are to make turns on.
const RULE_ROWS := 11     ## How many rows of a red and a blue stone there are.
const RULES_FROM := 7.0   ## Where the first row stands; the rest follow northward, 1.2 m apart.
const RULE_COLUMNS := {"red": -7.0, "blue": -5.0}
const RULE_COLORS := {"red": Color(1.0, 0.3, 0.25), "blue": Color(0.3, 0.55, 1.0)}
const LONG_SPELL := 20    ## How many runes a spell in the aviary's book can hold: room to write a whole rule on a stone.
## The tome in the turtle's hall: four pages, each written as the notes of the tome in the castle are.
const TURTLE_TOME: Array = [
	[
		[&"", "THE STONES. (Read again for the next page: the dragon, the arrowhead, the snowflake.)"],
		[&"", "A stone with writing on it is a spell waiting. ZU at its writing sets it off. Four carved stones by the south wall move the turtle: HOME, LEFT, RIGHT, STEP. A turn is a twelfth of a full turn."],
		[&"", "Every other stone is blank and has two arms. In what is written on a stone, BEH is the stone its long arm points at and LEH the one its short arm points at."],
		[&"", "To write on a stone I fix my other hand on it (Q) and say RIT LEH KU BEGIN ... END. Inside, ZU BEH and ZU LEH are left as they are, for the stone to follow by its arms. ZU UNK BEH is settled as I write it: it becomes the stone my ring hand is fixed on (E)."],
		[&"", "To copy: RIT LEH BEH, ring hand on the writing to copy, other hand on the stone to write on. RIT ALL LEH BEH writes it on every stone of that colour within four metres."],
		[&"", "The grey stones point at LEFT (long arm) and RIGHT (short arm). So ZU BEH ZU BEH on a grey stone is a sixth of a turn to the left, and three of them a quarter."],
		[&"", "The red and blue stones stand in rows. Every one of them points its long arm at the next red and its short arm at the next blue."],
		[&"", "The plate sends the turtle home and casts the first red stone. A stone that is a copy of STEP is where a figure stops going deeper: put steps on a nearer row for a simpler figure."],
	],
	[
		[&"", "THE DRAGON. Two rules, and quarter turns."],
		[&"", "On one grey stone: RIT LEH KU BEGIN ZU BEH ZU BEH ZU BEH END. That is a quarter turn left. On another, the same with LEH for each BEH inside: a quarter turn right."],
		[&"", "The rule is one spell: RIT LEH KU BEGIN ZU BEH ZU UNK BEH ZU LEH END. It says: the next red, a turn, the next blue."],
		[&"", "With my ring hand on the left quarter turn, write it on a red stone, and copy that onto all the red."],
		[&"", "With my ring hand on the right quarter turn, write it on a blue stone, and copy that onto all the blue."],
		[&"", "Copy STEP onto the last red and the last blue. Then the plate. Every row is one fold of the dragon."],
	],
	[
		[&"", "THE ARROWHEAD. Two rules that call each other, and sixth turns."],
		[&"", "Two grey stones: ZU BEH ZU BEH on one, a sixth left; ZU LEH ZU LEH on the other, a sixth right."],
		[&"", "Red, with my ring hand on the sixth right: RIT LEH KU BEGIN ZU LEH ZU UNK BEH ZU BEH ZU UNK BEH ZU LEH END. The next blue, a turn, the next red, a turn, the next blue."],
		[&"", "Blue, with my ring hand on the sixth left: RIT LEH KU BEGIN ZU BEH ZU UNK BEH ZU LEH ZU UNK BEH ZU BEH END."],
		[&"", "Copy each onto all of its colour, then STEP onto a red and a blue of one row: the sixth row makes a triangle that fits the floor. Each row is one size of triangle."],
	],
	[
		[&"", "THE SNOWFLAKE. One rule in two halves: the wide turn on the red, the narrow one on the blue."],
		[&"", "Three grey stones: a sixth left (ZU BEH ZU BEH), and a third right, which is four of them: RIT LEH KU BEGIN ZU LEH ZU LEH ZU LEH ZU LEH END."],
		[&"", "Red, with my ring hand on the third right: RIT LEH KU BEGIN ZU LEH ZU UNK BEH ZU LEH END. Copy it onto all the red."],
		[&"", "Blue, with my ring hand on the sixth left: RIT LEH KU BEGIN ZU BEH ZU UNK BEH ZU BEH END. Copy it onto all the blue."],
		[&"", "The first red makes three sides of it. With my ring hand on the third right: RIT LEH KU BEGIN ZU BEH ZU UNK BEH ZU BEH ZU UNK BEH ZU BEH ZU UNK BEH END."],
		[&"", "Copy STEP onto a red stone further on: the eighth red for a flake that fits the floor. Two rows on is one size bigger."],
	],
]
const MOTES := 300          ## How many motes hang in the hall beside the aviary.
const MOTE_STONE := 4.0     ## How high the lodestone of that hall hangs: the cloud gathers round it.
const MOTE_STIRRER := Vector3(0.0, 0.95, 1.4)  ## Where the stone that stirs the cloud stands: south of under the lodestone, so the whirl leans.
const MOTE_PILLARS: Array[Vector2] = [Vector2(-1.8, 0.0), Vector2(1.8, 0.0)]  ## Where its two pillars stand, from its middle.
const MOTE_COLORS: Array[Color] = [Color(0.75, 0.9, 1.0), Color(0.55, 0.8, 1.0), Color(0.8, 0.65, 1.0),
		Color(1.0, 0.7, 0.75), Color(1.0, 0.8, 0.45)]  ## From the lightest motes to the heaviest.
const BIRD_COLORS: Array[Color] = [Color(1.0, 0.3, 0.25), Color(1.0, 0.72, 0.15), Color(0.35, 0.9, 0.4),
		Color(0.25, 0.75, 1.0), Color(0.75, 0.45, 1.0), Color(1.0, 0.45, 0.75)]
const COLONNADE := 4.0  ## How far from the middle of the castle's brazier floor each of its two rows of pillars stands.
const COLONNADE_BAYS: Array[float] = [-4.0, 0.0, 4.0]  ## And where along the room the pillars of a row are.
const LAMP_HEIGHT := 2.1  ## How high the hall's lamps hang above the ground: clear of a head on the stairs.
## Where the pillars of the workshop's brazier room stand, from its middle:
## placed by a search, so that one patch of its floor has every brazier in view.
const BRAZIER_PILLARS: Array[Vector2] = [Vector2(-3.6, -3.4), Vector2(-4.2, -0.8), Vector2(-4.0, 4.0),
		Vector2(-0.6, -1.4), Vector2(4.2, 1.8), Vector2(3.8, -0.2), Vector2(-2.0, 3.2), Vector2(-1.6, 1.4)]

const AWAY := 1     ## Door swings out of the room: push it from inside.
const TOWARD := -1  ## Door swings into the room: shove it toward you from inside.

const SOUTH := PI          ## Yaw that makes a statue look back into its room.
const EAST := -PI / 2.0
const WEST := PI / 2.0

const LOW_LEDGE := 2.0     ## A shove toward a statue on it lifts you there, from underneath.
const HIGH_LEDGE := 4.5    ## Too high for a launch or a shove alone, or to write on from below.
const PEN_LEDGE := 3.9     ## The same, but low enough for a statue on the floor to write up to.
const LEDGE_STATUE := Vector3(-3.0, LOW_LEDGE, -2.95)   ## Close to the edge of a low ledge.
const HIGH_STATUE := Vector3(-3.0, HIGH_LEDGE, -2.95)
const FAR_PLATE := Vector3(-3.0, 0.0, 4.9)     ## Against the far wall: nothing but a launch reaches a gaze over it.
const OVER_PLATE := Vector3(0.0, 3.2, 0.0)     ## Where a gaze should pass to catch a launch.
const DRAW_IN := [Runes.NEGATE, Runes.PUSH, Runes.THIS]
const OVER_PILLARS := 10.0  ## The gem of a ledge statue whose pull has to lift a person over a pillar in its gaze.
const PEN_SPELL := [Runes.INSCRIBE, Runes.THIS, Runes.QUOTE, Runes.NEGATE, Runes.PUSH, Runes.THIS]

const FLOOR_COLOR := Color(0.35, 0.35, 0.38)
const WALL_COLOR := Color(0.75, 0.72, 0.65)
const LEDGE_COLOR := Color(0.5, 0.48, 0.45)
const SIGN_COLOR := Color(1.0, 0.62, 0.1)
const DAYLIT := 4  ## The render layer the sun lights: every mesh not in a shaded room is put on it as well as its own.
const SHADED := 2  ## The render layer of a room the sun does not reach: what is in it is lit only by what is near it.

var _wing: Node3D     ## What is being built: the hub, then each wing in turn.
var _room_count := 0  ## Rooms in that wing so far.


## Which world is built: &"castle", where the game starts, &"rooms",
## &"aviary", one hall with a flock of birds in it, or &"panels", two rooms
## panelled in wood.
var world := &"castle"


func _ready() -> void:
	if "--rooms" in OS.get_cmdline_user_args():
		world = &"rooms"
	if "--aviary" in OS.get_cmdline_user_args():
		world = &"aviary"
	if "--panels" in OS.get_cmdline_user_args():
		world = &"panels"
	_add_lighting()
	Statue.Reserve.quick_by_default = world == &"rooms"  # the rooms were made for gems that fill in a beat
	Statue.Spell.paced_by_runes = world == &"rooms"      # and for spells paced by the runes they evaluate, not by their casts
	if world == &"rooms":
		_build_rooms()
	elif world == &"aviary":
		_build_aviary()
	elif world == &"panels":
		_build_panels()
	else:
		_build_castle()
	_ink(get_node("Player"))


## The hub with its wings, and the trial of the small tower.
func _build_rooms() -> void:
	_add_hub()

	_start_wing("Lessons", HUB + Vector3(0.0, 0.0, -ROOM_SIZE), 0.0)
	_room_first_cast()
	_room_push()
	_room_pull()
	_room_inscribe()
	_room_plate()
	_room_gaze()
	_room_strength()
	_room_cast()
	_room_caster()
	_room_incantation()
	_add_hub_gate("More lessons")  # straight to the lessons that follow, for who knows the first ten
	_room_all()
	_room_hands()
	_room_unquote()
	_room_two_orders()
	_room_end()

	# Puzzles teach nothing new: each needs the runes put together.
	_start_wing("Puzzles", HUB + Vector3(ROOM_SIZE, 0.0, 0.0), -PI / 2.0)
	_puzzle_leg_up()
	_puzzle_clear_the_view()
	_puzzle_pen(PEN_SPELL)
	_puzzle_pen([])
	_room_end()

	# Workshops: rooms for trying one thing out. A gate by each entrance
	# leads on to the next room, so none has to be solved to reach another.
	_start_wing("Workshop", HUB + Vector3(-ROOM_SIZE, 0.0, 0.0), PI / 2.0)
	_puzzle_pen([], true)
	_add_skip()
	_puzzle_all()
	_add_skip()
	_puzzle_keep_hold()
	_add_skip()
	_puzzle_lob()
	_add_skip()
	_puzzle_braziers()
	_add_skip()
	_puzzle_lift()  # the wing ends here: the way back to the hub is on its gallery

	_start_wing("Workshop II", HUB + Vector3(0.0, 0.0, ROOM_SIZE), PI)
	_puzzle_arm()
	_add_skip()
	_room_end()

	_add_tower(TOWER, false)
	# These rooms were made for flat plates, which shove straight up wherever on them a thing stands.
	for plate: Node in find_children("*", "StaticBody3D", true, false):
		if plate is Plate:
			plate.depth = 0.0
	_spawn_player(_add_hud(), HUB + Vector3(0.0, 1.0, 3.2), 0.0)  # facing the orrery's tablet
	_let_daylight_in()


## The aviary: one high hall, twenty metres square, with a flock of birds
## in it and a lodestone hanging in its middle. A doorway in its east wall
## leads to a second hall, of motes, and one in its west wall to a third, of
## turtles. Nothing here is a puzzle:
## it is there to be watched, and altered by whoever wants to try. Every
## bird flies by the spell on its back, three shoves at itself, and the
## lodestone draws them all in a little so that the flock keeps to the
## middle of the hall. You have the book with every rune in it, and the
## four rings of the dominant hand.
##
## The hall is dressed from the tower's pieces on a grid. Here are only
## what makes it solid, and the things a spell has to do with.
func _build_aviary() -> void:
	_wing = Node3D.new()
	_wing.name = "Aviary"
	add_child(_wing)
	var clear := Color.TRANSPARENT
	var half := AVIARY_CELLS * 1.0  # a cell is two metres
	var high := AVIARY_LEVELS * 1.5
	var thick := WALL_THICKNESS / 2.0
	_add_block("Floor", Vector3(-half - thick, -0.3, -half - thick), Vector3(half + thick, 0.0, half + thick), clear)
	_add_block("Ceiling", Vector3(-half - thick, high, -half - thick), Vector3(half + thick, high + 0.3, half + thick), clear)
	# The east wall is the one it shares with the hall of motes and the west wall the one it shares with the hall of
	# turtles, and the doorway to each is in the middle of the wall.
	var jamb: float = Shaft.DOOR_WIDTH / 2.0
	for side: float in [-1.0, 1.0]:
		var wall := "WallWest" if side < 0.0 else "WallEast"
		_add_block(wall + "North", Vector3(side * half - thick, 0.0, -half), Vector3(side * half + thick, high, -jamb), clear)
		_add_block(wall + "South", Vector3(side * half - thick, 0.0, jamb), Vector3(side * half + thick, high, half), clear)
		_add_block(wall + "Lintel", Vector3(side * half - thick, Door.HEIGHT, -jamb), Vector3(side * half + thick, high, jamb), clear)
	for side: float in [-1.0, 1.0]:
		_add_block("WallNorth" if side < 0.0 else "WallSouth", Vector3(-half, 0.0, side * half - thick),
				Vector3(half, high, side * half + thick), clear)
	var hall := Room.new()
	hall.name = "Dressing"
	hall.cells = Vector2i(AVIARY_CELLS, AVIARY_CELLS)
	hall.levels = AVIARY_LEVELS
	hall.floor_piece = "floor"
	hall.doorways = [["east", AVIARY_CELLS / 2 - 1, 0], ["west", AVIARY_CELLS / 2 - 1, 0]]
	for side: String in ["north", "east", "south", "west"]:
		for cell: int in ([1, 2, 7, 8] if side in ["east", "west"] else [2, 4, 5, 7]):
			hall.windows.append([side, cell, 1, 4])
	_wing.add_child(hall)
	for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.light_color = Color(1.0, 0.86, 0.66)
		lamp.light_energy = 1.4
		lamp.omni_range = 16.0
		lamp.position = Vector3(corner.x * half * 0.55, high * 0.6, corner.y * half * 0.55)
		_wing.add_child(lamp, true)

	var middle := Vector3(0.0, high / 2.0, 0.0)
	var placed := RandomNumberGenerator.new()
	placed.seed = 7
	var birds: Array[Bird] = []
	for i in AVIARY_BIRDS:
		var bird := Bird.new()
		bird.name = "Bird%d" % (i + 1)
		bird.color = BIRD_COLORS[i % BIRD_COLORS.size()]
		bird.position = middle + Vector3(placed.randf_range(-5.0, 5.0), placed.randf_range(-2.5, 2.5), placed.randf_range(-5.0, 5.0))
		bird.linear_velocity = Vector3(placed.randf_range(-1.0, 1.0), placed.randf_range(-0.3, 0.3), placed.randf_range(-1.0, 1.0)).normalized() * 3.0
		_wing.add_child(bird)
		birds.append(bird)
	var lodestone := Lodestone.new()
	lodestone.name = "Lodestone"
	lodestone.kin = birds[0]
	lodestone.position = middle
	_wing.add_child(lodestone)
	_shade(_wing)
	_add_mote_hall(Vector3(2.0 * half, 0.0, 0.0))
	_add_turtle_hall(Vector3(-2.0 * half, 0.0, 0.0))

	var slate := _add_hud()
	_spawn_player(slate, Vector3(0.0, 1.0, half - 2.5), 0.0)
	slate.cap = LONG_SPELL
	slate.retired = [Runes.NEGATE]
	for rune: StringName in Runes.ALL:
		slate.unlock(Runes.name_of(rune))
	_let_daylight_in()


## Two rooms panelled in wood, side by side, with a doorway between them:
## the western one in the straight, stepped lines of the nineteen-twenties,
## the eastern one in the curling lines of the years before. Nothing here is
## a puzzle, and nothing in them has to do with a spell: they are there to
## be looked at. Each room dresses itself; here is only what makes them
## solid. You start in the western room, before its hearth.
func _build_panels() -> void:
	_wing = Node3D.new()
	_wing.name = "Panels"
	add_child(_wing)
	var clear := Color.TRANSPARENT
	var room := Vector3(8.0, 4.5, 8.0)
	var thick: float = Deco.REVEAL  # half of the wall between the two
	var reach := room.x + thick     # how far the two rooms go, east and west of that wall's middle
	var deep := room.z / 2.0
	var jamb: float = Deco.DOOR.x / 2.0
	_add_block("Floor", Vector3(-reach - thick, -0.3, -deep - thick), Vector3(reach + thick, 0.0, deep + thick), clear)
	_add_block("Ceiling", Vector3(-reach - thick, room.y, -deep - thick), Vector3(reach + thick, room.y + 0.3, deep + thick), clear)
	for side: float in [-1.0, 1.0]:
		_add_block("WallNorth" if side < 0.0 else "WallSouth", Vector3(-reach, 0.0, side * deep), Vector3(reach, room.y, side * (deep + 2.0 * thick)),
				clear)
		_add_block("WallWest" if side < 0.0 else "WallEast", Vector3(side * reach, 0.0, -deep), Vector3(side * (reach + 2.0 * thick), room.y, deep),
				clear)
		_add_block("Between" + ("North" if side < 0.0 else "South"), Vector3(-thick, 0.0, side * jamb), Vector3(thick, room.y, side * deep), clear)
	_add_block("BetweenLintel", Vector3(-thick, Deco.DOOR.y, -jamb), Vector3(thick, room.y, jamb), clear)

	var deco := Deco.new()
	deco.name = "Deco"
	deco.size = room
	deco.door_side = "east"
	deco.feature_side = "west"
	deco.position.x = -thick - room.x / 2.0
	_wing.add_child(deco)
	var nouveau := Nouveau.new()
	nouveau.name = "Nouveau"
	nouveau.size = room
	nouveau.door_side = "west"
	nouveau.feature_side = "east"
	nouveau.position.x = thick + room.x / 2.0
	_wing.add_child(nouveau)

	# Three statues of a man stand in the western room, to show what one can do. The one north of the
	# hearth points at you wherever you go. The one south of it points at two things, the lamp and a
	# fan on the wall. The one by the doorway points at nothing.
	var follower := _add_figure(deco, "FigureNorth", Vector3(-2.7, 0.0, -2.8), EAST, 2, [Runes.PUSH, Runes.THIS])
	var pointer := _add_figure(deco, "FigureSouth", Vector3(-2.7, 0.0, 2.8), EAST, 3, [Runes.PUSH, Runes.THIS, Runes.THAT])
	pointer.point_at([deco.to_global(Vector3(0.0, 3.4, 0.0)), deco.to_global(Vector3(-1.0, 2.75, 4.0))])
	_add_figure(deco, "FigureAtRest", Vector3(3.0, 0.0, 2.9), WEST, 1, [])
	_shade(_wing)
	# Each room is lit by its own lamp alone. Light that came through the doorway from the other one
	# would lie on the floor as a patch brighter than lit.
	for panelled: Node3D in [deco, nouveau]:
		var own := 16 if panelled == deco else 32
		for mesh: MeshInstance3D in panelled.find_children("*", "MeshInstance3D", true, false):
			mesh.layers = SHADED | own
		(panelled.get_node("Lamp") as OmniLight3D).light_cull_mask = 1 | own  # and you, wherever you stand

	var slate := _add_hud()
	var player := _spawn_player(slate, Vector3(-2.4, 1.0, 0.0), WEST)
	follower.point_at([player.camera])
	for rune: StringName in Runes.ALL:
		slate.unlock(Runes.name_of(rune))
	_let_daylight_in()


## Stands a statue of a man in a room: where, in the room's own measures,
## which way it faces, how many runes its pedestal has room for and which
## it shows.
func _add_figure(room: Node3D, figure_name: String, at: Vector3, yaw: float, sockets: int, runes: Array) -> Figure:
	var figure := Figure.new()
	figure.name = figure_name
	figure.sockets = sockets
	figure.inscription = runes
	figure.position = at
	figure.rotation.y = yaw
	room.add_child(figure)
	return figure


## The hall of motes, through the doorway in the aviary's east wall: as big
## as the aviary, with a few hundred motes hanging in it. A mote has no
## spell of its own. Two stones drive them all, each with one spell and a
## small quick gem. A lodestone hangs in the middle and draws every mote in.
## A second stone stands on the floor, a little south of under it, and sends
## every mote round its line of sight to the lodestone. Between them the
## cloud gathers into a whirl round the lodestone, leaning the way that line
## leans, the lighter motes further out. Two pillars stand beside the
## lodestone: a mote behind one is out of a stone's sight and gets nothing
## from it, so each pillar casts a shadow in the cloud, one for each stone.
## The second stone is not straight under the first because then the two
## shadows of a pillar would be one, and a mote that drifted into it would
## get nothing from either and stay there.
func _add_mote_hall(at: Vector3) -> void:
	_wing = Node3D.new()
	_wing.name = "Motes"
	_wing.position = at
	add_child(_wing)
	var clear := Color.TRANSPARENT
	var half := AVIARY_CELLS * 1.0
	var high := AVIARY_LEVELS * 1.5
	var thick := WALL_THICKNESS / 2.0
	_add_block("Floor", Vector3(-half - thick, -0.3, -half - thick), Vector3(half + thick, 0.0, half + thick), clear)
	_add_block("Ceiling", Vector3(-half - thick, high, -half - thick), Vector3(half + thick, high + 0.3, half + thick), clear)
	_add_block("WallEast", Vector3(half - thick, 0.0, -half), Vector3(half + thick, high, half), clear)  # the west one is the aviary's
	for side: float in [-1.0, 1.0]:
		_add_block("WallNorth" if side < 0.0 else "WallSouth", Vector3(-half, 0.0, side * half - thick),
				Vector3(half, high, side * half + thick), clear)
	for i in MOTE_PILLARS.size():
		_add_static_box("Pillar%d" % (i + 1), Vector3(0.8, high, 0.8), Vector3(MOTE_PILLARS[i].x, high / 2.0, MOTE_PILLARS[i].y), clear)
	var hall := Room.new()
	hall.name = "Dressing"
	hall.cells = Vector2i(AVIARY_CELLS, AVIARY_CELLS)
	hall.levels = AVIARY_LEVELS
	hall.floor_piece = "floor"
	hall.pillars = MOTE_PILLARS
	hall.doorways = [["west", AVIARY_CELLS / 2 - 1, 0]]
	for side: String in ["north", "east", "south", "west"]:
		for cell: int in ([1, 2, 7, 8] if side == "west" else [2, 4, 5, 7]):
			hall.windows.append([side, cell, 1, 4])
	_wing.add_child(hall)
	for end: float in [-1.0, 1.0]:  # dim: the motes are what is bright here
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.light_color = Color(0.7, 0.8, 1.0)
		lamp.light_energy = 0.8
		lamp.omni_range = 16.0
		lamp.position = Vector3(0.0, high * 0.7, end * half * 0.55)
		_wing.add_child(lamp, true)

	var scattered := RandomNumberGenerator.new()
	scattered.seed = 11
	var motes: Array[Mote] = []
	for i in MOTES:
		var mote := Mote.new()
		mote.name = "Mote%d" % (i + 1)
		var heavy := float(i % MOTE_COLORS.size()) / (MOTE_COLORS.size() - 1)  # 0 for the lightest sort, 1 for the heaviest
		mote.mass = lerpf(0.005, 0.02, heavy)
		mote.color = MOTE_COLORS[i % MOTE_COLORS.size()]
		mote.position = Vector3(scattered.randf_range(-7.0, 7.0), scattered.randf_range(0.6, 7.5), scattered.randf_range(-7.0, 7.0))
		_wing.add_child(mote)
		motes.append(mote)
	var lodestone := Lodestone.new()
	lodestone.name = "Lodestone"
	lodestone.kin = motes[0]
	lodestone.power = MOTES * 0.000002  # a pull,
	lodestone.position = Vector3(0.0, MOTE_STONE, 0.0)
	_wing.add_child(lodestone)
	var stirrer := Lodestone.new()
	stirrer.name = "Stirrer"
	stirrer.footed = true
	stirrer.power = MOTES * 0.0000063  # and three times that to stir with: the whirl is some ten metres across
	stirrer.spell = [Runes.CAST, Runes.LET, Runes.QUOTE, Runes.BEGIN, Runes.PUSH, Runes.EVERY, Runes.mark(motes[0]), Runes.ROT,
			Runes.mark(lodestone), Runes.CAST, Runes.LET, Runes.END]
	stirrer.position = MOTE_STIRRER
	_wing.add_child(stirrer)
	_shade(_wing)


## The hall of the turtle, through the doorway in the aviary's west wall:
## a place to draw. One turtle with a pen stands on the floor. Four stones
## by the south wall are carved with its doings: home, step, turn left,
## turn right. Every other stone in the hall is blank, and what is drawn is
## up to whoever writes on them.
##
## The blank stones point at each other, and a spell written on one can
## cast the stones it points at, so a rule that says "the stone after me"
## is the same writing wherever it stands. Six grey stones face the stones
## for the turns: on those you make a turn of your own size. The rest stand
## in rows in the west of the hall, a red and a blue stone to a row. Every
## one of them points its long arm at the red stone of the next row and its
## short arm at the blue one. That is enough to write any of three figures
## on: a snowflake, an arrowhead and a dragon. A tome by the door says how.
## The book you have in these halls holds twenty runes to a spell, where
## the castle's holds twelve: room to write a whole rule on a stone.
##
## A plate sends the turtle home and casts the first red stone.
func _add_turtle_hall(at: Vector3) -> void:
	_wing = Node3D.new()
	_wing.name = "Turtles"
	_wing.position = at
	add_child(_wing)
	var clear := Color.TRANSPARENT
	var half := AVIARY_CELLS * 1.0
	var high := AVIARY_LEVELS * 1.5
	var thick := WALL_THICKNESS / 2.0
	_add_block("Floor", Vector3(-half - thick, -0.3, -half - thick), Vector3(half + thick, 0.0, half + thick), clear)
	_add_block("Ceiling", Vector3(-half - thick, high, -half - thick), Vector3(half + thick, high + 0.3, half + thick), clear)
	_add_block("WallWest", Vector3(-half - thick, 0.0, -half), Vector3(-half + thick, high, half), clear)  # the east one is the aviary's
	for side: float in [-1.0, 1.0]:
		_add_block("WallNorth" if side < 0.0 else "WallSouth", Vector3(-half, 0.0, side * half - thick),
				Vector3(half, high, side * half + thick), clear)
	var hall := Room.new()
	hall.name = "Dressing"
	hall.cells = Vector2i(AVIARY_CELLS, AVIARY_CELLS)
	hall.levels = AVIARY_LEVELS
	hall.floor_piece = "floor"
	hall.doorways = [["east", AVIARY_CELLS / 2 - 1, 0]]
	for side: String in ["north", "east", "south", "west"]:
		for cell: int in ([1, 2, 7, 8] if side == "east" else [2, 4, 5, 7]):
			hall.windows.append([side, cell, 2, 3])  # high up: stones stand along the south wall under them
	_wing.add_child(hall)
	for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]:
		var lamp := OmniLight3D.new()
		lamp.name = "Lamp"
		lamp.light_color = Color(1.0, 0.9, 0.75)
		lamp.light_energy = 1.2
		lamp.omni_range = 16.0
		lamp.position = Vector3(corner.x * half * 0.5, high * 0.55, corner.y * half * 0.5)
		_wing.add_child(lamp, true)

	var turtle := Turtle.new()
	turtle.name = "Turtle"
	turtle.position = TURTLE_START
	turtle.bounds = TURTLE_FLOOR
	_wing.add_child(turtle)

	# The four stones for its doings, against the south wall, carved.
	var wall := half - FACE - Stele.SIZE.z / 2.0 - 0.06
	var mark := Runes.mark(turtle)
	var doings := {}
	for doing: Array in [["Home", 0.6, turtle.tail(), Turtle.TAIL], ["Left", 1.6, turtle.left(), Turtle.LEFT],
			["Right", 2.4, turtle.right(), Turtle.RIGHT], ["Step", 3.4, turtle.nose(), Turtle.NOSE]]:
		var stele := Stele.new()
		stele.name = doing[0]
		stele.color = doing[3]
		stele.sort = &"stone/doing"
		stele.sealed = true
		stele.sockets = 4
		stele.spell = [Runes.PUSH, mark, Runes.TO, Runes.mark(doing[2])]
		stele.position = Vector3(doing[1], 0.0, wall)
		stele.rotation.y = PI  # its face to the hall
		_wing.add_child(stele)
		doings[doing[0]] = stele
	# Six grey stones facing them, each with its long arm at the stone for left and its short one at the stone for right.
	for i in TURN_STONES:
		var stele := Stele.new()
		stele.name = "Turn%d" % (i + 1)
		stele.color = Color(0.78, 0.78, 0.82).lerp(Color(1.0, 1.0, 1.0), float(i) / TURN_STONES)
		stele.sort = &"stone/turn"
		stele.sockets = 12
		stele.aims = [doings["Left"].position, doings["Right"].position]
		stele.position = Vector3(0.8 * i, 0.0, wall - 2.4)
		stele.rotation.y = PI
		_wing.add_child(stele)

	# The rows, from the south going north: a red and a blue stone in each, and each of them with its long arm at the
	# next red and its short arm at the next blue.
	var first: Stele
	for row in RULE_ROWS:
		for colour: String in ["red", "blue"]:
			var stele := Stele.new()
			stele.name = colour.capitalize() + str(row + 1)
			stele.color = RULE_COLORS[colour]
			stele.sort = StringName("stone/" + colour)
			stele.sockets = 16
			stele.position = Vector3(RULE_COLUMNS[colour], 0.0, RULES_FROM - 1.2 * row)
			if row < RULE_ROWS - 1:
				stele.aims = [Vector3(RULE_COLUMNS["red"], 0.0, RULES_FROM - 1.2 * (row + 1)),
						Vector3(RULE_COLUMNS["blue"], 0.0, RULES_FROM - 1.2 * (row + 1))]
			_wing.add_child(stele)
			if first == null:
				first = stele

	var plate := Plate.new()
	plate.name = "Plate"
	plate.position = Vector3(-2.2, 0.0, 7.8)
	plate.spell = [Runes.CAST, Runes.mark(doings["Home"].slot()), Runes.CAST, Runes.mark(first.slot())]
	plate.sockets = 4
	plate.power = 2.0
	_wing.add_child(plate)
	# Its gem fills in a beat. A prod takes all a gem has, and a spell that has emptied its gem waits for it to
	# fill: with a gem as slow as most, that would be half a minute for every step.
	plate.get_node("Reserve").refill = plate.power * Engine.physics_ticks_per_second
	var tome := Tome.new()
	tome.name = "Tome"
	tome.pages = TURTLE_TOME
	tome.position = Vector3(6.5, 0.0, 6.0)
	tome.rotation.y = PI  # read from the north, the hall behind you
	_wing.add_child(tome)
	_shade(_wing)


## The castle, as far as it is built. You start in the courtyard with
## nothing: no spellbook, and no ring on any finger. Every finger is held
## out, so a ring gives from the moment it is found, and the book's spells
## hold out all four.
func _build_castle() -> void:
	# The sun stands in the south-west here, on the faces the towers show the courtyard.
	(get_node("Sun") as DirectionalLight3D).rotation_degrees = Vector3(-48.0, -115.0, 0.0)
	_add_courtyard()
	_add_reception_hall()
	_add_tower(SMALL_TOWER, true)
	_add_brazier_floor()
	var slate := _add_hud()
	var player := _spawn_player(slate, Vector3(YARD.x, 1.0, HALL_DOOR), EAST)  # facing the door of the big tower
	slate.has_book = false
	slate.retired = [Runes.NEGATE]  # from and to say all it said: the castle's book does not take it
	slate.presets.fill(15)
	player.rings.owned.fill(false)
	player.rings.out.fill(true)
	_let_daylight_in()


## The courtyard: flagged ground west of the two towers, walled in on its
## other sides by wings that are not built yet. The door of the big tower
## stands open in its face. A gate in the south wall is shut.
##
## Like every room of the castle it is dressed from the tower's pieces on a
## grid, by a node of its own, and what is added here only makes it solid.
func _add_courtyard() -> void:
	_wing = Node3D.new()
	_wing.name = "Courtyard"
	add_child(_wing)
	var clear := Color.TRANSPARENT
	var thick := WALL_THICKNESS / 2.0
	var half := 12.0
	var west := YARD.x - half
	var east := YARD.x + half  # the middle of the towers' west walls
	var north := YARD.z - half
	var south := YARD.z + half
	var cell: float = Shaft.Pieces.CELL.y
	var high: float = Yard.WALL * cell
	_add_block("Ground", Vector3(west - thick, -WALL_THICKNESS, north - thick), Vector3(east + thick, 0.0, south + thick), clear)
	_add_block("WallWest", Vector3(west - thick, 0.0, north - thick), Vector3(west + thick, high, south + thick), clear)
	_add_block("WallNorth", Vector3(west, 0.0, north - thick), Vector3(east + thick, high, north + thick), clear)
	_add_block("WallSouth", Vector3(west, 0.0, south - thick), Vector3(east + thick, high, south + thick), clear)
	_add_block("WallEast", Vector3(east - thick, 0.0, north), Vector3(east + thick, high, BIG_TOWER.z - ROOM_SIZE / 2.0), clear)

	var yard := Yard.new()
	yard.name = "Dressing"
	yard.position = YARD
	yard.cells = Vector2i(12, 12)
	# The big tower's face is seven cells high and the small tower's ten. The corner cell north of the
	# big tower has the end of the north wing behind it, as high as the big tower, and counts with it.
	var big_top := roundi((Shaft.STOREY + UPPER_HEIGHT) / cell)
	yard.towers = [[0, 6, big_top], [7, 11, Shaft.LEVELS]]
	yard.door = 5
	# The windows of the room above the hall, and of every other storey of the small tower.
	yard.tower_windows = [[2, 3, 3], [5, 3, 3], [9, 0, 2], [9, 4, 2], [9, 8, 2]]
	_wing.add_child(yard)

	# What shows of the buildings behind, over the walls and the big tower's roof. Where one of them
	# carries on from a dressed face it stands a finger behind that face, not before it: a step toward
	# you would show its narrow end, as a line down the wall.
	var stone: Color = Shaft.Pieces.STONE
	var behind := east - 1.0 - Shaft.Pieces.WALL_FACE + 0.01  # the dressed face of the east side, and a little in
	_add_trim("SmallTowerFaceNorth", Vector3(east - thick, Shaft.STOREY + UPPER_HEIGHT, SMALL_TOWER.z - Shaft.CELLS - thick - 0.06),
			Vector3(SMALL_TOWER.x + Shaft.CELLS + thick, Shaft.HEIGHT + 0.1, SMALL_TOWER.z - Shaft.CELLS - thick), stone)
	_add_trim("NorthWingFace", Vector3(behind, 0.0, BIG_TOWER.z - ROOM_SIZE * 1.5 - thick),
			Vector3(east - thick, Shaft.STOREY + UPPER_HEIGHT + 0.1, BIG_TOWER.z - ROOM_SIZE / 2.0), stone)
	_add_trim("SmallTowerEnd", Vector3(behind, high, south), Vector3(east + thick, Shaft.HEIGHT + 0.1,
			SMALL_TOWER.z + Shaft.CELLS + thick + 0.06), stone)


## The reception hall: the ground floor of the big tower, where the wizard
## receives guests. You come in from the courtyard onto a gallery along its
## south wall, at the level of the ground; the hall itself lies a cell
## below it, down a flight of stairs. A spellbook, a ring and a tome wait
## down there, set out as a challenge.
##
## The hall lights: a plate inside the door, with a small gem, carved to
## give light to all the lamps it can see, which is every lamp in the hall:
## two on the north wall and one on each side wall. A plaque over the plate
## names the two runes.
##
## The door to the small tower is in the south wall, and a heavy box stands
## before it, on rails along the wall between two humps. It cannot be
## carried or walked out of the way. The one ring you find slides it up a
## hump, and it settles back. A gem is mounted on the east wall at the end
## of the gallery: tapped for the shove, with one hand on it and the other
## on the box, it sends the box over.
##
## The room is dressed by the hall, from the tower's pieces on a grid. Here
## are only what makes it solid, and the things a spell has to do with.
func _add_reception_hall() -> void:
	_wing = Node3D.new()
	_wing.name = "Hall"
	add_child(_wing)
	var clear := Color.TRANSPARENT
	var thick := WALL_THICKNESS / 2.0
	var half := ROOM_SIZE / 2.0
	var west := BIG_TOWER.x - half
	var east := BIG_TOWER.x + half
	var north := BIG_TOWER.z - half
	var south := BIG_TOWER.z + half
	var low := -PIT
	var high: float = Shaft.STOREY
	var jamb: float = Shaft.DOOR_WIDTH / 2.0
	var door_x := SMALL_TOWER.x + 1.0  # where the small tower's doorways are
	_add_block("Floor", Vector3(west - thick, low - WALL_THICKNESS, north - thick), Vector3(east + thick, low, south + thick), clear)
	_add_block("WallNorth", Vector3(west - thick, low, north - thick), Vector3(east + thick, high, north + thick), clear)
	_add_block("WallEast", Vector3(east - thick, low, north + thick), Vector3(east + thick, high, south + thick), clear)
	_add_block("WallWestNorth", Vector3(west - thick, low, north + thick), Vector3(west + thick, high, HALL_DOOR - jamb), clear)
	_add_block("WallWestSouth", Vector3(west - thick, low, HALL_DOOR + jamb), Vector3(west + thick, high, south + thick), clear)
	_add_block("WallWestSill", Vector3(west - thick, low, HALL_DOOR - jamb), Vector3(west + thick, 0.0, HALL_DOOR + jamb), clear)
	_add_block("WallWestLintel", Vector3(west - thick, Door.HEIGHT, HALL_DOOR - jamb), Vector3(west + thick, high, HALL_DOOR + jamb), clear)
	_add_block("WallSouthWest", Vector3(west + thick, low, south - thick), Vector3(door_x - jamb, high, south + thick), clear)
	_add_block("WallSouthEast", Vector3(door_x + jamb, low, south - thick), Vector3(east - thick, high, south + thick), clear)
	_add_block("WallSouthSill", Vector3(door_x - jamb, low, south - thick), Vector3(door_x + jamb, 0.0, south + thick), clear)
	_add_block("WallSouthLintel", Vector3(door_x - jamb, Door.HEIGHT, south - thick), Vector3(door_x + jamb, high, south + thick), clear)
	_add_block("Gallery", Vector3(west + thick, low, GALLERY), Vector3(east - thick, 0.0, south - thick), clear)
	var stairs := west + FACE + Hall.STAIR_WIDTH / 2.0
	_add_ramp("Stairs", Vector3(stairs, 0.0, GALLERY), Vector3(stairs, low, GALLERY - Hall.STEPS * Hall.STEP.x),
			Hall.STAIR_WIDTH, clear)

	var book_at := Vector3(-0.2, low, -3.2)
	var ring_at := Vector3(2.2, low, -3.2)
	var floor_middle := BIG_TOWER + Vector3(0.0, low, 0.0)
	var hall := Hall.new()
	hall.name = "Dressing"
	hall.position = floor_middle
	hall.stands = [book_at - floor_middle, ring_at - floor_middle]
	_wing.add_child(hall)

	# The hall lights: two on the north wall, either side of its windows, and one on each side wall, all in view of
	# the plate inside the door.
	var lamps: Array[Lamp] = []
	for spot: Array in [[Vector3(BIG_TOWER.x - 3.0, LAMP_HEIGHT, north + FACE), 0.0],
			[Vector3(BIG_TOWER.x + 3.0, LAMP_HEIGHT, north + FACE), 0.0],
			[Vector3(west + FACE, LAMP_HEIGHT, 1.0), PI / 2.0], [Vector3(east - FACE, LAMP_HEIGHT, 1.0), -PI / 2.0]]:
		var lamp := Lamp.new()
		lamp.name = "Lamp%d" % (lamps.size() + 1)
		lamp.position = spot[0]
		lamp.rotation.y = spot[1]
		_wing.add_child(lamp)
		lamps.append(lamp)
	var plate := Plate.new()
	plate.name = "LightPlate"
	plate.position = Vector3(west + FACE + 0.9, 0.0, HALL_DOOR)
	plate.spell = [Runes.GLOW, Runes.EVERY, Runes.mark(lamps[0])]
	plate.power = 2.0  # enough to light the lamps, and too little to help with the box
	_wing.add_child(plate)
	var plaque := Tablet.new()
	plaque.name = "Plaque"
	plaque.runes = [Runes.GLOW, Runes.EVERY]
	plaque.position = Vector3(plate.position.x, 1.3, south - FACE - Tablet.DEPTH / 2.0)
	plaque.rotation.y = PI  # on the south wall, facing into the hall
	_wing.add_child(plaque)

	# The heavy box before the door to the small tower, and the gem.
	var lane := south - FACE - 0.05 - CRATE.z / 2.0  # the middle of the strip along the wall that the box runs in
	var reach := CRATE.x / 2.0 + 0.05 + CHOCK.x / 2.0  # from the door to the top of each hump
	var crate := Cart.new()
	crate.name = "Crate"
	crate.position = Vector3(door_x, CRATE.y / 2.0, lane)
	crate.size = CRATE
	crate.mass = CRATE_MASS
	crate.color = WOOD_COLOR
	crate.humps = [door_x - reach, door_x + reach]
	crate.hump = Vector2(CHOCK.x, CHOCK.y)
	crate.ends = Vector2(-2.85 + CRATE.x / 2.0, east - FACE - CRATE.x / 2.0)
	_wing.add_child(crate)
	# The box draws its rails, its humps and its buffer: here they are made solid.
	for side: float in [-1.0, 1.0]:
		_add_hump("ChockWest" if side < 0.0 else "ChockEast", Vector3(door_x + side * reach, 0.0, lane), CHOCK, clear)
	_add_block("Stop", Vector3(-3.0, 0.0, lane - CRATE.z / 2.0), Vector3(-2.85, 0.5, south - FACE), clear)
	var gem := Gem.new()
	gem.name = "Gem"
	gem.power = 24.0
	gem.position = Vector3(east - FACE, 1.6, GALLERY + 1.1)
	gem.rotation.y = -PI / 2.0  # on the east wall, facing along the gallery
	_wing.add_child(gem)

	# What waits in the hall below.
	var book := Book.new()
	book.name = "Spellbook"
	book.position = book_at
	_wing.add_child(book)
	var tome := Tome.new()
	tome.name = "Tome"
	tome.position = Vector3(1.0, low, -3.4)
	_wing.add_child(tome)
	var ring := Ring.new()
	ring.name = "Ring8"
	ring.ring = 3
	ring.position = ring_at
	_wing.add_child(ring)
	for at: Vector3 in [book_at, ring_at]:
		_add_block("Stand", at + Vector3(-0.25, 0.0, -0.25), at + Vector3(0.25, 0.8, 0.25), clear)
	_shade(_wing)


## The floor above the reception hall, a storey up, where the pad's first
## landing is: the room of the lights and the heavy door. Three pillars
## stand down each side of it, with a brazier at the foot of each on the
## side of the room's middle. So between the two rows every brazier is in
## view, and only from the aisle behind a pillar is the one at its foot
## hidden. What its iron door opens is an empty room, as far as the castle
## goes for now.
##
## Both rooms are dressed from the tower's pieces on a grid. Here are only
## what makes them solid, and the things a spell has to do with.
func _add_brazier_floor() -> void:
	_wing = Node3D.new()
	_wing.name = "Braziers"
	_wing.position = BIG_TOWER + Vector3(0.0, Shaft.STOREY, 0.0)
	add_child(_wing)
	var clear := Color.TRANSPARENT
	var half := ROOM_SIZE / 2.0
	var thick := WALL_THICKNESS / 2.0
	var high := UPPER_HEIGHT
	for index in 2:  # the brazier room, and the room behind its iron door
		var room := Vector3(0.0, 0.0, -index * ROOM_SIZE)
		var label := "Room%d" % (index + 1)
		_add_block(label + "Floor", room + Vector3(-half - thick, -0.3, -half - thick), room + Vector3(half + thick, 0.0, half + thick), clear)
		_add_block(label + "Ceiling", room + Vector3(-half - thick, high, -half - thick), room + Vector3(half + thick, high + 0.3, half + thick), clear)
		for side: float in [-1.0, 1.0]:
			_add_block(label + ("WallWest" if side < 0.0 else "WallEast"), room + Vector3(side * half - thick, 0.0, -half),
					room + Vector3(side * half + thick, high, half), clear)
	_add_doorway_block("Entry", half, high)
	_add_doorway_block("Room1WallNorth", -half, high)
	_add_block("Room2WallNorth", Vector3(-half - thick, 0.0, -ROOM_SIZE - half - thick), Vector3(half + thick, high, -ROOM_SIZE - half + thick), clear)

	_room_count = 1  # what stands in the brazier room is named as the first room's
	var pillars: Array[Vector2] = []
	for side: float in [-1.0, 1.0]:
		for z: float in COLONNADE_BAYS:
			pillars.append(Vector2(side * COLONNADE, z))
	_add_braziers(Vector3.ZERO, high, clear, pillars, COLONNADE - 0.9, COLONNADE_BAYS)
	var door := Door.new()
	door.name = "Room1Door"
	door.opens = AWAY
	door.mass = 500.0
	door.position = Vector3(-Door.WIDTH / 2.0, 0.0, -half)
	_wing.add_child(door)

	var lit := Room.new()
	lit.name = "Dressing"
	lit.pillars = pillars
	lit.doorways = [["south", 2, 0], ["north", 2, 0]]
	lit.windows = []
	for side: String in ["west", "east"]:
		for cell: int in [1, 2, 3, 4]:  # two to each bay of the colonnade
			lit.windows.append([side, cell, 1, 3])
	_wing.add_child(lit)
	var beyond := Room.new()
	beyond.name = "DressingBeyond"
	beyond.position = Vector3(0.0, 0.0, -ROOM_SIZE)
	beyond.doorways = [["south", 2, 0]]
	beyond.windows = [["west", 2, 1, 3], ["west", 3, 1, 3], ["east", 2, 1, 3], ["east", 3, 1, 3]]
	_wing.add_child(beyond)
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.light_color = Color(1.0, 0.72, 0.4)
	lamp.light_energy = 1.6
	lamp.omni_range = 11.0
	lamp.position = Vector3(0.0, 4.0, -ROOM_SIZE)
	_wing.add_child(lamp)
	var sign := Label3D.new()
	sign.name = "Sign"
	sign.text = "The castle goes on from here.\nNothing past this room is built yet."
	sign.font_size = 64
	sign.pixel_size = 0.005
	sign.modulate = SIGN_COLOR
	sign.position = Vector3(0.0, 2.4, -ROOM_SIZE - half + FACE + 0.12)  # clear of the stones of the wall
	_wing.add_child(sign)
	_shade(_wing)


## Adds a wall across what is being built at [param z], invisible and
## [param high], with a doorway in the middle of it as wide and as high as
## the doorways of the tower's pieces.
func _add_doorway_block(label: String, z: float, high: float) -> void:
	var out := ROOM_SIZE / 2.0 + WALL_THICKNESS / 2.0
	var thick := WALL_THICKNESS / 2.0
	var jamb: float = Shaft.DOOR_WIDTH / 2.0
	_add_block(label + "Left", Vector3(-out, 0.0, z - thick), Vector3(-jamb, high, z + thick), Color.TRANSPARENT)
	_add_block(label + "Right", Vector3(jamb, 0.0, z - thick), Vector3(out, high, z + thick), Color.TRANSPARENT)
	_add_block(label + "Lintel", Vector3(-jamb, Door.HEIGHT, z - thick), Vector3(jamb, high, z + thick), Color.TRANSPARENT)


## Room 1: cast. A statue looks at the door and carries a two-rune spell,
## but it has no trigger line and no gem, so it does nothing by itself. The
## tablet by the door names cast and this, and one of those is on the
## statue too. `cast this` at the door fizzles; at the statue's inscription
## it sets the spell off, and the statue shoves the door open, with what
## your one finger gives: whoever casts a spell pays for it. Its chest faces
## the door, so its inscription is seen from where the tablet is read.
func _room_first_cast() -> void:
	var room := _add_room(0.0, AWAY)
	_add_statue_looking_at(_label() + "Statue", room + Vector3(-2.5, 0.0, -1.5),
			room + Vector3(0.0, 1.1, -ROOM_SIZE / 2.0), [Runes.PUSH, Runes.THIS], 3, false, false)
	_add_tablet(room + Vector3(2.2, 1.6, -5.72), [Runes.CAST, Runes.THIS])


## Room 2: a spell of your own. A statue by the entrance carries the same
## two runes, and under them a small carved line the first statue did not
## have: this one shoves you as you cross its gaze. The tablet names the
## rune not yet known; the door swings away, so the same spell opens it.
func _room_push() -> void:
	var room := _add_room(0.0, AWAY)
	_add_statue(_label() + "Statue", room + Vector3(-5.4, 0.0, 0.5), EAST, -8.0,
			[Runes.PUSH, Runes.THIS])
	_add_tablet(room + Vector3(2.2, 1.6, -5.72), [Runes.PUSH, Runes.THIS])
	_add_cube(room + Vector3(-2.5, 0.4, -2.5), 0.8, Color(0.2, 0.55, 0.85))
	_add_cube(room + Vector3(2.5, 0.3, -3.0), 0.6, Color(0.25, 0.75, 0.35))


## Room 3: the same shove, reversed. The statue's spell has one rune more
## in front and yanks you toward it. The tablet names that rune; the door
## swings toward you.
func _room_pull() -> void:
	var room := _add_room(0.0, TOWARD)
	_add_statue(_label() + "Statue", room + Vector3(-5.4, 0.0, 2.5), EAST, -8.0,
			[Runes.NEGATE, Runes.PUSH, Runes.THIS])
	_add_tablet(room + Vector3(2.2, 1.6, -5.72), [Runes.NEGATE])
	_add_cube(room + Vector3(3.0, 0.35, -1.0), 0.7, Color(0.85, 0.25, 0.2))


## Room 4: writing. A statue carries a long spell and stares at a blank
## plate. The first thing to leave its gaze makes it see the plate anew, and
## it writes `push this` there for all to see. The tablet names the two new
## runes; the written plate is the way up to the door.
func _room_inscribe() -> void:
	var room := _add_room(2.5, AWAY)
	# Close enough to the plate for inscribe to reach it.
	_add_statue(_label() + "Statue", room + Vector3(-3.4, 0.0, 0.0), EAST, -23.7,
			[Runes.INSCRIBE, Runes.THIS, Runes.QUOTE, Runes.PUSH, Runes.THIS])
	_add_plate(_label() + "Plate", room)
	_add_tablet(room + Vector3(2.5, 1.4, -1.97), [Runes.INSCRIBE, Runes.QUOTE])  # on the ledge face


## Room 5: writing it yourself. The same ledge and a blank plate, but no
## statue to write on it: the spell from the room before, copied as it was.
func _room_plate() -> void:
	var room := _add_room(2.5, TOWARD)
	_add_plate(_label() + "Plate", room)
	_add_cube(room + Vector3(-3.0, 0.3, 2.0), 0.6, Color(0.9, 0.75, 0.2))


## Room 6: a different holder. The door is up on a ledge beside a blank
## statue whose gaze comes down right in front of the ledge. Written with
## the reversed shove, it draws up whatever steps into that gaze: its `this`
## is what it sees. A shove toward it lifts only from close underneath, and
## its gaze lands nowhere else.
func _room_gaze() -> void:
	var room := _add_room(LOW_LEDGE, AWAY)
	_add_statue(_label() + "Statue", room + LEDGE_STATUE, SOUTH, -66.0, [])


## Room 7: strength. Two statues by the entrance carry the same two runes
## as the one in the second room and shove you as you cross their gaze, one
## after the other. They differ only in the gem on their heads: the first is
## tiny and only nudges you, the second is as big as every gem so far and
## sends you across the room. The door is stone, and one finger's worth only
## rattles it: the gem on that finger's ring is as small as the tiny one.
## With more fingers held out, it opens. Nothing explains the fingers but
## the line of keys on screen and the rings on your own hand.
##
## It comes before the rooms where a statue's spell is cast by hand: from
## there on, what such a spell does goes by the fingers of whoever casts it.
func _room_strength() -> void:
	var room := _add_room(0.0, AWAY, 30.0)
	_add_statue(_label() + "Small", room + Vector3(-5.4, 0.0, 2.2), EAST, -8.0, [Runes.PUSH, Runes.THIS],
			3, false, true, 1.0)
	_add_statue(_label() + "Big", room + Vector3(-5.4, 0.0, -0.8), EAST, -8.0, [Runes.PUSH, Runes.THIS])


## Room 8: cast again. The statue on the ledge stares at the sky, so
## nothing can step into its gaze, and its spell is carved in: the reversed
## shove and a rune not met yet. No tablet: `cast this` at its inscription,
## as in the first room, sets its spell off, and it draws you in as hard as
## the fingers you hold out. One finger's worth only tugs at you. With a
## mana for every ten kilograms of you, eight, it drags you across the room, and from
## underneath it brings you up. Its own gem has no part in that: it is for
## what the statue casts by itself.
func _room_cast() -> void:
	var room := _add_room(LOW_LEDGE, AWAY)
	_add_statue(_label() + "Statue", room + LEDGE_STATUE, SOUTH, 20.0,
			[Runes.NEGATE, Runes.PUSH, Runes.CASTER])


## Room 9: caster and origin. The same ledge, but the statue is blank and has
## no eye: it points at nothing. The tablet names the rune from the room
## before and its mirror image. Drawing the caster in brings you up; the
## origin does nothing, and neither does `this`, which on this statue is
## nothing at all.
##
## It used to stare at a cube on a shelf. Then, once whoever it had drawn up
## left its gaze, it saw the cube anew, and its trigger cast the spell again
## with the cube as the caster.
func _room_caster() -> void:
	var room := _add_room(LOW_LEDGE, AWAY)
	var statue := Statue.new()
	statue.name = _label() + "Statue"
	statue.position = room + LEDGE_STATUE
	statue.rotation.y = SOUTH
	statue.sighted = false
	_wing.add_child(statue)
	_add_tablet(room + Vector3(2.5, 1.15, -1.97), [Runes.CASTER, Runes.ORIGIN])  # on the ledge face


## Room 10: a longer spell. The statue by the entrance shoves you just as the
## one in the second room did, but with two more runes in front. Nothing explains them;
## the spell can be copied and works as written.
func _room_incantation() -> void:
	var room := _add_room(0.0, AWAY)
	_add_statue(_label() + "Statue", room + Vector3(-5.4, 0.0, 0.5), EAST, -8.0,
			[Runes.CAST, Runes.QUOTE, Runes.PUSH, Runes.THIS])


## Puzzle 1: two movers. A carved statue by the door draws in whatever it
## sees, but it looks out over the room, too high to step or jump into, and
## from that far its shove would not lift you anyway. A blank plate lies
## under its gaze: a launch from the plate and the statue's shove together
## reach the ledge.
func _puzzle_leg_up() -> void:
	var room := _add_room(HIGH_LEDGE, AWAY)
	_add_plate("Room1Plate", room + FAR_PLATE)
	_add_statue_looking_at("Room1Statue", room + HIGH_STATUE, room + FAR_PLATE + OVER_PLATE,
			DRAW_IN)


## Puzzle 2: first thing only. The same statue and a plate already carved to
## launch, but a cube on a pillar sits in the statue's gaze, so the launch
## goes nowhere. Move the cube.
func _puzzle_clear_the_view() -> void:
	var room := _add_room(HIGH_LEDGE, TOWARD)
	_add_plate("Room2Plate", room + FAR_PLATE, [Runes.PUSH, Runes.THIS])
	_add_static_box("Room2Pillar", Vector3(0.6, 5.3, 0.6), room + Vector3(-3.0, 2.65, -1.6),
			LEDGE_COLOR)
	_add_cube(room + Vector3(-3.0, 5.7, -1.6), 0.8, Color(0.85, 0.45, 0.2))
	# Its gem is a little bigger than the eight that shoves a person: its pull has to
	# carry whoever it catches over the pillar.
	_add_statue_looking_at("Room2Statue", room + HIGH_STATUE, room + FAR_PLATE + OVER_PLATE,
			DRAW_IN, 3, false, true, OVER_PILLARS)


## Puzzles 3 and 4: writing at a distance. A blank statue stands on a pier in
## front of the ledge, too high to write on, looking out over a plate carved
## to launch. Beside the pier a lower statue, the pen, looks up at it and is
## close enough to write on it.
##
## A statue that can be written on is a way up for anyone who knows the
## caster rune: written with a shove that draws the caster in and set off
## from beside it, the pen lifts you far enough to skip the writing at a
## distance. The pen used to stand in a cage for that reason. It no longer
## does: the caster rune is meant to be taught after these rooms, and rooms
## from before it is known are not proof against it.
##
## With [param pen_spell] the pen is carved with it and only needs setting
## off. Without, it is blank: the spell that writes on the upper statue has
## to be written on the pen first.
##
## If [param pen_looks_away] the pen faces the other way and stares at the
## sky, so its own `this` is never the upper statue. The spell written on
## it then has to name the upper statue by a mark, and whoever writes it
## has to point at two things in one spell: the pen, to write on it, and
## the upper statue, to be named.
func _puzzle_pen(pen_spell: Array, pen_looks_away := false) -> void:
	var room := _add_room(PEN_LEDGE, AWAY)
	var label := "Room%d" % _room_count
	var plate := Vector3(1.0, 0.0, 4.4)
	_add_plate(label + "Plate", room + plate, [Runes.PUSH, Runes.THIS])

	# The pier is wide enough to walk round the statue to the ledge.
	_add_static_box(label + "Pier", Vector3(2.4, PEN_LEDGE, 3.6),
			room + Vector3(1.6, PEN_LEDGE / 2.0, -0.2), LEDGE_COLOR)
	var upper := room + Vector3(1.0, PEN_LEDGE, -0.5)
	_add_statue_looking_at(label + "Upper", upper, room + plate + OVER_PLATE, [])

	# The pen, on a low step so that it is within reach of the upper
	# statue, looking almost straight up at that statue's near side. It
	# faces the pier, so it is written on its back, where its inscription
	# can be seen and aimed at from the open side of the room.
	var sockets := PEN_SPELL.size()
	# Turned away, its eye is on its far side from the pier: a higher step
	# keeps the upper statue within its reach.
	var step := 0.5 if pen_looks_away else 0.2
	var pen := room + Vector3(-0.3, step, -0.5)
	_add_static_box(label + "Step",
			Vector3(Statue.DEPTH, step, sockets * Statue.GLYPH_SIZE * 1.25 + 0.1),
			pen + Vector3(0.0, -step / 2.0, 0.0), LEDGE_COLOR)
	if pen_looks_away:
		# Its chest, and what is written on it, face the open side of the room.
		_add_statue(label + "Pen", pen, WEST, 60.0, pen_spell, sockets)
	else:
		_add_statue_looking_at(label + "Pen", pen, upper + Vector3(-0.725, 1.0, 0.0), pen_spell,
				sockets, true)


## Room 11: all. The plate launches and the statue on the ledge draws in
## what it sees, as in the first puzzles, but two cubes on pillars stand in
## its gaze. A statue on the floor carries a three-rune spell with a rune not
## met yet, and has no trigger line. Cast, it shoves every cube it can see:
## the two on the pillars and two more on low stands. The tablet names the
## rune. Each cube could be shoved one by one; the statue shows it done at
## once, with what your fingers give shared over all it shoves.
func _room_all() -> void:
	var room := _add_room(HIGH_LEDGE, AWAY)
	_add_plate(_label() + "Plate", room + FAR_PLATE, [Runes.PUSH, Runes.THIS])
	_add_statue_looking_at(_label() + "Statue", room + HIGH_STATUE, room + FAR_PLATE + OVER_PLATE,
			DRAW_IN, 3, false, true, OVER_PILLARS)  # as in the second puzzle: over the pillars
	var eye := HIGH_STATUE + Vector3(0.0, Statue.EYE_HEIGHT, Statue.DEPTH / 2.0)
	var falls := (eye.y - OVER_PLATE.y) / (FAR_PLATE.z - eye.z)  # how fast that gaze comes down
	var colors := [Color(0.85, 0.45, 0.2), Color(0.25, 0.6, 0.85)]
	var blockers: Array[Vector3] = []
	for i in 2:
		var z: float = [-1.6, 0.4][i]
		var top := eye.y - falls * (z - eye.z) - 0.5  # the cube on it sits across the gaze
		_add_static_box("%sPillar%d" % [_label(), i + 1], Vector3(0.6, top, 0.6),
				room + Vector3(-3.0, top / 2.0, z), LEDGE_COLOR)
		blockers.append(Vector3(-3.0, top + 0.4, z))
		_add_cube(room + blockers[i], 0.8, colors[i])
	# Two more on low stands, level with the floor statue's eye, so that its
	# shove sends them off sideways and is not spent against the floor.
	var stands := [Vector3(-1.6, 0.0, -0.8), Vector3(-1.4, 0.0, 1.0)]
	var edges := [0.7, 0.6]
	var stand_colors := [Color(0.85, 0.25, 0.2), Color(0.9, 0.75, 0.2)]
	for i in 2:
		_add_static_box("%sStand%d" % [_label(), i + 1], Vector3(0.6, 1.4, 0.6),
				room + stands[i] + Vector3(0.0, 0.7, 0.0), LEDGE_COLOR)
		_add_cube(room + stands[i] + Vector3(0.0, 1.4 + edges[i] / 2.0, 0.0), edges[i], stand_colors[i])
	_add_statue_looking_at(_label() + "Shover", room + Vector3(1.0, 0.0, 0.0), room + blockers[1],
			[Runes.PUSH, Runes.EVERY, Runes.THIS], 3, false, false)
	_add_tablet(room + Vector3(2.5, 1.15, -1.97), [Runes.EVERY])  # on the ledge face


## Room 12: two hands. The door has a bar across it. A shove at the door
## only rattles it, and a shove at the bar only makes the bar jump and drop
## back. The door opens when both are shoved in the same moment: one hand
## fixed on the bar, the other pointing at the door, and a spell that shoves
## this and that. One hand cannot do it, however often it shoves, and
## neither can all, because a bar and a door are not one kind of thing. The
## tablet names the rune for what the other hand points at; the line of
## keys on screen says how a hand is fixed.
func _room_hands() -> void:
	var room := _add_room(0.0, AWAY)
	var north := room.z - ROOM_SIZE / 2.0
	var bar := Bar.new()
	bar.name = _label() + "Bar"
	bar.position = Vector3(0.0, 1.1, north + WALL_THICKNESS / 2.0 + Bar.THICKNESS / 2.0 + 0.05)
	_wing.add_child(bar)
	_wing.get_node(_label() + "Door").bar = bar
	for side: float in [-1.0, 1.0]:
		# The brackets it rests in.
		_add_static_box(_label() + ("BracketWest" if side < 0.0 else "BracketEast"),
				Vector3(0.16, 0.2, 0.26), Vector3(side * (Bar.LENGTH / 2.0 - 0.1),
				1.1 - Bar.THICKNESS / 2.0 - 0.1, north + WALL_THICKNESS / 2.0 + 0.13), LEDGE_COLOR)
	_add_tablet(room + Vector3(2.4, 1.6, -5.72), [Runes.THAT])


## Room 13: unquote. A statue by the entrance shoves when you cross its
## gaze, but what it shoves is a red cube across the room: its spell holds a
## mark for that one cube. The tablet names the rune that leaves a mark.
##
## The way up is the plate between the rails, under the line the two statues
## look along. The one on the ledge draws in what it sees but has no trigger
## line. The blank one below can cast that statue's inscription for it, if
## the spell written on it names that inscription: write on this one, cast
## that one. Two things pointed at in one spell, so one hand has to be
## fixed on one of them while the other points at the other.
##
## To be reworked: the user found (2026-12-27) that this room can easily be
## got through without unquote.
func _room_unquote() -> void:
	var room := _room_two_statues(false)
	var cube := _add_cube(room + Vector3(3.0, 0.4, -0.5), 0.8, Color(0.85, 0.2, 0.2))
	_add_statue(_label() + "Marker", room + Vector3(5.4, 0.0, 4.5), WEST, -8.0,
			[Runes.PUSH, Runes.mark(cube)])
	_add_tablet(room + Vector3(2.5, 1.15, -1.97), [Runes.UNQUOTE])  # on the ledge face


## Room 14: the two orders. Two statues stand side by side, each under a
## tablet that spells what was written to make its spell. One was written
## with unquote first: its spell holds one mark for the two cubes that were
## there. The other with all first: its spell says all, of a marked cube.
## Cast as the room stands, both shove the same two cubes. A third cube sits
## by the entrance behind a low screen, where neither statue can see it.
## Carried out into the open and the statues cast again, the first still
## shoves only its two, and the second shoves all three: it looks for cubes
## each time it is cast. The difference shows only once something has
## changed since the spells were written, and here the player changes it.
##
## The way up is as in the room before, but the inscription to be cast is on
## the back of the statue on the ledge and cannot be pointed at. The blank
## statue can still cast all inscriptions like one that can be pointed at,
## looked for when it casts. With the other order the spell would hold what
## the writer saw, the blank statue's own inscription among it.
func _room_two_orders() -> void:
	# Cast all, on the blank statue, casts every inscription it sees: here
	# the two statues' with their five cubes as well as the plate's and the
	# ledge statue's. Its gem is big enough to give each of seven shoves the
	# eight that shoves a person.
	var room := _room_two_statues(true, 3, 56.0)
	var first := _add_cube(room + Vector3(1.9, 0.35, 2.4), 0.7, Color(0.25, 0.6, 0.85))
	var second := _add_cube(room + Vector3(3.2, 0.35, 2.9), 0.7, Color(0.85, 0.45, 0.2))
	# The cube that is not there yet, as far as the statues can tell: by the
	# entrance, behind a screen that hides it from both of them.
	_add_static_box(_label() + "Screen", Vector3(2.1, 1.6, 0.2), room + Vector3(4.65, 0.8, 4.2),
			LEDGE_COLOR)
	_add_cube(room + Vector3(4.8, 0.3, 5.1), 0.6, Color(0.3, 0.75, 0.35))
	var both: Array[Node3D] = [first, second]
	_add_statue(_label() + "Kept", room + Vector3(1.9, 0.0, -0.9), SOUTH, -20.0,
			[Runes.PUSH, Runes.mark_all(both)], 3, false, false)
	_add_statue(_label() + "Looked", room + Vector3(4.5, 0.0, -0.9), SOUTH, -20.0,
			[Runes.PUSH, Runes.EVERY, Runes.mark(first)], 3, false, false)
	# High on the ledge face, over each statue.
	_add_tablet(room + Vector3(1.9, 3.0, -1.97), [Runes.UNQUOTE, Runes.EVERY, Runes.THIS])
	_add_tablet(room + Vector3(4.5, 3.0, -1.97), [Runes.EVERY, Runes.UNQUOTE, Runes.THIS])


## Keep hold: a puzzle for two hands. The room of lesson 14, but the blank
## statue has two sockets: room for cast and one mark. The inscription that
## has to be cast is on the back of the statue on the ledge, and no mark
## can be made for what cannot be pointed at.
##
## A third statue, the keeper, stands against the far side wall under the
## ledge, facing the ledge wall. It has no trigger line and is carved to
## cast that hidden inscription. Its own inscription is on its chest, and
## can only be pointed at from the strip between it and the ledge: far out
## of reach, for inscribe, of the blank statue.
##
## So one hand is fixed on the keeper's inscription from behind it and has
## to stay on it all the way back to the blank statue, where the other hand
## points at that and the spell is said: write on this, cast that. The
## keeper's own body is not in the hand's way. A pillar close beside the
## keeper is: going round the keeper through the gap between them keeps
## the line, and the longer way, along under the ledge and then down the
## room, puts the pillar across it. The tablet names the other hand's rune.
func _puzzle_keep_hold() -> void:
	var room := _room_two_statues(true, 2)
	var hidden: Node3D = _wing.get_node(_label() + "Statue").get_node("Inscription")
	_add_statue(_label() + "Keeper", room + Vector3(5.2, 0.0, -0.6), 0.0, 0.0,
			[Runes.CAST, Runes.mark(hidden)], 2, false, false)
	_add_static_box(_label() + "Pillar", Vector3(0.6, 2.4, 0.6), room + Vector3(3.4, 1.2, -0.6),
			LEDGE_COLOR)
	_add_tablet(room + Vector3(-0.5, 1.15, -1.97), [Runes.THAT])  # on the ledge face


## Lob: a puzzle for the hand that carries. The plate on the floor launches,
## and a blank statue on the ledge looks out over it, as in the first
## puzzle: written to draw in what it sees, it would catch a launch. But it
## is too high to write on, and nothing else here can reach it.
##
## Beside it on the ledge lie four plates, each carved to write that very
## spell on the statue when something comes onto it. One of them shows: it
## lies at the very edge of the ledge, where its side, its gem and its glow
## can be seen from the floor and it can be read. Its top, and what is
## written there, cannot be pointed at from below, so it cannot be cast.
## A low parapet stands in front of the rest of the edge: with it, none of
## the four is in view from the top of a launch either, so all does not
## reach them. Something has to be put on one. A shove at a cube on the floor only sends it along the
## floor; but a cube carried in the other hand is `that`, and a shove at
## what you carry sends it out of your hand, the way you are looking.
## Looking up from a few steps back, it goes over the parapet and onto the
## plates.
func _puzzle_lob() -> void:
	var room := _add_room(HIGH_LEDGE, AWAY)
	_add_plate(_label() + "Plate", room + FAR_PLATE, [Runes.PUSH, Runes.THIS])
	_add_statue_looking_at(_label() + "Statue", room + HIGH_STATUE, room + FAR_PLATE + OVER_PLATE, [])
	var statue: Node3D = _wing.get_node(_label() + "Statue")
	var writes: Array = [Runes.INSCRIBE, Runes.mark(statue), Runes.QUOTE, Runes.NEGATE, Runes.PUSH,
			Runes.THIS]
	var number := 0
	for x: float in [-1.3, 0.3]:
		for z: float in [-2.8, -4.4]:  # the front pair flush with the edge of the ledge
			number += 1
			_add_plate("%sCatch%d" % [_label(), number], room + Vector3(x, HIGH_LEDGE, z), writes)
	# Low, and only across the part of the edge that the top of a launch
	# looks over; the plate east of it is left in view of the floor.
	_add_static_box(_label() + "Parapet", Vector3(2.1, 0.3, 0.12),
			room + Vector3(-1.05, HIGH_LEDGE + 0.15, -1.94), LEDGE_COLOR)
	_add_cube(room + Vector3(1.5, 0.35, 3.0), 0.7, Color(0.85, 0.45, 0.2))
	_add_cube(room + Vector3(2.6, 0.3, 2.2), 0.6, Color(0.25, 0.6, 0.85))


## Braziers: a puzzle for tap. The door is iron and far too heavy for any
## hand of rings: shoved, it only rattles. The room is roofed over and lit
## by six braziers along its side walls, each with a gem that keeps its
## flame going, and the spell that does it carved on its stand to be read.
## Their six gems together, tapped for one shove, are enough: tap all like
## this one, shove that. One hand points at a brazier, the other at the
## door. The lights go out as their gems are emptied, and come back.
##
## All takes only the braziers that can be seen, and pillars stand in the
## way. From the entrance one brazier is in view; from most of the floor
## three or four. One patch of floor, a little south-east of the middle of
## the room, has all six in view and the door as well. The pillars were
## placed by searching for a layout that leaves one such patch.
func _puzzle_braziers() -> void:
	var first := _wing.get_child_count()
	var room := _add_room(0.0, AWAY, 500.0)
	_add_braziers(room, WALL_HEIGHT, LEDGE_COLOR)
	_add_static_box(_label() + "Roof", Vector3(ROOM_SIZE, 0.1, ROOM_SIZE),
			room + Vector3(0.0, WALL_HEIGHT - 0.05, 0.0), LEDGE_COLOR)
	# The sun does not reach in here: what the braziers do not light is dim.
	for i in range(first, _wing.get_child_count()):
		for mesh: MeshInstance3D in _wing.get_child(i).find_children("*", "MeshInstance3D", true, false):
			mesh.layers = SHADED


## The six braziers of a brazier room, three down each side of it,
## [param out] from its middle and at each of [param along], with their
## fronts to the room. And its [param pillars], [param high] and drawn in
## [param color]. All are named as the room of the wing that was added last.
func _add_braziers(room: Vector3, high: float, color: Color, pillars := BRAZIER_PILLARS, out := 5.35,
		along: Array[float] = [-3.6, 0.0, 3.6]) -> void:
	var number := 0
	for side: float in [-1.0, 1.0]:
		for z: float in along:
			number += 1
			var brazier := Brazier.new()
			brazier.name = "%sBrazier%d" % [_label(), number]
			brazier.position = room + Vector3(side * out, 0.0, z)
			brazier.rotation.y = -side * PI / 2.0  # its front to the room
			_wing.add_child(brazier)
	for i in pillars.size():
		_add_static_box("%sPillar%d" % [_label(), i + 1], Vector3(0.8, high, 0.8),
				room + Vector3(pillars[i].x, high / 2.0, pillars[i].y), color)


## The lift: a chamber of the tower, and the end of the workshop wing. It is
## twelve metres high, with a gallery across its far side seven and a half
## metres up, and the way back to the hub is on that gallery. A plate in the
## middle of the floor is carved to shove what is on it and has no trigger
## line and no gem: cast while you stand on it, it lifts you by what your
## fingers hold out, and every ring you start with is not enough to reach
## the gallery. Four braziers stand round it. The plate's spell cast with
## the braziers' gems tapped for it has their mana too, and the lights go
## out as you rise: tap all like this one, cast that, with one hand on a
## brazier and the other on the plate's inscription at your feet. Two
## banners over the columns carry the two runes.
##
## The room is dressed by the chamber, from the tower's pieces on a grid.
## Here are only what makes it solid, and the things a spell has to do with.
func _puzzle_lift() -> void:
	var first := _wing.get_child_count()
	var index := _room_count
	_room_count += 1
	var room := Vector3(0.0, 0.0, -index * ROOM_SIZE)
	var half := ROOM_SIZE / 2.0
	var high: float = Chamber.HEIGHT
	var up: float = Chamber.GALLERY
	_add_static_box(_label() + "Floor", Vector3(ROOM_SIZE, WALL_THICKNESS, ROOM_SIZE),
			room + Vector3(0.0, -WALL_THICKNESS / 2.0, 0.0), Color.TRANSPARENT)
	_add_static_box(_label() + "Ceiling", Vector3(ROOM_SIZE, WALL_THICKNESS, ROOM_SIZE),
			room + Vector3(0.0, high + WALL_THICKNESS / 2.0, 0.0), Color.TRANSPARENT)
	for side: float in [-1.0, 1.0]:
		_add_static_box(_label() + ("WallWest" if side < 0.0 else "WallEast"), Vector3(WALL_THICKNESS, high, ROOM_SIZE),
				room + Vector3(side * half, high / 2.0, 0.0), Color.TRANSPARENT)
		# What carries the arcade over each column.
		_add_static_box(_label() + ("PierWest" if side < 0.0 else "PierEast"), Vector3(0.84, 3.0, 0.5),
				room + Vector3(side * Chamber.Pieces.PIER, up - 1.5, -2.0), Color.TRANSPARENT)
	_add_static_box(_label() + "WallNorth", Vector3(ROOM_SIZE, high, WALL_THICKNESS),
			room + Vector3(0.0, high / 2.0, -half), Color.TRANSPARENT)
	# The room before has the wall between them, as high as its own walls go.
	_add_static_box(_label() + "WallSouth", Vector3(ROOM_SIZE, high - WALL_HEIGHT, WALL_THICKNESS),
			room + Vector3(0.0, (high + WALL_HEIGHT) / 2.0, half), Color.TRANSPARENT)
	_add_static_box(_label() + "Gallery", Vector3(ROOM_SIZE, 0.5, 4.25),
			room + Vector3(0.0, up - 0.25, -half + 4.25 / 2.0), Color.TRANSPARENT)

	var plate_at := Vector3(0.0, 0.0, 0.6)
	var chamber := Chamber.new()
	chamber.name = _label() + "Chamber"
	chamber.position = room
	chamber.plate_at = plate_at
	_wing.add_child(chamber)

	var plate := Plate.new()
	plate.name = _label() + "Plate"
	plate.position = room + plate_at
	plate.spell = [Runes.PUSH, Runes.THIS]
	plate.armed = false
	plate.gem = false
	_wing.add_child(plate)
	var number := 0
	for at: Vector3 in [Vector3(-4.0, 0.0, -0.6), Vector3(4.0, 0.0, -0.6), Vector3(-4.0, 0.0, 2.4), Vector3(4.0, 0.0, 2.4)]:
		number += 1
		var brazier := Brazier.new()
		brazier.name = "%sBrazier%d" % [_label(), number]
		brazier.position = room + at
		brazier.rotation.y = atan2(plate_at.x - at.x, plate_at.z - at.z)  # its front to the plate
		brazier.power = 5.0
		brazier.shadows = true
		_wing.add_child(brazier)

	var gate := Gate.new()
	gate.name = _label() + "Gate"
	gate.title = "Hub"
	gate.position = room + Vector3(0.0, up, -half + WALL_THICKNESS / 2.0 + Gate.POST / 2.0)
	gate.leads_to = _wing.to_global(Vector3(0.0, 1.0, ROOM_SIZE / 2.0 + 2.5))
	gate.facing = _wing.rotation.y + PI
	_wing.add_child(gate)
	for i in range(first, _wing.get_child_count()):
		for mesh: MeshInstance3D in _wing.get_child(i).find_children("*", "MeshInstance3D", true, false):
			mesh.layers = SHADED


## The small tower: a trial of the wizard's lift. A gate in the hub leads to
## its ground floor. In the middle of every floor is the shaft, and at the
## bottom of the shaft a pad carved to shove what is on it, with no trigger
## line and no gem. Cast while you stand on it, it lifts you about four
## tenths of a metre for each mana your fingers hold out: cast this.
##
## The four storeys above the ground open out of the shaft on a side each:
## north at three metres, east at six, south at nine, west at twelve.
## Holding toward a side as you rise takes you out at that side's doorway,
## if you rise that far, or to within a hand's breadth of its sill: you
## scramble over the last of it. The green ring alone reaches the first,
## and the four you start with reach the second. A fifth lies there, round
## the far side of the shaft, of sixteen, for the other hand's index
## finger, and with it the two above are in reach.
##
## In the castle it stands at [param at] against the big tower's south
## side, and has no gates. There are doorways through its north wall
## instead, a metre east of the middle: one at the ground, from the
## reception hall, and one a storey up, onto the floor above the hall.
func _add_tower(at: Vector3, in_castle: bool) -> void:
	_wing = Node3D.new()
	_wing.name = "SmallTower" if in_castle else "Tower"
	_wing.position = at
	add_child(_wing)
	var half := Shaft.CELLS * 1.0
	var high: float = Shaft.HEIGHT
	var clear := Color.TRANSPARENT
	_add_static_box("Floor", Vector3(half * 2.0, WALL_THICKNESS, half * 2.0), Vector3(0.0, -WALL_THICKNESS / 2.0, 0.0), clear)
	_add_static_box("Ceiling", Vector3(half * 2.0, WALL_THICKNESS, half * 2.0), Vector3(0.0, high + WALL_THICKNESS / 2.0, 0.0), clear)
	for side: float in [-1.0, 1.0]:
		_add_static_box("WallWest" if side < 0.0 else "WallEast", Vector3(WALL_THICKNESS, high, half * 2.0),
				Vector3(side * half, high / 2.0, 0.0), clear)
		if in_castle and side < 0.0:
			continue  # the north wall has doorways in it: see below
		_add_static_box("WallNorth" if side < 0.0 else "WallSouth", Vector3(half * 2.0, high, WALL_THICKNESS),
				Vector3(0.0, high / 2.0, side * half), clear)
	if in_castle:
		var thick := WALL_THICKNESS / 2.0
		var jamb: float = Shaft.DOOR_WIDTH / 2.0
		_add_block("WallNorthWest", Vector3(-half, 0.0, -half - thick), Vector3(1.0 - jamb, high, -half + thick), clear)
		_add_block("WallNorthEast", Vector3(1.0 + jamb, 0.0, -half - thick), Vector3(half, high, -half + thick), clear)
		_add_block("WallNorthBetween", Vector3(1.0 - jamb, Shaft.DOOR_HEIGHT, -half - thick),
				Vector3(1.0 + jamb, Shaft.STOREY, -half + thick), clear)
		_add_block("WallNorthOver", Vector3(1.0 - jamb, Shaft.STOREY + Shaft.DOOR_HEIGHT, -half - thick),
				Vector3(1.0 + jamb, high, -half + thick), clear)
	# The upper floors, each with the shaft's hole in the middle of it.
	for storey in range(1, Shaft.STOREYS):
		var top: float = storey * Shaft.STOREY
		for side: float in [-1.0, 1.0]:
			_add_static_box("Floor%d%s" % [storey, "North" if side < 0.0 else "South"], Vector3(half * 2.0, 0.3, half - 1.0),
					Vector3(0.0, top - 0.15, side * (half + 1.0) / 2.0), clear)
			_add_static_box("Floor%d%s" % [storey, "West" if side < 0.0 else "East"], Vector3(half - 1.0, 0.3, 2.0),
					Vector3(side * (half + 1.0) / 2.0, top - 0.15, 0.0), clear)
	# The walls of the shaft: solid but for one doorway on each storey.
	for side: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]:
		var from := 0.0
		for storey in Shaft.STOREYS:
			if Shaft.DOORS[storey] != side:
				continue
			var sill: float = storey * Shaft.STOREY
			_add_shaft_wall(side, from, sill, -1.15, 1.15)
			for flank: float in [-1.0, 1.0]:
				_add_shaft_wall(side, sill, sill + Shaft.DOOR_HEIGHT, minf(flank * Shaft.DOOR_WIDTH / 2.0, flank * 1.15),
						maxf(flank * Shaft.DOOR_WIDTH / 2.0, flank * 1.15))
			from = sill + Shaft.DOOR_HEIGHT
		_add_shaft_wall(side, from, high, -1.15, 1.15)

	var shaft := Shaft.new()
	shaft.name = "Dressing"
	if in_castle:
		shaft.north_doors = [0, 1]
	_wing.add_child(shaft)

	var pad := Plate.new()
	pad.name = "Pad"
	pad.spell = [Runes.PUSH, Runes.THIS]
	pad.armed = false
	pad.gem = false
	_wing.add_child(pad)

	var ring := Ring.new()
	ring.name = "Ring16"
	ring.ring = 4
	ring.position = Shaft.RING_AT
	if not in_castle:
		ring.fill_time = Rings.QUICK  # in the rooms it is a quick one: enough to hold yourself up in the air with
	_wing.add_child(ring)
	_add_static_box("RingStandBody", Vector3(0.5, 0.8, 0.5), Shaft.RING_AT + Vector3(0.0, 0.4, 0.0), clear)

	if in_castle:
		# The side entrance from outside the castle: shut, and it stays shut.
		_add_block("OuterDoor", Vector3(half - 0.34, 0.0, 1.4), Vector3(half - 0.26, Door.HEIGHT, 2.6), WOOD_COLOR)
		_shade(_wing)
		return

	# Out again: a gate on the ground floor and one at the top.
	var back := HUB + Vector3(-3.9, 1.0, -3.2)
	for spot: Array in [["GateOut", Vector3(0.0, 0.0, half - WALL_THICKNESS / 2.0 - Gate.POST / 2.0), PI],
			["GateTop", Vector3(0.0, (Shaft.STOREYS - 1) * Shaft.STOREY, -half + WALL_THICKNESS / 2.0 + Gate.POST / 2.0), 0.0]]:
		var gate := Gate.new()
		gate.name = spot[0]
		gate.title = "Hub"
		gate.position = spot[1]
		gate.rotation.y = spot[2]
		gate.leads_to = back
		gate.facing = PI
		_wing.add_child(gate)
	for mesh: MeshInstance3D in _wing.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = SHADED

	# And in: a gate in the hub, on the other side of the lessons' entrance
	# from the one to the later lessons.
	var way_in := Gate.new()
	way_in.name = "TowerGate"
	way_in.title = "Tower"
	way_in.position = Vector3(-3.9, 0.0, -ROOM_SIZE / 2.0 + WALL_THICKNESS / 2.0 + Gate.POST / 2.0)
	way_in.leads_to = TOWER + Vector3(0.0, 1.0, 3.2)
	way_in.facing = 0.0
	get_node("Hub").add_child(way_in)


## Adds a stretch of one wall of the tower's shaft: on [param side] of it,
## from [param low] to [param high], and from [param from] to [param to]
## along the wall.
func _add_shaft_wall(side: Vector2i, low: float, high: float, from: float, to: float) -> void:
	if high - low < 0.01:
		return
	var size := Vector3(to - from, high - low, 0.3)
	var at := Vector3((from + to) / 2.0, (low + high) / 2.0, float(side.y))
	if side.x != 0:
		size = Vector3(0.3, high - low, to - from)
		at = Vector3(float(side.x), (low + high) / 2.0, (from + to) / 2.0)
	_add_static_box("Shaft", size, at, Color.TRANSPARENT)


## Puts every mesh that is not in a shaded room on the layer the sun
## lights. It is done this way round because a grid map cannot be taken
## off a layer: what a grid map draws stays where the sun does not look.
func _let_daylight_in() -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if mesh.layers == 1:
			mesh.layers = 1 | DAYLIT


## All, as a puzzle on its own: the room of lesson 14 without its two
## statues and tablets.
func _puzzle_all() -> void:
	_room_two_statues(true, 3, 16.0)


## A room two lessons and a puzzle share. The plate launches, and the statue
## on the ledge is carved to draw in what it sees; but it has no trigger
## line, so it does nothing unless its inscription is cast. A blank statue
## stands against the near wall.
##
## The two statues look straight at each other, over the plate. Whatever
## crosses that line is seen by both in the same moment, so when the blank
## one casts, the one on the ledge already has what to draw in. The blank
## statue's beam shows the line. Low rails beside the plate bring whoever
## steps on it in under the line, from the open end.
##
## The blank statue stands on a pedestal, with the plate close in front of
## it. Its eye is then about level with whoever crosses the line, so a
## shove of its own goes level and not up: whatever is written on it, it
## cannot throw anyone onto the ledge itself. It is still low enough to be
## written on from the floor beside it.
##
## If [param hidden], the inscription of the statue on the ledge is on its
## back, where nobody on the floor can point at it. The blank statue can
## see that statue all the same, and so can cast every inscription like its
## own that it sees: what cannot be pointed at can still be one of all. The
## blank statue has [param sockets] sockets; with two there is no room for
## that spell, only for cast and one mark. Its gem holds [param power]:
## what it casts is paid for out of that, and where it casts two
## inscriptions at once, the plate's and the ledge statue's, each gets half.
func _room_two_statues(hidden: bool, sockets := 3, power := Statue.Reserve.PERSON) -> Vector3:
	var room := _add_room(HIGH_LEDGE, AWAY)
	var plate := Vector3(-3.0, 0.0, 3.9)  # close under the blank statue, where the line is lowest
	_add_plate(_label() + "Plate", room + plate, [Runes.PUSH, Runes.THIS])
	var pedestal := 1.4  # lower, its shove starts to lift; higher, the line is out of a launch's reach
	var low := room + Vector3(-3.0, pedestal, 5.3)  # its back to the near wall, facing the ledge
	_add_static_box(_label() + "Pedestal", Vector3(1.6, pedestal, 0.9),
			room + Vector3(-3.0, pedestal / 2.0, 5.3), LEDGE_COLOR)
	var high := room + HIGH_STATUE
	var low_eye := low + Vector3(0.0, Statue.EYE_HEIGHT, -Statue.DEPTH / 2.0)
	var high_eye := high + Vector3(0.0, Statue.EYE_HEIGHT, Statue.DEPTH / 2.0)
	_add_statue_looking_at(_label() + "Statue", high, low_eye, DRAW_IN, 3, hidden, false)
	_add_statue_looking_at(_label() + "Catch", low, high_eye, [], sockets, false, true, power)
	for side: float in [-1.0, 1.0]:
		_add_static_box(_label() + ("RailWest" if side < 0.0 else "RailEast"), Vector3(0.1, 1.2, 2.6),
				room + plate + Vector3(side * 0.75, 0.6, -0.4), LEDGE_COLOR)
	return room


## Adds a gate in the hub, beside the entrance of the wing being built, that
## leads into the room of that wing built next.
func _add_hub_gate(title: String) -> void:
	var gate := Gate.new()
	gate.name = _wing.name + "Gate"
	gate.title = title
	# Far enough along the wall for its title to stand clear of the wing's.
	gate.position = Vector3(3.9, 0.0, -ROOM_SIZE / 2.0 + WALL_THICKNESS / 2.0 + Gate.POST / 2.0)
	gate.leads_to = _wing.to_global(Vector3(0.0, 1.0, -_room_count * ROOM_SIZE + 4.5))
	gate.facing = _wing.rotation.y
	get_node("Hub").add_child(gate)


## Adds a gate by the entrance of the room built last that leads into the
## room built next, for wings where rooms are tried out, not earned.
func _add_skip() -> void:
	var room := Vector3(0.0, 0.0, -(_room_count - 1) * ROOM_SIZE)
	var gate := Gate.new()
	gate.name = _label() + "Skip"
	gate.title = "Next"
	gate.position = room + Vector3(ROOM_SIZE / 2.0 - WALL_THICKNESS / 2.0 - Gate.POST / 2.0, 0.0, 4.6)
	gate.rotation.y = -PI / 2.0  # against the east wall, facing into the room
	gate.leads_to = _wing.to_global(room + Vector3(0.0, 1.0, -ROOM_SIZE + 4.5))
	gate.facing = _wing.rotation.y
	_wing.add_child(gate)


## The arm. The plate launches and the statue on the ledge is carved to draw
## in what it indicates, as in the first two puzzles; but this statue
## indicates with an arm, and its arm points along the ledge at nothing.
## The arm can be pointed at from the floor and shoved round: a pull swings
## it toward whoever pulls. Pointing out over the plate, it catches a launch.
func _puzzle_arm() -> void:
	var room := _add_room(HIGH_LEDGE, AWAY)
	_add_plate(_label() + "Plate", room + FAR_PLATE, [Runes.PUSH, Runes.THIS])
	var at := room + HIGH_STATUE
	var over := room + FAR_PLATE + OVER_PLATE
	var pivot := at + Vector3.UP * (Statue.HEIGHT + 0.12)  # where the statue puts its arm
	var statue := Statue.new()
	statue.name = _label() + "Statue"
	statue.position = at
	statue.rotation.y = atan2(-(over.x - at.x), -(over.z - at.z))  # facing the plate
	statue.arm = true
	# Tipped so that, turned to face the plate, it points where a launch passes.
	statue.gaze_pitch = atan2(over.y - pivot.y, Vector2(over.x - pivot.x, over.z - pivot.z).length())
	statue.arm_yaw = PI / 2.0  # a quarter turn off, along the ledge
	statue.spell = DRAW_IN
	statue.sockets = DRAW_IN.size()
	_wing.add_child(statue)


## What the things in the room built last are named after.
func _label() -> String:
	return "Room%d" % _room_count


## The last room of a wing: nothing in it but a gate in the far wall that
## leads back to the hub, just inside the wing's entrance and looking into
## the hub, so the other wing is a few steps away.
func _room_end() -> void:
	var room := _add_room(0.0, 0)
	var gate := Gate.new()
	gate.name = _label() + "Gate"
	gate.title = "Hub"
	gate.position = room + Vector3(0.0, 0.0, -ROOM_SIZE / 2.0 + WALL_THICKNESS / 2.0 + Gate.POST / 2.0)
	gate.leads_to = _wing.to_global(Vector3(0.0, 1.0, ROOM_SIZE / 2.0 + 2.5))
	gate.facing = _wing.rotation.y + PI
	_wing.add_child(gate)


## The hub: a room with an orrery in the middle, turning by a spell far
## beyond the first lessons. Its four walls are the entrances of the wings.
func _add_hub() -> void:
	var half := ROOM_SIZE / 2.0
	_wing = Node3D.new()
	_wing.name = "Hub"
	_wing.position = HUB
	add_child(_wing)
	_add_static_box("Floor", Vector3(ROOM_SIZE, WALL_THICKNESS, ROOM_SIZE),
			Vector3(0.0, -WALL_THICKNESS / 2.0, 0.0), FLOOR_COLOR)
	_add_static_box("Ceiling", Vector3(ROOM_SIZE, WALL_THICKNESS, ROOM_SIZE),
			Vector3(0.0, WALL_HEIGHT + WALL_THICKNESS / 2.0, 0.0), Color.TRANSPARENT)

	var orrery := Orrery.new()
	orrery.name = "Orrery"
	_wing.add_child(orrery)  # its tablet faces south, toward where the player starts


## Starts a new wing: a row of rooms whose first room is centred on
## [param first_room], running the way [param yaw] turns north. The wall
## behind that room gets an open doorway with the wing's name over it.
func _start_wing(wing_name: String, first_room: Vector3, yaw: float) -> void:
	_wing = Node3D.new()
	_wing.name = wing_name
	_wing.position = first_room
	_wing.rotation.y = yaw
	add_child(_wing)
	_room_count = 0

	var south := ROOM_SIZE / 2.0
	_add_doorway_wall("Entry", south, 0.0)
	var title := Label3D.new()
	title.text = wing_name
	title.font_size = 96
	title.pixel_size = 0.005
	title.outline_size = 0
	title.modulate = SIGN_COLOR
	title.position = Vector3(0.0, Door.HEIGHT + 0.6, south + WALL_THICKNESS / 2.0 + 0.01)
	_wing.add_child(title)


## Adds a wall across the wing at [param z] with a doorway in the middle,
## its threshold [param sill_height] above the floor.
func _add_doorway_wall(label: String, z: float, sill_height: float) -> void:
	var side := (ROOM_SIZE - DOORWAY_WIDTH) / 2.0
	var side_x := DOORWAY_WIDTH / 2.0 + side / 2.0
	var top := sill_height + Door.HEIGHT
	_add_static_box(label + "Left", Vector3(side, WALL_HEIGHT, WALL_THICKNESS),
			Vector3(-side_x, WALL_HEIGHT / 2.0, z), WALL_COLOR)
	_add_static_box(label + "Right", Vector3(side, WALL_HEIGHT, WALL_THICKNESS),
			Vector3(side_x, WALL_HEIGHT / 2.0, z), WALL_COLOR)
	_add_static_box(label + "Lintel", Vector3(DOORWAY_WIDTH, WALL_HEIGHT - top, WALL_THICKNESS),
			Vector3(0.0, (WALL_HEIGHT + top) / 2.0, z), WALL_COLOR)
	if sill_height > 0.0:
		_add_static_box(label + "Sill", Vector3(DOORWAY_WIDTH, sill_height, WALL_THICKNESS),
				Vector3(0.0, sill_height / 2.0, z), LEDGE_COLOR)


## Adds the shell of the next room of the wing and returns its centre at
## floor level. The north wall gets a doorway with a door on a ledge of
## [param ledge_height] (0 for none); pass 0 for [param door_opens] for a
## solid wall instead. A door with a [param door_mass] over ten kilograms is a heavy
## one, of stone.
func _add_room(ledge_height: float, door_opens: int, door_mass := Door.WOOD_MASS) -> Vector3:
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

	_add_doorway_wall(label + "WallNorth", north, ledge_height)
	var door := Door.new()
	door.name = label + "Door"
	door.opens = door_opens
	door.mass = door_mass
	door.position = Vector3(-Door.WIDTH / 2.0, ledge_height, north)
	_wing.add_child(door)
	return room


func _add_lighting() -> void:
	# A warm sun that throws hard shadows, under a sky that goes from teal overhead to cream at the
	# horizon, and blue in the shade. No haze, and nothing mirrored: every surface is flat colour.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 35.0, 0.0)
	sun.name = "Sun"
	sun.light_cull_mask = DAYLIT
	sun.light_color = Color(1.0, 0.86, 0.66)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)

	var flat := ProceduralSkyMaterial.new()
	flat.sky_top_color = Color(0.1, 0.5, 0.62)
	flat.sky_horizon_color = Color(0.99, 0.87, 0.64)
	flat.sky_curve = 0.3
	flat.ground_horizon_color = Color(0.99, 0.87, 0.64)
	flat.ground_bottom_color = Color(0.99, 0.87, 0.64)
	flat.sun_angle_max = 0.0  # no disc
	flat.use_debanding = true
	var sky := Sky.new()
	sky.sky_material = flat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.42, 0.66)
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)


## Finishes the look of a world that has been built, for whoever walks in
## it: the lines of ink before their eye, and shadows from every light.
func _ink(player: Player) -> void:
	_add_ink_lines(player.camera)
	# Light that stops at an edge shows wherever it gets to: every lamp and fire throws shadows, so that
	# none lights the room beyond its wall.
	for light: OmniLight3D in find_children("*", "OmniLight3D", true, false):
		light.shadow_enabled = true
	get_viewport().positional_shadow_atlas_size = 4096
	# A line of ink is either on a dot of the picture or not, so it is a staircase. The finished picture
	# is gone over once more, and its staircases are softened.
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA
	# What never keeps still throws no shadow: your own arms, and whatever turns, hovers or flies where it
	# is. Every light near such a thing would have to draw its shadows anew each moment, and that is slow.
	var restless: Array[Node] = [player]
	for thing in find_children("*", "Node3D", true, false):
		if thing is Book or thing is Ring or thing is Bird or thing is Mote:
			restless.append(thing)
	for thing in restless:
		for mesh: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The lines of ink: drawn over all you see, wherever one thing ends in
## front of another, wherever a surface turns a corner, and round every
## shape that is marked as drawn: see Sculpt.drawn. It is a sheet before the
## eye that looks at how far away each dot of the picture is, which way it
## faces and which shape it is part of, and inks the dots where that jumps.
func _add_ink_lines(camera: Camera3D) -> void:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D facing_texture : hint_normal_roughness_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.07, 0.06, 0.14);
uniform float width = 0.7;  // of a line, for a picture 648 dots high

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	// A line is a whole number of dots wide, and never less than one: so it is as heavy in a small
	// picture as it ever was, and lighter in a big one than it would be if it grew with the picture.
	vec2 dot_size = max(1.0, round(width * VIEWPORT_SIZE.y / 648.0)) / VIEWPORT_SIZE;
	vec2 across = vec2(dot_size.x, 0.0);
	vec2 down = vec2(0.0, dot_size.y);
	// How near, as the picture keeps it: along any flat surface this changes evenly from dot to dot,
	// so what it does not do evenly is an edge.
	float here = texture(depth_texture, SCREEN_UV).r;
	float left = texture(depth_texture, SCREEN_UV - across).r;
	float right = texture(depth_texture, SCREEN_UV + across).r;
	float above = texture(depth_texture, SCREEN_UV - down).r;
	float below = texture(depth_texture, SCREEN_UV + down).r;
	float nearest = max(here, max(max(left, right), max(above, below)));
	float jump = (abs(left + right - 2.0 * here) + abs(above + below - 2.0 * here)) / max(nearest, 0.0000001);
	float edge = smoothstep(0.1, 0.16, jump);
	// Which way facing: a corner is where that turns.
	// The dots on either side of this one are compared, one step off and two, and there is a line only
	// if both pairs differ: so the thin side of a block, seen in a joint, draws none. A corner is where
	// the two sides face different ways, and the edge of a drawn shape where they are different shapes.
	if (min(min(left, right), min(above, below)) > 0.0) {
		vec4 a1 = texture(facing_texture, SCREEN_UV - across);
		vec4 b1 = texture(facing_texture, SCREEN_UV + across);
		vec4 a2 = texture(facing_texture, SCREEN_UV - 2.0 * across);
		vec4 b2 = texture(facing_texture, SCREEN_UV + 2.0 * across);
		vec4 c1 = texture(facing_texture, SCREEN_UV - down);
		vec4 d1 = texture(facing_texture, SCREEN_UV + down);
		vec4 c2 = texture(facing_texture, SCREEN_UV - 2.0 * down);
		vec4 d2 = texture(facing_texture, SCREEN_UV + 2.0 * down);
		float turn = max(min(length(a1.xyz - b1.xyz), length(a2.xyz - b2.xyz)),
				min(length(c1.xyz - d1.xyz), length(c2.xyz - d2.xyz)));
		edge = max(edge, smoothstep(0.25, 0.45, turn));
		float shape = max(min(abs(a1.a - b1.a), abs(a2.a - b2.a)), min(abs(c1.a - d1.a), abs(c2.a - d2.a)));
		edge = max(edge, smoothstep(0.02, 0.04, shape));
	}
	// Far off, the lines thin out to nothing.
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, nearest, 1.0);
	float away = -seen.z / seen.w;
	edge *= 1.0 - smoothstep(35.0, 90.0, away);
	if (nearest <= 0.0) {
		edge = 0.0;
	}
	ALBEDO = ink;
	ALPHA = edge;
}
"""
	var drawn := ShaderMaterial.new()
	drawn.shader = shader
	drawn.render_priority = 100
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	var lines := MeshInstance3D.new()
	lines.name = "InkLines"
	lines.mesh = sheet
	lines.material_override = drawn
	lines.extra_cull_margin = 16384.0
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	camera.add_child(lines)


## Adds an immovable block to what is being built, from one corner to the
## opposite one.
func _add_block(node_name: String, from: Vector3, to: Vector3, color: Color) -> void:
	_add_static_box(node_name, (to - from).abs(), (from + to) / 2.0, color)


## Adds a slope to what is being built: a slab [param width] wide whose top
## runs from the middle of its upper edge, [param top], down to the middle
## of its lower edge, [param bottom].
func _add_ramp(node_name: String, top: Vector3, bottom: Vector3, width: float, color: Color) -> void:
	var thick := 0.3
	var along := (top - bottom).normalized()
	var across := Vector3.UP.cross(along).normalized()
	var out := along.cross(across)
	var body := StaticBody3D.new()
	body.name = node_name
	body.basis = Basis(across, out, along)
	body.position = (top + bottom) / 2.0 - out * thick / 2.0
	_attach_box(body, Vector3(width, thick, top.distance_to(bottom)), color)
	_wing.add_child(body)


## Adds a hump to what is being built: a ridge across [param size].z that
## rises to [param size].y in the middle of [param size].x and falls again.
## [param at] is the middle of its foot. A fully transparent colour makes
## it solid and unseen.
func _add_hump(node_name: String, at: Vector3, size: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = at + Vector3(0.0, size.y / 2.0, 0.0)
	var half := size / 2.0
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([
			Vector3(-half.x, -half.y, -half.z), Vector3(half.x, -half.y, -half.z), Vector3(0.0, half.y, -half.z),
			Vector3(-half.x, -half.y, half.z), Vector3(half.x, -half.y, half.z), Vector3(0.0, half.y, half.z)])
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	if color.a > 0.0:
		var prism := PrismMesh.new()
		prism.size = size
		var material := Flat.new()
		material.albedo_color = color
		var mesh := MeshInstance3D.new()
		mesh.name = "Mesh"
		mesh.mesh = prism
		mesh.material_override = material
		body.add_child(mesh)
	_wing.add_child(body)


## Adds something to look at that is not solid: a box with no collider.
func _add_trim(node_name: String, from: Vector3, to: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = (to - from).abs()
	var material := Flat.new()
	material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.name = node_name
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = (from + to) / 2.0
	_wing.add_child(mesh)


## Takes everything a wing has drawn so far out of the sun: it is lit only
## by what is near it.
func _shade(wing: Node3D) -> void:
	for mesh: MeshInstance3D in wing.find_children("*", "MeshInstance3D", true, false):
		mesh.layers = SHADED


## Adds an immovable box to what is being built. A fully transparent colour makes it an invisible wall.
func _add_static_box(node_name: String, size: Vector3, pos: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = pos
	_attach_box(body, size, color)
	_wing.add_child(body)


## Adds a cube. It weighs 20, 30 or 50 kilograms by its size, unless
## [param mass] says otherwise.
func _add_cube(pos: Vector3, edge: float, color: Color, mass := 0.0) -> Pickable:
	var cube := Pickable.new()
	cube.position = pos
	cube.mass = mass if mass > 0.0 else roundf(edge * edge * edge * 10.0) * 10.0
	cube.color = color
	_attach_box(cube, Vector3.ONE * edge, color)
	_wing.add_child(cube, true)
	return cube


## Adds a statue whose gaze passes through [param target].
func _add_statue_looking_at(node_name: String, pos: Vector3, target: Vector3, spell: Array,
		sockets := 3, written_on_back := false, armed := true, power := Statue.Reserve.PERSON) -> void:
	var toward := Vector3(target.x - pos.x, 0.0, target.z - pos.z).normalized()
	var eye := pos + Vector3.UP * Statue.EYE_HEIGHT + toward * Statue.DEPTH / 2.0
	var run := Vector2(target.x - eye.x, target.z - eye.z).length()
	_add_statue(node_name, pos, atan2(-toward.x, -toward.z),
			rad_to_deg(atan2(target.y - eye.y, run)), spell, sockets, written_on_back, armed, power)


## Adds a statue looking along [param yaw], its gaze tilted by [param pitch]
## degrees (negative is down). With a [param spell] it is carved with it;
## without, it is blank with [param sockets]. Its inscriptions are on its
## chest, or on its back if [param written_on_back]. If not [param armed]
## it has no trigger line and no gem, and does nothing until its slot is
## cast: whoever casts it pays for it. If it is armed its gem holds
## [param power]: how hard it shoves by itself.
func _add_statue(node_name: String, pos: Vector3, yaw: float, pitch: float, spell: Array,
		sockets := 3, written_on_back := false, armed := true, power := Statue.Reserve.PERSON) -> void:
	var statue := Statue.new()
	statue.name = node_name
	statue.position = pos
	statue.rotation.y = yaw
	statue.gaze_pitch = deg_to_rad(pitch)
	statue.spell = spell
	statue.sockets = sockets if spell.is_empty() else spell.size()
	statue.written_on_back = written_on_back
	statue.armed = armed
	statue.gem = armed
	statue.power = power
	_wing.add_child(statue)


## Adds a pressure plate, blank or carved with [param spell].
func _add_plate(node_name: String, pos: Vector3, spell: Array = []) -> void:
	var plate := Plate.new()
	plate.name = node_name
	plate.position = pos
	plate.spell = spell
	_wing.add_child(plate)


## Adds a tablet facing south that shows the given runes with their names.
func _add_tablet(pos: Vector3, runes: Array) -> void:
	var tablet := Tablet.new()
	tablet.runes = runes
	tablet.position = pos
	_wing.add_child(tablet, true)


func _spawn_player(slate: Slate, at: Vector3, yaw: float) -> Player:
	var player := Player.new()
	player.name = "Player"
	player.slate = slate
	player.position = at
	player.rotation.y = yaw
	add_child(player)
	return player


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
	hint.text = ("WASD move · Space jump · Left click grab/drop/read · Tab spellbook · 1-8 choose spell · "
			+ "Right click cast · Esc free mouse\nQ E fix a hand · Z X C V fingers · F open hand or fist · "
			+ "Hold R to speak")
	hint.position = Vector2(12.0, 8.0)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hint)
	# Over a bright wall, what is written before your eyes needs an edge of ink to be read.
	var edged := Theme.new()
	edged.set_color("font_outline_color", "Label", Color(0.07, 0.06, 0.14))
	edged.set_constant("outline_size", "Label", 6)
	hint.theme = edged
	slate.edge = Color(0.07, 0.06, 0.14)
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
	var material := Flat.new()
	material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.name = "Mesh"
	mesh.mesh = box
	mesh.material_override = material
	body.add_child(mesh)
