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


## Writes [param text] into the first slot of the book and readies it.
func spell(text: String) -> void:
	slate.select(0)
	slate.write(0, text)


## The runes a line of names stands for, whether the book knows them or not.
func runes(text: String) -> Array[StringName]:
	var row: Array[StringName] = []
	for word in text.split(" ", false):
		row.append(Runes.named(word))
	return row


## Casts `cast this` from the second slot at whatever we are looking at.
func set_off() -> void:
	slate.write(1, "zu beh")
	slate.select(1)
	player.cast()
	slate.select(0)
	await frames(1)


## Writes the spell [param text] on whatever we are looking at, from the
## third slot.
func inscribe(text: String) -> void:
	slate.write(2, "rit beh ku " + text)
	slate.select(2)
	player.cast()
	slate.select(0)
	await frames(1)


func pulses(result) -> int:
	var count := 0
	for what in result.shown:
		if what.has("pulse"):
			count += 1
	return count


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
			slate.unlock("Beh") and Array(slate.known) == [&"push", &"this"])

	print("Spell slots")
	spell("shu beh")
	check("a typed spell is read as runes", Array(slate.spell()) == [&"push", &"this"] and not slate.misspelled())
	spell("  SHU   Beh ")
	check("case and extra spaces do not matter", Array(slate.spell()) == [&"push", &"this"])
	spell("shu lu")
	check("a rune not yet named is marked", slate.misspelled())
	spell("push this")
	check("the internal ids are marked too", slate.misspelled())
	spell("lu beh")
	check("naming the rune clears the mark", slate.unlock("LU") and not slate.misspelled()
			and Array(slate.spell()) == [&"pull", &"this"])
	spell("beh beh beh beh beh beh beh beh")
	check("eight runes fit", not slate.misspelled() and slate.spell().size() == 8)
	spell("beh beh beh beh beh beh beh beh beh")
	check("a ninth is marked", slate.misspelled())
	slate.write(2, "lu beh")
	spell("shu beh")
	slate.select(2)
	check("selecting a slot readies its spell", Array(slate.spell()) == [&"pull", &"this"])
	slate.select(0)
	check("and back", Array(slate.spell()) == [&"push", &"this"])
	check("every rune has a distinct name", slate.unlock("em") and slate.unlock("mu")
			and slate.unlock("zu") and slate.unlock("ku") and slate.unlock("rit")
			and slate.known.size() == Runes.ALL.size())

	print("Evaluator")
	var r = Spell.cast(runes("shu"), player, player)
	check("a verb with no argument fizzles", r.fizzled and r.shown.is_empty())
	await look_at_point(Vector3(4.0, 3.0, 5.9))  # bare wall
	r = Spell.cast(runes("shu beh"), player, player)
	check("this fizzles when you point at nothing", r.fizzled)
	r = Spell.cast(runes("shu em"), player, player, 1)
	check("mana 1 runs dry before the verb", r.spent == 1 and r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("em shu"), player, player)
	check("a fizzle keeps what came before it", r.fizzled and r.shown.size() == 1
			and r.shown[0].get("flash") == player)

	print("Room 1: a statue shoves you, then push the door")
	var statue1 = main.get_node("Room1Statue")
	check("statue carries push this", Array(statue1.get_node("Inscription").runes) == [&"push", &"this"])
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
	r = Spell.cast(runes("beh"), player, player)
	check("this alone flashes what you look at", r.ok() and r.shown[0].get("flash") == door1)
	r = Spell.cast(runes("em"), player, player)
	check("caster cast by hand flashes you", r.shown[0].get("flash") == player)

	print("  Effects, cast and quote")
	var shut: float = door1.rotation.y
	r = Spell.cast(runes("ku shu beh"), player, player)
	check("a quoted spell does nothing and is no fizzle",
			r.ok() and r.shown.is_empty() and r.spent == 1)
	r = Spell.cast(runes("zu shu beh"), player, player)
	check("cast refuses an effect, and the effect is dropped", r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("lu shu beh"), player, player)
	check("a verb refuses an effect", r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("zu beh"), player, player)
	check("cast refuses a thing with nothing written on it", r.fizzled)
	r = Spell.cast(runes("ku shu"), player, player)
	check("quote needs a whole expression", r.fizzled)
	spell("zu shu beh")
	player.cast()
	spell("lu beh")
	player.cast()
	await frames(60)
	check("none of that moved the door", door1.rotation.y == shut)

	# Aimed at yourself these change nothing, so they can be counted freely.
	r = Spell.cast(runes("zu ku shu em"), player, player)
	check("cast quote push is push, for two runes more",
			r.ok() and pulses(r) == 1 and r.spent == 4)
	r = Spell.cast(runes("zu zu ku ku shu em"), player, player)
	check("cast twice undoes quote twice", r.ok() and pulses(r) == 1 and r.spent == 6)
	r = Spell.cast(runes("shu em lu"), player, player)
	check("a later fizzle keeps what was already done", r.fizzled and pulses(r) == 1)
	spell("zu em")
	r = Spell.cast(slate.spell(), player, player)
	check("casting yourself recasts your spell until the mana is gone",
			r.fizzled and r.spent == Spell.BUDGET)

	r = Spell.cast(runes("zu zu ku shu beh"), player, player)
	var path: Array = r.shown[1].get("pulse", []) if r.shown.size() > 1 else []
	check("the inner cast happens though the outer one fizzles",
			r.fizzled and pulses(r) == 1 and path.size() == 2
			and path[0].distance_to(player.global_position) < 0.1
			and path[1].distance_to(door1.magic_center()) < 0.6)
	await frames(90)
	check("so the door opens", door1.is_open())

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
	spell("shu beh")
	player.cast()
	await frames(60)
	check("push leaves the door closed", not door2.is_open())
	spell("lu beh")
	player.cast()
	await frames(90)
	check("pull opens the door", door2.is_open())

	print("Room 3: a statue that writes")
	var statue3 = main.get_node("Room3Statue")
	var plate3 = main.get_node("Room3Plate")
	var pinsc3 = plate3.get_node("Inscription")
	check("statue carries inscribe this quote push this",
			Array(statue3.get_node("Inscription").runes)
			== [&"inscribe", &"this", &"quote", &"push", &"this"])
	check("it stares at a plate it has left blank",
			statue3.indicated() == plate3 and pinsc3.runes.is_empty())
	await teleport(room(3) + Vector3(-2.5, 1.0, 0.0))
	check("in its gaze it sees you instead, and has nothing to write on",
			statue3.indicated() == player and pinsc3.runes.is_empty())
	await teleport(room(3) + Vector3(-2.5, 1.0, 3.0))
	check("when you leave, it sees the plate anew and writes push this on it",
			Array(pinsc3.runes) == [&"push", &"this"])
	pinsc3.runes.clear()
	await teleport(room(3) + Vector3(0.0, 1.0, 3.0))
	await walk_north(60)
	print("    walked to %s" % player.global_position)
	check("walking across the blank plate is enough to get it written",
			Array(pinsc3.runes) == [&"push", &"this"] and not on_ledge(2.5))
	await teleport(room(3) + Vector3(0.0, 1.0, 3.0))
	await walk_north(240)
	print("    ends at %s" % player.global_position)
	check("the written plate launches you onto the ledge", on_ledge(2.5))
	await teleport(room(3) + Vector3(0.0, 3.5, -3.0))
	await look_at_point(main.get_node("Room3Door").magic_center())
	r = Spell.cast(runes("rit beh ku lu beh"), player, player)
	check("writing on a door fizzles: it has nowhere to write", r.fizzled and pulses(r) == 1)
	spell("shu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens", main.get_node("Room3Door").is_open())

	print("Room 4: write on a plate yourself")
	var plate = main.get_node("Room4Plate")
	var pinsc = plate.get_node("Inscription")
	await teleport(room(4) + Vector3(0.0, 1.0, 3.0))
	await look_at_point(plate.magic_center())
	check("player indicates the plate", player.indicated() == plate)
	check("it starts blank", pinsc.runes.is_empty())
	await inscribe("shu beh")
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
	spell("lu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens toward you", door4.is_open())

	print("Room 5: write on a blank statue, one rune changed")
	var statue5 = main.get_node("Room5Statue")
	var insc5 = statue5.get_node("Inscription")
	await teleport(room(5) + Vector3(2.0, 1.0, 2.0))
	await look_at_point(chest(statue5))
	check("player indicates the statue", player.indicated() == statue5)
	check("statue starts blank and sees nothing", insc5.runes.is_empty() and statue5.indicated() == null)
	r = Spell.cast(runes("rit beh ku lu lu beh"), player, player)
	check("three runes do not fit two sockets, and the spell fizzles",
			r.fizzled and pulses(r) == 1 and insc5.runes.is_empty())
	r = Spell.cast(runes("rit beh lu beh"), player, player)
	check("inscribe refuses a spell that is not quoted", r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("rit ku lu beh beh"), player, player)
	check("inscribe wants the thing first", r.fizzled and insc5.runes.is_empty())
	r = Spell.cast(runes("rit beh ku lu"), player, player)
	check("a spell with a piece missing is not written", r.fizzled and insc5.runes.is_empty())
	r = Spell.cast(runes("ku rit beh ku lu beh"), player, player)
	check("quoted, inscribe writes nothing", r.ok() and insc5.runes.is_empty())
	await inscribe("lu beh")
	await frames(3)
	check("pull this is written on it", Array(insc5.runes) == [&"pull", &"this"])
	await set_off()
	await frames(60)
	check("set off from outside its gaze, nothing happens", not on_ledge(2.2))
	await teleport(room(5) + Vector3(-3.0, 1.0, 2.0))
	await frames(150)
	print("    after stepping into the gaze: %s" % player.global_position)
	check("stepping into its gaze lands you on the ledge", on_ledge(2.2))
	var door5 = main.get_node("Room5Door")
	await teleport(room(5) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door5.magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens", door5.is_open())

	print("Room 6: cast")
	var statue6 = main.get_node("Room6Statue")
	var insc6 = statue6.get_node("Inscription")
	check("statue carries pull caster", Array(insc6.runes) == [&"pull", &"caster"])
	await teleport(room(6) + Vector3(2.0, 1.0, 2.0))
	await look_at_point(chest(statue6))
	check("player indicates the statue", player.indicated() == statue6)
	check("it stares at the sky and sees nothing", statue6.indicated() == null)
	r = Spell.cast(runes("rit beh ku lu beh"), player, player)
	check("it is carved in: writing on it fizzles",
			r.fizzled and Array(insc6.runes) == [&"pull", &"caster"])
	spell("zu beh")
	await look_at_point(main.get_node("Room6Door").magic_center())
	player.cast()
	await frames(60)
	check("cast this at the door only fizzles", not on_ledge(2.2))
	for start in [Vector3(2.0, 1.0, 2.0), Vector3(5.0, 1.0, 5.0), Vector3(-5.0, 1.0, 5.0)]:
		await teleport(room(6) + start)
		await look_at_point(chest(statue6))
		player.cast()
		await frames(150)
		check("cast this at the statue brings you up from %s" % start, on_ledge(2.2))
	var door6 = main.get_node("Room6Door")
	await teleport(room(6) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door6.magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens", door6.is_open())

	print("Room 7: caster and origin")
	var statue7 = main.get_node("Room7Statue")
	var insc7 = statue7.get_node("Inscription")
	var cube7: RigidBody3D = null
	for c in main.get_children():
		if c is RigidBody3D and c.global_position.y > 3.0 and absf(c.global_position.z - room(7).z) < 6.0:
			cube7 = c
	await teleport(room(7) + Vector3(2.0, 1.0, 2.0))
	await look_at_point(chest(statue7))
	check("player indicates the statue", player.indicated() == statue7)
	check("the statue stares at the cube on the shelf", cube7 != null and statue7.indicated() == cube7)
	await inscribe("lu mu")
	r = Spell.cast(insc7.runes, player, statue7)
	check("origin on the statue flashes the statue", r.shown[0].get("flash") == statue7)
	await frames(30)
	await set_off()
	await frames(90)
	check("pull origin leaves you on the floor", not on_ledge(2.2))
	await inscribe("lu beh")
	await set_off()
	await frames(150)
	print("    cube now at %s" % cube7.global_position)
	check("pull this fetches the cube, not you",
			cube7.global_position.z < room(7).z - 2.0 and not on_ledge(2.2))
	await inscribe("lu em")
	r = Spell.cast(insc7.runes, player, statue7)
	check("caster on the statue flashes you", r.shown[0].get("flash") == player)
	await teleport(room(7) + Vector3(2.0, 1.0, 2.0))
	for start in [Vector3(2.0, 1.0, 2.0), Vector3(-3.0, 1.0, -1.0), Vector3(5.0, 1.0, 5.0), Vector3(-5.0, 1.0, 5.0)]:
		await teleport(room(7) + start)
		await look_at_point(chest(statue7))
		if player.indicated() != statue7:
			print("    (cannot see the statue from %s)" % start)
			continue
		await set_off()
		await frames(150)
		check("pull caster brings you up from %s" % start, on_ledge(2.2))
	var door7 = main.get_node("Room7Door")
	await teleport(room(7) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door7.magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("the last door opens", door7.is_open())

	print("  Casting a thing")
	var plate4 = main.get_node("Room4Plate")
	insc7.inscribe(runes("em"))
	r = Spell.cast(runes("zu em"), statue7, plate4)
	check("a cast spell runs from the thing it is written on, caused by what cast it",
			r.ok() and r.shown.back().get("flash") == plate4)

	print("Room 8: a longer spell")
	var statue8 = main.get_node("Room8Statue")
	check("statue carries cast quote push this",
			Array(statue8.get_node("Inscription").runes) == [&"cast", &"quote", &"push", &"this"])
	await teleport(room(8) + Vector3(0.0, 1.0, 5.0))
	east = 0.0
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		east = maxf(east, player.global_position.x)
	hold_forward(false)
	print("    shoved to x = %.2f" % east)
	check("crossing its gaze shoves you, as in room 1", east > 0.4)
	var door8 = main.get_node("Room8Door")
	await teleport(room(8) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(door8.magic_center())
	spell("ku shu beh")
	player.cast()
	await frames(60)
	check("the copy with cast left off does nothing", not door8.is_open())
	spell("zu ku shu beh")
	player.cast()
	await frames(90)
	check("the copied spell opens the door", door8.is_open())
	await teleport(room(5) + Vector3(2.0, 1.0, 2.0))
	await look_at_point(chest(statue5))
	var before: Array = Array(insc5.runes)
	await inscribe("zu ku shu beh")
	check("it does not fit a statue with two sockets", Array(insc5.runes) == before)

	print("FAILURES: %d" % failures)
	quit(failures)
