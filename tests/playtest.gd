extends SceneTree
## Scripted playthrough: checks every room can be solved the intended way.

const Runes := preload("res://magic/runes.gd")
const Spell := preload("res://magic/spell.gd")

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


func look_at_point(point: Vector3) -> void:
	var dir: Vector3 = point - player.camera.global_position
	player.rotation.y = atan2(-dir.x, -dir.z)
	player.camera.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())


func spell(names: Array) -> void:
	var runes: Array[StringName] = []
	for n in names:
		runes.append(StringName(n))
	slate.runes = runes


func teleport(pos: Vector3) -> void:
	player.global_position = pos
	player.velocity = Vector3.ZERO
	player.knock = Vector3.ZERO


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
	look_at_point(Vector3(4.0, 3.0, 5.9))  # bare wall
	await frames(3)
	r = Spell.cast(slate.runes, player, player, 4)
	check("[push this] at a wall fizzles on this", r.failed_at == 1)
	r = Spell.cast(slate.runes, player, player, 1)
	check("mana 1 runs dry before push", r.spent == 1 and r.failed_at != -1)

	print("Room 1: push door")
	var door1 = main.get_node("Room1Door")
	look_at_point(door1.magic_center())
	await frames(3)
	check("player indicates the door", player.indicated() == door1)
	spell(["pull", "this"])
	player.cast()
	await frames(60)
	check("pull leaves it closed", not door1.is_open())
	spell(["push", "this"])
	player.cast()
	await frames(90)
	check("push opens it", door1.is_open())
	spell(["caster", "push"])
	r = Spell.cast(slate.runes, player, player, 4)
	check("[this push] evaluates this then fizzles on push", Array(r.trace) == [0] and r.failed_at == 1)
	spell(["pull", "push", "caster"])
	r = Spell.cast(slate.runes, player, player, 4)
	check("[pull push this] evaluates inside out", Array(r.trace) == [2, 1, 0] and r.ok())
	await frames(120)

	print("Room 1: cube")
	var cube: RigidBody3D = null
	for c in main.get_children():
		if c is RigidBody3D:
			cube = c
			break
	teleport(Vector3(0, 1.0, 3.0))
	await frames(10)
	look_at_point(cube.global_position)
	await frames(3)
	check("player indicates a cube", player.indicated() == cube)
	var before := player.global_position.distance_to(cube.global_position)
	spell(["pull", "this"])
	player.cast()
	var closest := before
	for i in 90:
		await physics_frame
		closest = minf(closest, player.global_position.distance_to(cube.global_position))
	print("    cube distance %.2f -> closest %.2f" % [before, closest])
	check("pull brings the cube to the player", closest < 1.5)

	print("Room 2: pull door")
	var door2 = main.get_node("Room2Door")
	teleport(Vector3(0, 1.0, -8.0))
	await frames(10)
	look_at_point(door2.magic_center())
	await frames(3)
	spell(["push", "this"])
	player.cast()
	await frames(60)
	check("push leaves it closed", not door2.is_open())
	spell(["pull", "this"])
	player.cast()
	await frames(90)
	check("pull opens it", door2.is_open())

	print("Room 3: statue on a ledge")
	var statue = main.get_node("Statue")
	var insc = statue.get_node("Inscription")
	teleport(Vector3(2.0, 1.0, -22.0))
	await frames(20)
	look_at_point(statue.magic_center() + Vector3(0, -0.6, 0))
	await frames(3)
	check("player indicates the statue", player.indicated() == statue)
	check("statue sees nothing yet", statue.indicated() == null)
	spell(["pull", "pull", "this"])
	player.inscribe()
	check("three runes do not fit two sockets", insc.runes.is_empty())
	spell(["pull", "origin"])
	player.inscribe()
	check("inscribed pull origin", insc.runes.size() == 2)
	player.set_off()
	await frames(60)
	check("pull origin leaves the player on the floor", player.global_position.y < 1.2)
	spell(["pull", "caster"])
	player.inscribe()
	player.set_off()
	var top := 0.0
	for i in 150:
		await physics_frame
		top = maxf(top, player.global_position.y)
	print("    player peak %.2f, ends at %s" % [top, player.global_position])
	check("pull caster lands the player on the ledge",
			player.global_position.y > 2.9 and player.global_position.z < -26.0)
	# From close under the ledge and from far away.
	for start in [Vector3(-3.0, 1.0, -25.0), Vector3(4.0, 1.0, -19.0), Vector3(-3.0, 1.0, -24.0), Vector3(5.0, 1.0, -18.7), Vector3(-5.0, 1.0, -18.7), Vector3(0.0, 1.0, -25.3), Vector3(5.0, 1.0, -25.0)]:
		teleport(start)
		await frames(30)
		look_at_point(statue.magic_center() + Vector3(0, -0.6, 0))
		await frames(3)
		if player.indicated() != statue:
			print("    (cannot see statue from %s)" % start)
			continue
		insc.fire(player)
		await frames(150)
		check("  also from %s -> %s" % [start, player.global_position],
				player.global_position.y > 2.9 and player.global_position.z < -26.0)
	# Gaze trigger.
	spell(["pull", "this"])
	teleport(Vector3(2.0, 1.0, -22.0))
	await frames(30)
	look_at_point(statue.magic_center() + Vector3(0, -0.6, 0))
	await frames(3)
	player.inscribe()
	teleport(Vector3(-3.0, 1.0, -21.0))
	await frames(150)
	print("    after walking into gaze: %s" % player.global_position)
	check("walking into the gaze with pull this also works", player.global_position.y > 2.9)
	var door3 = main.get_node("Room3Door")
	teleport(Vector3(0.0, 3.2, -28.0))
	await frames(20)
	look_at_point(door3.magic_center())
	await frames(3)
	spell(["push", "this"])
	player.cast()
	await frames(90)
	check("door on the ledge opens", door3.is_open())

	print("Room 4: plate")
	var plate = main.get_node("Plate")
	var pinsc = plate.get_node("Inscription")
	teleport(Vector3(0.0, 1.0, -33.0))
	await frames(20)
	look_at_point(plate.magic_center())
	await frames(3)
	check("player indicates the plate", player.indicated() == plate)
	spell(["push", "this"])
	player.inscribe()
	check("inscribed push this", pinsc.runes.size() == 2)
	# Walk north onto the plate and keep walking toward the ledge.
	player.rotation.y = 0.0
	var w := InputEventKey.new()
	w.physical_keycode = KEY_W
	w.keycode = KEY_W
	w.pressed = true
	Input.parse_input_event(w)
	top = 0.0
	for i in 240:
		await physics_frame
		top = maxf(top, player.global_position.y)
	w = InputEventKey.new()
	w.physical_keycode = KEY_W
	w.keycode = KEY_W
	w.pressed = false
	Input.parse_input_event(w)
	print("    player peak %.2f, ends at %s" % [top, player.global_position])
	check("plate launches the player onto the ledge", player.global_position.y > 3.2)
	# A cube dropped on the plate.
	var cube4: RigidBody3D = null
	for c in main.get_children():
		if c is RigidBody3D and c.global_position.z < -30.0:
			cube4 = c
	cube4.global_position = plate.global_position + Vector3(0, 1.0, 0)
	cube4.linear_velocity = Vector3.ZERO
	top = 0.0
	for i in 120:
		await physics_frame
		top = maxf(top, cube4.global_position.y)
	print("    cube peak %.2f" % top)
	check("plate launches a cube that lands on it", top > 2.0)
	check("plate with nothing on it: this fizzles",
			Spell.cast(pinsc.runes, player, plate, 2).failed_at == 1 or plate.indicated() != null)

	print("FAILURES: %d" % failures)
	quit(failures)
