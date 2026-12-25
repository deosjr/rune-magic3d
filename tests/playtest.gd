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


## A point in the puzzles wing: [param local] in room [param number], as
## that room is laid out (its door is to the north, -Z).
func puzzle(number: int, local: Vector3) -> Vector3:
	var wing: Node3D = main.get_node("Puzzles")
	return wing.to_global(Vector3(0.0, 0.0, -(number - 1) * ROOM) + local)


## Faces [param point] and walks forward for [param count] frames.
func walk_toward(point: Vector3, count: int) -> void:
	var dir := point - player.global_position
	player.rotation.y = atan2(-dir.x, -dir.z)
	player.camera.rotation.x = 0.0
	hold_forward(true)
	await frames(count)
	hold_forward(false)
	await frames(2)


func body(statue: Node3D) -> Vector3:
	return statue.global_position + Vector3(0.0, 1.0, 0.0)


func on_ledge(height: float) -> bool:
	return player.global_position.y > height + 0.7


func chest(statue: Node3D) -> Vector3:
	return statue.magic_center() + Vector3(0.0, -0.6, 0.0)


func _run() -> void:
	await frames(5)
	player = main.get_node("Player")
	slate = player.slate

	print("Hub")
	var hub := Vector3(0.0, 1.0, ROOM)
	check("you start in the hub", player.global_position.distance_to(hub) < 2.5)
	check("both wings lead off it", main.has_node("Lessons") and main.has_node("Puzzles"))
	await teleport(hub)
	player.rotation.y = -PI / 2.0  # east
	hold_forward(true)
	await frames(150)
	hold_forward(false)
	print("    walked east to %s" % player.global_position)
	check("east is the way into the puzzles", player.global_position.x > 8.0)
	await teleport(hub + Vector3(0.0, 0.0, 2.0))
	await walk_north(110)
	print("    walked north to %s" % player.global_position)
	check("north is the way into the first lesson", player.global_position.z < 5.5)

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
	check("its chant is the names as one phrase", slate.chant() == "shu beh")
	spell("shu lu")
	check("a rune not yet named is marked", slate.misspelled())
	check("a marked spell has no chant", slate.chant() == "")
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

	print("Renaming")
	check("a rune starts out going by its true name", slate.name_of(&"push") == "SHU")
	check("it can be given another", slate.rename(&"push", " Fus ") and slate.name_of(&"push") == "Fus")
	check("spells already written follow the rename",
			slate.text_of(0) == "Fus beh" and slate.text_of(2) == "lu beh"
			and Array(slate.spell()) == [&"push", &"this"] and not slate.misspelled())
	check("the chant uses the given name", slate.chant() == "fus beh")
	spell("shu beh")
	check("the true name no longer works in a spell", slate.misspelled())
	spell("FUS beh")
	check("the given name does, in any case", Array(slate.spell()) == [&"push", &"this"])
	check("the true name is still what unlocks a rune", not slate.unlock("fus") and not slate.unlock("shu"))
	check("two runes cannot share a name",
			not slate.rename(&"this", "fus") and not slate.rename(&"push", "BEH")
			and slate.name_of(&"this") == "BEH")
	check("a name cannot be the true name of a rune not yet in the book",
			not slate.rename(&"push", "ku") and slate.name_of(&"push") == "Fus")
	check("a name is one word",
			not slate.rename(&"push", "") and not slate.rename(&"push", "fus ro")
			and not slate.rename(&"cast", "zap"))
	check("a rune can take its true name back", slate.rename(&"push", "shu") and slate.text_of(0) == "shu beh")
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
	var statue1 = main.get_node("Lessons/Room1Statue")
	check("statue carries push this", Array(statue1.get_node("Inscription").runes) == [&"push", &"this"])
	await teleport(room(1) + Vector3(0.0, 1.0, 4.0))
	var east := 0.0
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		east = maxf(east, player.global_position.x)
	hold_forward(false)
	print("    shoved to x = %.2f" % east)
	check("crossing its gaze shoves you away from it", east > 0.4)

	var door1 = main.get_node("Lessons/Room1Door")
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
	var statue2 = main.get_node("Lessons/Room2Statue")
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
	var door2 = main.get_node("Lessons/Room2Door")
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
	var statue3 = main.get_node("Lessons/Room3Statue")
	var plate3 = main.get_node("Lessons/Room3Plate")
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
	await look_at_point(main.get_node("Lessons/Room3Door").magic_center())
	r = Spell.cast(runes("rit beh ku lu beh"), player, player)
	check("writing on a door fizzles: it has nowhere to write", r.fizzled and pulses(r) == 1)
	spell("shu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens", main.get_node("Lessons/Room3Door").is_open())

	print("Room 4: write on a plate yourself")
	var plate = main.get_node("Lessons/Room4Plate")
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
	for c in main.get_node("Lessons").get_children():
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
	var door4 = main.get_node("Lessons/Room4Door")
	await teleport(room(4) + Vector3(0.0, 3.5, -3.0))
	await look_at_point(door4.magic_center())
	spell("lu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens toward you", door4.is_open())

	print("Room 5: write on a blank statue, one rune changed")
	var statue5 = main.get_node("Lessons/Room5Statue")
	var insc5 = statue5.get_node("Inscription")
	await teleport(room(5) + Vector3(2.0, 1.0, 2.0))
	await look_at_point(chest(statue5))
	check("player indicates the statue", player.indicated() == statue5)
	check("statue starts blank and sees nothing", insc5.runes.is_empty() and statue5.indicated() == null)
	r = Spell.cast(runes("rit beh ku lu beh"), player, player)
	var reach: Array = r.shown.back().get("pulse", [])
	check("from across the room inscribe falls short, four metres out",
			r.fizzled and insc5.runes.is_empty() and reach.size() == 2
			and absf(reach[0].distance_to(reach[1]) - Spell.INSCRIBE_RANGE) < 0.01)
	await teleport(room(5) + Vector3(-3.0, 1.0, -1.0))
	await look_at_point(chest(statue5))
	check("from under the ledge the statue is in reach", player.indicated() == statue5)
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
	var door5 = main.get_node("Lessons/Room5Door")
	await teleport(room(5) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door5.magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens", door5.is_open())

	print("Room 6: cast")
	var statue6 = main.get_node("Lessons/Room6Statue")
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
	await look_at_point(main.get_node("Lessons/Room6Door").magic_center())
	player.cast()
	await frames(60)
	check("cast this at the door only fizzles", not on_ledge(2.2))
	for start in [Vector3(2.0, 1.0, 2.0), Vector3(5.0, 1.0, 5.0), Vector3(-5.0, 1.0, 5.0)]:
		await teleport(room(6) + start)
		await look_at_point(chest(statue6))
		player.cast()
		await frames(150)
		check("cast this at the statue brings you up from %s" % start, on_ledge(2.2))
	var door6 = main.get_node("Lessons/Room6Door")
	await teleport(room(6) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door6.magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("door on the ledge opens", door6.is_open())

	print("Room 7: caster and origin")
	var statue7 = main.get_node("Lessons/Room7Statue")
	var insc7 = statue7.get_node("Inscription")
	var cube7: RigidBody3D = null
	for c in main.get_node("Lessons").get_children():
		if c is RigidBody3D and c.global_position.y > 3.0 and absf(c.global_position.z - room(7).z) < 6.0:
			cube7 = c
	await teleport(room(7) + Vector3(-2.2, 1.0, -1.0))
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
	await teleport(room(7) + Vector3(-3.0, 1.0, -1.0))
	await look_at_point(statue7.magic_center() + Vector3(0.0, 0.2, 0.0))
	check("the statue's head still shows over the fetched cube", player.indicated() == statue7)
	await inscribe("lu em")
	check("pull caster is written on it", Array(insc7.runes) == [&"pull", &"caster"])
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
	var door7 = main.get_node("Lessons/Room7Door")
	await teleport(room(7) + Vector3(0.0, 3.2, -4.0))
	await look_at_point(door7.magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("the last door opens", door7.is_open())

	print("  Casting a thing")
	var plate4 = main.get_node("Lessons/Room4Plate")
	insc7.inscribe(runes("em"))
	r = Spell.cast(runes("zu em"), statue7, plate4)
	check("a cast spell runs from the thing it is written on, caused by what cast it",
			r.ok() and r.shown.back().get("flash") == plate4)

	print("Room 8: a longer spell")
	var statue8 = main.get_node("Lessons/Room8Statue")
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
	var door8 = main.get_node("Lessons/Room8Door")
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
	await teleport(room(5) + Vector3(-3.0, 1.0, -1.0))
	await look_at_point(chest(statue5))
	var before: Array = Array(insc5.runes)
	await inscribe("zu ku shu beh")
	check("it does not fit a statue with two sockets", Array(insc5.runes) == before)

	var pull_this := [&"pull", &"this"]
	var pen_spell := [&"inscribe", &"this", &"quote", &"pull", &"this"]
	var high := 4.5

	print("Puzzle 1: leg up")
	var p1_statue = main.get_node("Puzzles/Room1Statue")
	var p1_plate = main.get_node("Puzzles/Room1Plate")
	check("the statue is carved with pull this and sees nothing",
			Array(p1_statue.get_node("Inscription").runes) == pull_this and p1_statue.indicated() == null)
	await teleport(puzzle(1, Vector3(-3.0, 1.0, 3.2)))
	await look_at_point(chest(p1_statue))
	check("player indicates the statue", player.indicated() == p1_statue)
	await set_off()
	await frames(60)
	check("setting it off from the floor does nothing", not on_ledge(high))
	await walk_toward(puzzle(1, Vector3(-3.0, 1.0, 1.5)), 16)
	await frames(120)
	check("the blank plate does nothing", not on_ledge(high))
	await teleport(puzzle(1, Vector3(-3.0, 1.0, 5.0)))
	for i in 3:
		player.velocity.y = 4.5  # jump
		await frames(50)
	check("jumping under the end of its gaze does nothing", not on_ledge(high))
	await teleport(puzzle(1, Vector3(-3.0, 1.0, 3.2)))
	await look_at_point(p1_plate.magic_center())
	await inscribe("shu beh")
	check("push this is written on the plate",
			Array(p1_plate.get_node("Inscription").runes) == [&"push", &"this"])
	await walk_toward(puzzle(1, Vector3(-3.0, 1.0, 1.5)), 16)
	var peak := 0.0
	for i in 200:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	print("    peak %.2f, ends at %s" % [peak, player.global_position])
	check("the plate launches you into the gaze and the statue pulls you up", on_ledge(high))
	await teleport(puzzle(1, Vector3(0.0, high + 1.0, -4.0)))
	await look_at_point(main.get_node("Puzzles/Room1Door").magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("the door on the high ledge opens", main.get_node("Puzzles/Room1Door").is_open())

	print("Puzzle 2: clear the view")
	var p2_statue = main.get_node("Puzzles/Room2Statue")
	var p2_cube: RigidBody3D = null
	for c in main.get_node("Puzzles").get_children():
		if c is RigidBody3D:
			p2_cube = c
	check("the statue sees the cube on the pillar", p2_cube != null and p2_statue.indicated() == p2_cube)
	await teleport(puzzle(2, Vector3(-3.0, 1.0, 1.5)))
	await frames(90)
	check("where its gaze would land, nothing happens yet", not on_ledge(high))
	await teleport(puzzle(2, Vector3(1.0, 1.0, 3.0)))
	await look_at_point(p2_cube.global_position)
	check("player indicates the cube", player.indicated() == p2_cube)
	spell("lu beh")
	player.cast()
	await frames(120)
	print("    cube now at %s" % p2_cube.global_position)
	check("pulling the cube away clears its view", p2_statue.indicated() == null)
	await teleport(puzzle(2, Vector3(-3.0, 1.0, 1.5)))
	await frames(200)
	print("    ends at %s" % player.global_position)
	check("now stepping into its gaze brings you up", on_ledge(high))
	await teleport(puzzle(2, Vector3(0.0, high + 1.0, -3.0)))
	await look_at_point(main.get_node("Puzzles/Room2Door").magic_center())
	spell("lu beh")
	player.cast()
	await frames(90)
	check("the door opens toward you", main.get_node("Puzzles/Room2Door").is_open())

	print("Puzzle 3: a borrowed pen")
	var p3_upper = main.get_node("Puzzles/Room3Upper")
	var p3_pen = main.get_node("Puzzles/Room3Pen")
	var p3_insc = p3_upper.get_node("Inscription")
	check("the pen is carved and looks at the blank upper statue",
			Array(p3_pen.get_node("Inscription").runes) == pen_spell
			and p3_pen.indicated() == p3_upper and p3_insc.runes.is_empty())
	# Seen from the front, from the pen's side, and from the top of a jump.
	for spot in [Vector3(1.0, 1.0, 4.0), Vector3(-2.5, 1.0, 1.5), Vector3(1.0, 2.0, 4.0)]:
		player.global_position = puzzle(3, spot)
		player.velocity = Vector3.ZERO
		await look_at_point(chest(p3_upper))
		r = Spell.cast(runes("rit beh ku lu beh"), player, player)
		check("the upper statue is out of reach from %s" % spot,
				player.indicated() == p3_upper and r.fizzled and p3_insc.runes.is_empty())
	await teleport(puzzle(3, Vector3(1.0, 1.0, 3.5)))
	await frames(60)
	check("its gaze does nothing while it is blank", not on_ledge(high))
	await teleport(puzzle(3, Vector3(-3.0, 1.0, 2.0)))
	await look_at_point(body(p3_pen))
	check("player indicates the pen", player.indicated() == p3_pen)
	await set_off()
	await frames(5)
	check("set off, the pen writes pull this on the upper statue", Array(p3_insc.runes) == pull_this)
	await teleport(puzzle(3, Vector3(1.0, 1.0, 3.5)))
	await frames(200)
	print("    ends at %s" % player.global_position)
	check("stepping into the upper statue's gaze brings you onto the pier", on_ledge(high))
	await walk_toward(puzzle(3, Vector3(2.3, high + 1.0, -0.5)), 20)
	await walk_toward(puzzle(3, Vector3(2.3, high + 1.0, -3.0)), 40)
	print("    walked to %s" % player.global_position)
	check("you can walk round the statue to the ledge",
			on_ledge(high) and main.get_node("Puzzles").to_local(player.global_position).z < -ROOM * 2.0 - 2.2)

	print("Puzzle 4: your own pen")
	var p4_upper = main.get_node("Puzzles/Room4Upper")
	var p4_pen = main.get_node("Puzzles/Room4Pen")
	var p4_insc = p4_upper.get_node("Inscription")
	var p4_pen_insc = p4_pen.get_node("Inscription")
	check("the pen is blank with five sockets and looks at the upper statue",
			p4_pen_insc.runes.is_empty() and p4_pen_insc.sockets == 5 and p4_pen.indicated() == p4_upper)
	# The short way: use the pen as something to pull yourself to.
	for spot in [Vector3(-0.1, 1.0, -0.5), Vector3(0.0, 1.0, 1.3), Vector3(-2.6, 1.0, -0.5)]:
		await teleport(puzzle(4, spot))
		await look_at_point(body(p4_pen))
		await inscribe("lu em")
		await set_off()
		peak = 0.0
		hold_forward(true)
		player.rotation.y = main.get_node("Puzzles").rotation.y  # toward the ledge
		for i in 150:
			await physics_frame
			peak = maxf(peak, player.global_position.y)
		hold_forward(false)
		print("    from %s: peak %.2f, ends at %s" % [spot, peak, player.global_position])
		check("pulling yourself to the pen from %s is no way up" % spot,
				Array(p4_pen_insc.runes) == [&"pull", &"caster"] and not on_ledge(high))
	await teleport(puzzle(4, Vector3(1.0, 1.0, 4.0)))
	await look_at_point(chest(p4_upper))
	r = Spell.cast(runes("rit beh ku lu beh"), player, player)
	check("the upper statue is out of reach",
			player.indicated() == p4_upper and r.fizzled and p4_insc.runes.is_empty())
	await teleport(puzzle(4, Vector3(-2.6, 1.0, -0.5)))
	await look_at_point(body(p4_pen))
	spell("rit beh ku rit beh ku lu beh")
	check("the spell that writes a spell just fits a slot",
			not slate.misspelled() and slate.spell().size() == slate.CAP)
	player.cast()
	await frames(3)
	check("it puts the pen's spell on the pen", Array(p4_pen_insc.runes) == pen_spell)
	check("which writes nothing until it is cast", p4_insc.runes.is_empty())
	await set_off()
	await frames(5)
	check("set off, the pen writes pull this on the upper statue", Array(p4_insc.runes) == pull_this)
	await teleport(puzzle(4, Vector3(1.0, 1.0, 3.5)))
	await frames(200)
	print("    ends at %s" % player.global_position)
	check("stepping into the upper statue's gaze brings you onto the pier", on_ledge(high))
	await teleport(puzzle(4, Vector3(0.0, high + 1.0, -4.0)))
	await look_at_point(main.get_node("Puzzles/Room4Door").magic_center())
	spell("shu beh")
	player.cast()
	await frames(90)
	check("the last puzzle door opens", main.get_node("Puzzles/Room4Door").is_open())

	print("FAILURES: %d" % failures)
	quit(failures)
