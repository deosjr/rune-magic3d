extends SceneTree
## Scripted playthrough: checks that every room teaches and can be solved the
## intended way. Run with:
##   godot --headless --path . -s res://tests/playtest.gd
## Exits with the number of failed checks.

const Runes := preload("res://magic/runes.gd")
const Spell := preload("res://magic/spell.gd")

const ROOM := 12.0  ## Rooms are this far apart, running north (-Z).

var main: Node3D
var player: Node3D
var slate: Control
var failures := 0


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	_run()


func frames(n: int) -> void:
	for i in n:
		await physics_frame


func check(what: String, ok: bool) -> void:
	print(("  ok    " if ok else "  FAIL  ") + what)
	if not ok:
		failures += 1


## Centre of room [param number] (1-based) at floor level.
func room(number: int) -> Vector3:
	return Vector3(0.0, 0.0, -(number - 1) * ROOM)


func look_at_point(point: Vector3) -> void:
	var dir: Vector3 = point - player.camera.global_position
	player.rotation.y = atan2(-dir.x, -dir.z)
	player.camera.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	await frames(3)


func spell(names: Array) -> void:
	var runes: Array[StringName] = []
	for n in names:
		runes.append(StringName(n))
	slate.runes = runes


func teleport(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.knock = Vector3.ZERO
	await frames(20)


func hold_forward(pressed: bool) -> void:
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	w.keycode = KEY_W
	w.pressed = pressed
	Input.parse_input_event(w)


## Faces north and walks forward for [param count] frames.
func walk_north(count: int) -> void:
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	hold_forward(true)
	await frames(count)
	hold_forward(false)
	await frames(5)


func on_ledge(height: float) -> bool:
	return player.global_position.y > height + 0.7


func chest(statue: Node3D) -> Vector3:
	return statue.magic_center() + Vector3(0.0, -0.6, 0.0)


func _run() -> void:
	await frames(5)
	player = main.get_node("Player")
	slate = player.slate

	print("Spellbook")
	check("starts empty", slate.known.is_empty())
	check("an unknown word unlocks nothing", not slate.unlock("fireball") and slate.known.is_empty())
	check("the internal id is not a name", not slate.unlock("push") and slate.known.is_empty())
	check("naming a rune unlocks it, in any case", slate.unlock(" shu ") and Array(slate.known) == [&"push"])
	check("naming it again does nothing", not slate.unlock("SHU") and slate.known.size() == 1)
	check("runes keep the order they were named in",
			slate.unlock("Beh") and slate.unlock("LU") and Array(slate.known) == [&"push", &"this", &"pull"])
	check("every rune has a distinct name",
			slate.unlock("em") and slate.unlock("mu") and slate.known.size() == Runes.ALL.size())

	print("Evaluator")
	var none: Array[StringName] = []
	check("hunger of [] is 0", Spell.hunger(none) == 0)
	spell(["push"])
	check("hunger of [push] is 1", Spell.hunger(slate.runes) == 1)
	var r = Spell.cast(slate.runes, player, player, 4)
	check("[push] fizzles on the push", r.failed_at == 0 and r.trace.is_empty())
	spell(["push", "this"])
	await look_at_point(Vector3(4.0, 3.0, 5.9))  # bare wall
	r = Spell.cast(slate.runes, player, player, 4)
	check("[push this] at a wall fizzles on this", r.failed_at == 1)
	r = Spell.cast(slate.runes, player, player, 1)
	check("mana 1 runs dry before push", r.spent == 1 and r.failed_at != -1)
	spell(["caster", "push"])
	r = Spell.cast(slate.runes, player, player, 4)
	check("[caster push] evaluates caster then fizzles on push", Array(r.trace) == [0] and r.failed_at == 1)
	spell(["pull", "push", "caster"])
	r = Spell.cast(slate.runes, player, player, 4)
	check("[pull push caster] evaluates inside out", Array(r.trace) == [2, 1, 0] and r.ok())

	print("Room 1: a statue shoves you, then push the door")
	var statue1 = main.get_node("Room1Statue")
	check("statue carries push this", Array(statue1.get_node("Inscription").runes) == [&"push", &"this"])
	check("no key prompt while pointing at nothing writable", player.prompt.text == "")
	var east := 0.0
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		east = maxf(east, player.global_position.x)
	hold_forward(false)
	print("    shoved to x = %.2f" % east)
	check("crossing its gaze shoves you away from it", east > 0.4)

	var door1 = main.get_node("Room1Door")
	await teleport(room(1) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(door1.magic_center())
	check("player indicates the door", player.indicated() == door1)
	spell(["this"])
	r = Spell.cast(slate.runes, player, player, 4)
	check("this alone flashes what you look at", r.ok() and r.shown[0].get("flash") == door1)
	spell(["caster"])
	r = Spell.cast(slate.runes, player, player, 4)
	check("caster cast by hand flashes you", r.shown[0].get("flash") == player)
	spell(["pull", "this"])
	player.cast()
	await frames(60)
	check("pull leaves the door closed", not door1.is_open())
	spell(["push", "this"])
	r = Spell.cast(slate.runes, player, player, 4)
	var path: Array = r.shown[1].get("pulse", [])
	check("push sends a pulse from you to the door",
			path.size() == 2 and path[0].distance_to(player.global_position) < 0.1
			and path[1].distance_to(door1.magic_center()) < 0.6)
	await frames(90)
	check("push opens the door", door1.is_open())

	print("Room 2: a statue yanks you, then pull the door")
	var statue2 = main.get_node("Room2Statue")
	await teleport(room(2) + Vector3(0.0, 1.0, 5.0))
	var west := 0.0
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		west = minf(west, player.global_position.x)
	hold_forward(false)
	print("    yanked to x = %.2f (statue at %.2f)" % [west, statue2.global_position.x])
	check("crossing its gaze yanks you to it", west < -2.5)
	var door2 = main.get_node("Room2Door")
	await teleport(room(2) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(door2.magic_center())
	spell(["push", "this"])
	player.cast()
	await frames(60)
	check("push leaves the door closed", not door2.is_open())
	spell(["pull", "this"])
	player.cast()
	await frames(90)
	check("pull opens the door", door2.is_open())

	print("Room 3: write on a blank statue")
	var statue3 = main.get_node("Room3Statue")
	var insc3 = statue3.get_node("Inscription")
	await teleport(room(3) + Vector3(2.0, 1.0, 2.0))
	await look_at_point(chest(statue3))
	check("player indicates the statue", player.indicated() == statue3)
	check("statue starts blank and sees nothing", insc3.runes.is_empty() and statue3.indicated() == null)
	check("prompt offers writing only", player.prompt.text == "E write")
	spell(["pull", "pull", "this"])
	player.inscribe()
	check("three runes do not fit two sockets", insc3.runes.is_empty())
	spell(["pull", "this"])
	player.inscribe()
	await frames(3)
	check("pull this is written on it", insc3.runes.size() == 2)
	check("prompt now offers setting it off", player.prompt.text == "E write · F set off")
	player.set_off()
	await frames(60)
	check("set off from outside its gaze, nothing happens", not on_ledge(2.2))
	await teleport(room(3) + Vector3(-3.0, 1.0, 2.0))
	await frames(150)
	print("    after stepping into the gaze: %s" % player.global_position)
	check("stepping into its gaze lands you on the ledge", on_ledge(2.2))
	var door3 = main.get_node("Room3Door")
	await teleport(room(3) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door3.magic_center())
	spell(["push", "this"])
	player.cast()
	await frames(90)
	check("door on the ledge opens", door3.is_open())

	print("Room 4: a pressure plate")
	var plate = main.get_node("Room4Plate")
	var pinsc = plate.get_node("Inscription")
	await teleport(room(4) + Vector3(0.0, 1.0, 3.0))
	await look_at_point(plate.magic_center())
	check("player indicates the plate", player.indicated() == plate)
	spell(["push", "this"])
	player.inscribe()
	check("push this is written on it", pinsc.runes.size() == 2)
	await walk_north(240)
	print("    ends at %s" % player.global_position)
	check("the plate launches you onto the ledge", on_ledge(2.5))
	var cube4: RigidBody3D = null
	for c in main.get_children():
		if c is RigidBody3D and absf(c.global_position.z - room(4).z) < 5.0:
			cube4 = c
	cube4.global_position = plate.global_position + Vector3(0, 1.0, 0)
	cube4.linear_velocity = Vector3.ZERO
	var top := 0.0
	for i in 120:
		await physics_frame
		top = maxf(top, cube4.global_position.y)
	print("    cube peak %.2f" % top)
	check("the plate launches a cube that lands on it", top > 2.0)
	var door4 = main.get_node("Room4Door")
	await teleport(room(4) + Vector3(0.0, 3.5, -3.0))
	await look_at_point(door4.magic_center())
	spell(["pull", "this"])
	player.cast()
	await frames(90)
	check("door on the ledge opens toward you", door4.is_open())

	print("Room 5: caster and origin")
	var statue5 = main.get_node("Room5Statue")
	var insc5 = statue5.get_node("Inscription")
	var cube5: RigidBody3D = null
	for c in main.get_children():
		if c is RigidBody3D and c.global_position.y > 3.0 and absf(c.global_position.z - room(5).z) < 6.0:
			cube5 = c
	await teleport(room(5) + Vector3(2.0, 1.0, 2.0))
	await look_at_point(chest(statue5))
	check("player indicates the statue", player.indicated() == statue5)
	check("the statue stares at the cube on the shelf", cube5 != null and statue5.indicated() == cube5)
	spell(["pull", "origin"])
	player.inscribe()
	r = Spell.cast(insc5.runes, player, statue5, 2)
	check("origin on the statue flashes the statue", r.shown[0].get("flash") == statue5)
	await frames(30)
	player.set_off()
	await frames(90)
	check("pull origin leaves you on the floor", not on_ledge(2.2))
	spell(["pull", "this"])
	player.inscribe()
	player.set_off()
	await frames(150)
	print("    cube now at %s" % cube5.global_position)
	check("pull this fetches the cube, not you",
			cube5.global_position.z < room(5).z - 2.0 and not on_ledge(2.2))
	spell(["pull", "caster"])
	player.inscribe()
	r = Spell.cast(insc5.runes, player, statue5, 2)
	check("caster on the statue flashes you", r.shown[0].get("flash") == player)
	await teleport(room(5) + Vector3(2.0, 1.0, 2.0))
	for start in [Vector3(2.0, 1.0, 2.0), Vector3(-3.0, 1.0, -1.0), Vector3(5.0, 1.0, 5.0), Vector3(-5.0, 1.0, 5.0)]:
		await teleport(room(5) + start)
		await look_at_point(chest(statue5))
		if player.indicated() != statue5:
			print("    (cannot see the statue from %s)" % start)
			continue
		player.set_off()
		await frames(150)
		check("pull caster brings you up from %s" % start, on_ledge(2.2))
	var door5 = main.get_node("Room5Door")
	await teleport(room(5) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door5.magic_center())
	spell(["push", "this"])
	player.cast()
	await frames(90)
	check("the last door opens", door5.is_open())

	print("FAILURES: %d" % failures)
	quit(failures)
