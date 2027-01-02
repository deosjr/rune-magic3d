extends "res://tests/playtest.gd"
## Checks where a shove goes when it is told: from, to, from one thing to
## another, round a line of sight, and along an arc. Run with:
##   godot --headless --fixed-fps 60 --path . -s res://tests/directions.gd
## Exits with the number of failed checks.
##
## It is played in the castle's courtyard, which is open and level, with
## cubes of its own to shove, and uses the helpers of the playthrough of the
## rooms, tests/playtest.gd.

const Plate := preload("res://things/plate.gd")

var last  ## What the last spell cast by shoved() came to.


func _init() -> void:
	world = &"castle"


## Casts [param spell] from the player and returns the result.
func cast(spell: Array) -> Variant:
	var row: Array[StringName] = []
	row.assign(spell)
	strength(8)
	return Spell.cast(row, player, player)


## Casts [param spell] from the player, waits for it to come to its end, and
## returns the result. What a spell does is paid for on the beat after, and
## what it casts comes about a beat later: this comes back on the beat that
## ends it, before anything has moved.
func cast_through(spell: Array) -> Variant:
	var result = cast(spell)
	await over(result)
	return result


## Waits for a cast to come to its end, for twenty seconds at most.
func over(result) -> void:
	var clock := Spell.clock(self)
	for i in 1200:
		if not result.running:
			return
		await clock.beat


## Puts [param cube] at rest at [param at], casts [param spell] from the
## player, and returns what that did to how the cube moves. A spell that
## casts another is waited for, with the cube held up meanwhile.
func shoved(spell: Array, cube: RigidBody3D, at: Vector3) -> Vector3:
	cube.linear_velocity = Vector3.ZERO
	cube.angular_velocity = Vector3.ZERO
	cube.global_position = at
	await frames(2)
	var before: Vector3 = cube.linear_velocity
	last = cast(spell)
	await frames(1)
	var fell: Vector3 = cube.get_gravity() / 60.0
	if last.running:
		cube.gravity_scale = 0.0
		for i in 480:
			if not last.running:
				break
			await physics_frame
		await frames(1)
		cube.gravity_scale = 1.0
	return cube.linear_velocity - before - fell


## Whether [param moved] is a real shove along [param way].
func goes(moved: Vector3, way: Vector3) -> bool:
	return moved.length() > 2.0 and moved.normalized().dot(way.normalized()) > 0.995


func _run() -> void:
	await frames(10)
	player = main.get_node("Player")
	slate = player.slate
	player.find_book()
	slate._set_open(false)
	player.rings.find(3)
	await frames(5)

	var yard := Node3D.new()
	yard.name = "Shoved"
	main.add_child(yard)
	main._wing = yard
	var cube: RigidBody3D = main._add_cube(Vector3(-14.0, 0.2, 4.0), 0.4, Color(0.9, 0.5, 0.3), 10.0)
	var near: RigidBody3D = main._add_cube(Vector3(-14.0, 0.25, 0.0), 0.5, Color(0.3, 0.6, 0.9), 500.0)
	var far: RigidBody3D = main._add_cube(Vector3(-20.0, 0.25, 8.0), 0.5, Color(0.4, 0.8, 0.4), 500.0)
	await frames(30)
	var me: Vector3 = Things.center(player)
	var here: Vector3 = Things.center(near)
	var there: Vector3 = Things.center(far)
	var line := (there - here).normalized()
	var a := Runes.mark(cube)
	var p := Runes.mark(near)
	var q := Runes.mark(far)
	var up := Vector3(-14.0, 1.5, 4.0)  # in the air east of you
	var moved: Vector3

	print("Away from, and toward")
	var plain: Vector3 = await shoved([Runes.PUSH, a], cube, up)
	check("a shove with no direction goes straight away from you", goes(plain, up - me))
	moved = await shoved([Runes.PUSH, a, Runes.FROM, Runes.ORIGIN], cube, up)
	check("shove from the origin is that same shove", moved.distance_to(plain) < 0.05)
	moved = await shoved([Runes.PUSH, a, Runes.FROM, Runes.CASTER], cube, up)
	check("and so is shove from the caster, when you cast it yourself", moved.distance_to(plain) < 0.05)
	moved = await shoved([Runes.PUSH, a, Runes.FROM, p], cube, up)
	check("shove from another thing goes away from that thing", goes(moved, up - here))
	moved = await shoved([Runes.PUSH, a, Runes.TO, p], cube, up)
	check("shove to a thing goes toward it", goes(moved, here - up))
	check("with all the mana of the shove: a cube of ten kilograms goes as fast as eight mana, 2,560 joules, make it",
			absf(moved.length() - sqrt(2.0 * 8.0 * Spell.JOULES / 10.0)) < 0.3 and Spell.JOULES == 320.0)
	moved = await shoved([Runes.PUSH, a, Runes.TO, Runes.ORIGIN], cube, up)
	var drawn: Vector3 = await shoved([Runes.NEGATE, Runes.PUSH, a], cube, up)
	check("shove to the origin draws it in, as the negated shove does", goes(moved, me - up) and moved.distance_to(drawn) < 0.05)

	print("From one thing to another")
	moved = await shoved([Runes.PUSH, a, Runes.FROM, p, Runes.TO, q], cube, up)
	check("from one thing to another is the line between the two, wherever the cube is", goes(moved, line))
	var elsewhere: Vector3 = await shoved([Runes.PUSH, a, Runes.FROM, p, Runes.TO, q], cube, Vector3(-11.0, 2.0, 10.0))
	check("the same from somewhere else", goes(elsewhere, line))
	moved = await shoved([Runes.PUSH, a, Runes.FROM, q, Runes.TO, p], cube, up)
	check("swapped, it is the other way", goes(moved, -line))
	var second: RigidBody3D = main._add_cube(Vector3(-22.0, 0.2, 0.0), 0.4, Color(0.9, 0.5, 0.3), 10.0)
	await frames(20)
	var both = await cast_through([Runes.BEGIN, Runes.PUSH, a, Runes.FROM, p, Runes.TO, q, Runes.PUSH, Runes.mark(second), Runes.TO, p,
			Runes.END])
	check("a to after a from belongs to it, and one after a shove to that shove: two shoves in a row are read as two",
			both.ok() and pulses(both) == 2)
	await frames(60)

	print("Round your line of sight")
	me = Things.center(player)
	var sight := (here - me).normalized()  # from you to the blue cube
	var above := (Vector3.UP - sight * sight.dot(Vector3.UP)).normalized()  # up, for someone looking along it
	var right := sight.cross(above)  # and to their right
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p], cube, me + sight * 3.0 + above * 2.0)
	check("rot a thing: a cube above your line of sight to it goes to the right as you look along it: clockwise",
			goes(moved, right))
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p], cube, me + sight * 3.0 - right * 2.0)
	check("one to the left of the line goes up", goes(moved, above))
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p], cube, me - sight * 3.0 + above * 2.0)
	check("the line is endless: behind you a cube above it still goes to that same side", goes(moved, right))
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p], cube, me + sight * 3.0)
	check("a cube on the line has no way round it, and stays", moved.length() < 0.3 and last.ok())
	moved = await shoved([Runes.PUSH, a, Runes.ROT, Runes.ORIGIN], cube, up)
	check("there is no line of sight to yourself: rot the origin goes nowhere", moved.length() < 0.3 and last.ok())

	print("The arc from one thing to another")
	var side: RigidBody3D = main._add_cube(Vector3(-12.0, 0.25, 6.0), 0.5, Color(0.8, 0.3, 0.8), 500.0)
	await frames(20)
	var s := Runes.mark(side)
	var to_side := (Things.center(side) - me).normalized()  # a quarter turn or so to the right of the blue cube
	var across := (to_side - sight * to_side.dot(sight)).normalized()  # sideways from the line to the blue cube, the way the other lies
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p, Runes.TO, s], cube, me + sight * 2.5)
	check("rot one thing to another: a cube in line with the first swings sideways, toward the second and not at it",
			goes(moved, across) and absf(moved.normalized().dot(sight)) < 0.02)
	moved = await shoved([Runes.PUSH, a, Runes.ROT, s, Runes.TO, p], cube, me + sight * 2.5)
	check("with the two swapped it swings the other way", goes(moved, -across))
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p, Runes.TO, s], cube, me - sight * 2.5)
	check("a cube on your other side goes the other way: everything goes round you in one sense", goes(moved, -across))
	var hub := sight.cross(to_side).normalized()  # what the arc turns on
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p, Runes.TO, s], cube, me + hub * (2.0 if hub.y > 0.0 else -2.0))
	check("a cube on the line the arc turns on stays", moved.length() < 0.3 and last.ok())
	moved = await shoved([Runes.PUSH, a, Runes.ROT, p, Runes.TO, p], cube, up)
	check("two things in one line with you make no arc", moved.length() < 0.3 and last.ok())
	check("the old rune for a turn, round, is no rune any more", Runes.named("round") == &"")

	print("What is no direction")
	free_hands()
	player.camera.rotation.x = PI / 2.0 - 0.05  # at the sky: this is nothing
	await frames(3)
	moved = await shoved([Runes.PUSH, a, Runes.TO, Runes.THIS], cube, up)
	check("to nothing is nowhere to go: the shove does nothing, takes nothing, and is no fizzle",
			moved.length() < 0.3 and last.ok() and last.spent == 0.0 and pulses(last) == 0)
	player.camera.rotation.x = 0.0
	var heavy: Array = Things.all_like([near] as Array[Node3D], player)
	var between := Vector3.ZERO
	for one: Node3D in heavy:
		between += Things.center(one) / heavy.size()
	moved = await shoved([Runes.PUSH, a, Runes.FROM, Runes.EVERY, p], cube, up)
	check("from several things at once is from the middle of them", heavy.size() >= 2 and last.ok() and goes(moved, up - between))
	moved = await shoved([Runes.PUSH, a, Runes.TO, Runes.EVERY, p], cube, up)
	check("and to several is to their middle", goes(moved, between - up))

	print("The way a thing is going")
	near.linear_velocity = Vector3(0.0, 0.0, -3.0)
	moved = await shoved([Runes.PUSH, a, Runes.ALONG, p], cube, up)
	check("along a thing is the way that thing is going, wherever the cube is", last.ok() and goes(moved, Vector3.FORWARD))
	near.linear_velocity = Vector3(0.0, 0.0, -3.0)
	far.linear_velocity = Vector3(3.0, 0.0, 0.0)
	moved = await shoved([Runes.PUSH, a, Runes.ALONG, Runes.EVERY, p], cube, up)
	check("along several is the way they are going between them", last.ok() and moved.length() > 2.0
			and moved.normalized().dot(Vector3(1.0, 0.0, -1.0).normalized()) > 0.9)
	await frames(180)
	moved = await shoved([Runes.PUSH, a, Runes.ALONG, p], cube, up)
	check("along a thing that is standing still is nowhere", last.ok() and moved.length() < 0.3)
	here = Things.center(near)
	there = Things.center(far)
	line = (there - here).normalized()
	moved = await shoved([Runes.PUSH, a, Runes.FROM, Runes.QUOTE, Runes.PUSH, a], cube, up)
	check("and so does from a spell", last.fizzled)
	moved = await shoved([Runes.PUSH, a, p], cube, up)
	check("a thing is no direction: after a shove it is the next clause", last.ok() and goes(moved, up - me))

	print("Shoving yourself")
	await teleport(Vector3(-17.0, 1.0, 4.0))
	me = Things.center(player)
	var still = await cast_through([Runes.PUSH, Runes.CASTER])
	check("a shove at yourself with no direction has nowhere to go", still.ok() and player.magic_velocity().length() < 0.1)
	await cast_through([Runes.PUSH, Runes.CASTER, Runes.TO, p])
	var pulled: Vector3 = player.magic_velocity()
	print("    shove yourself to the blue cube with eight: %s, %.2f m/s" % [pulled, pulled.length()])
	check("shove yourself to a thing and you go toward it", pulled.normalized().dot((here - me).normalized()) > 0.995)
	check("you weigh eighty kilograms, so eight mana sends you off at the speed of a shove",
			player.magic_mass() == 80.0 and absf(pulled.length() - Spell.PUSH_SPEED) < 0.1)
	await teleport(Vector3(-17.0, 1.0, 4.0))
	await cast_through([Runes.PUSH, Runes.CASTER, Runes.FROM, p])
	check("shove yourself from a thing and you go away from it",
			player.magic_velocity().normalized().dot((me - here).normalized()) > 0.995)
	await teleport(Vector3(-17.0, 1.0, 4.0))

	print("A direction kept")
	var plate := Plate.new()
	plate.name = "Slab"
	plate.gem = false
	plate.armed = false
	plate.sockets = 6
	plate.position = Vector3(-19.0, 0.0, 3.0)
	yard.add_child(plate)
	await frames(5)
	var slab := Runes.mark(plate)
	var wrote = cast([Runes.INSCRIBE, slab, Runes.QUOTE, Runes.PUSH, a, Runes.UNQUOTE, Runes.TO, p])
	var written: Array = Array(plate.get_node("Inscription").runes)
	check("unquoted into a spell, a direction is kept as one item",
			wrote.ok() and written.size() == 3 and Runes.is_heading(written[2]) and Runes.arity(written[2]) == 0)
	check("it holds the place the thing was at, not the thing",
			Runes.heading_of(written[2])[0] == "t" and Runes.heading_of(written[2])[1][0].distance_to(here) < 0.01)
	near.global_position = Vector3(-26.0, 0.25, 12.0)
	near.linear_velocity = Vector3.ZERO
	await frames(10)
	var slot := Runes.mark(plate.get_node("Inscription"))
	moved = await shoved([Runes.CAST, slot], cube, up)
	check("so with the thing moved away, the kept shove still goes to where it was", goes(moved, here - up))
	moved = await shoved([Runes.PUSH, a, Runes.TO, p], cube, up)
	check("and one that names the thing follows it", goes(moved, Things.center(near) - up))
	var other := Plate.new()
	other.name = "Slab2"
	other.gem = false
	other.armed = false
	other.sockets = 6
	other.position = Vector3(-19.0, 0.0, 5.5)
	yard.add_child(other)
	await frames(5)
	cast([Runes.INSCRIBE, Runes.mark(other), Runes.QUOTE, Runes.PUSH, a, Runes.UNQUOTE, Runes.ROT, q, Runes.TO, p])
	written = Array(other.get_node("Inscription").runes)
	check("an arc is kept with both its places", written.size() == 3 and Runes.is_heading(written[2])
			and Runes.heading_of(written[2])[0] == "a" and Runes.heading_of(written[2])[1].size() == 2)
	var third := Plate.new()
	third.name = "Slab3"
	third.gem = false
	third.armed = false
	third.sockets = 6
	third.position = Vector3(-15.0, 0.0, 5.5)
	yard.add_child(third)
	await frames(5)
	cast([Runes.INSCRIBE, Runes.mark(third), Runes.QUOTE, Runes.PUSH, a, Runes.UNQUOTE, Runes.ROT, q])
	written = Array(third.get_node("Inscription").runes)
	check("and a turn round a line of sight with its one", written.size() == 3 and Runes.is_heading(written[2])
			and Runes.heading_of(written[2])[0] == "r" and Runes.heading_of(written[2])[1].size() == 1)
	moved = await shoved([Runes.CAST, Runes.mark(third.get_node("Inscription"))], cube, Things.center(third) + Vector3(0.0, 2.0, 0.0))
	check("cast from the plate it is written on, that turn is round the plate's line of sight, not yours",
			moved.length() > 2.0 and absf(moved.normalized().dot((there - Things.center(third)).normalized())) < 0.05)
	var nothing = cast([Runes.INSCRIBE, slab, Runes.QUOTE, Runes.PUSH, a, Runes.UNQUOTE, Runes.TO,
			StringName(Runes.MARK_PREFIX + "0")])  # a mark whose thing is gone
	check("a direction to nothing cannot be kept: that fizzles", nothing.fizzled)

	print("Let, kept in a spell and left in it")
	# let holds the orange cube. Written on a plate: let me, shove <what let holds now> to let.
	var fourth := Plate.new()
	fourth.name = "Slab4"
	fourth.gem = false
	fourth.armed = false
	fourth.sockets = 8
	fourth.position = Vector3(-15.0, 0.0, 2.0)
	yard.add_child(fourth)
	await frames(5)
	cast([Runes.LET, a, Runes.INSCRIBE, Runes.mark(fourth), Runes.QUOTE, Runes.BEGIN, Runes.LET, Runes.CASTER, Runes.PUSH,
			Runes.UNQUOTE, Runes.LET, Runes.TO, Runes.LET, Runes.END])
	written = Array(fourth.get_node("Inscription").runes)
	check("unquoted in a quote, let is carried out then and what it holds is kept: the other lets in the quote are left as runes",
			written == [Runes.BEGIN, Runes.LET, Runes.CASTER, Runes.PUSH, a, Runes.TO, Runes.LET, Runes.END])
	moved = await shoved([Runes.CAST, Runes.mark(fourth.get_node("Inscription"))], cube, up)
	check("cast on its own, the spell left there holds nothing yet: its first let takes, here whoever cast it, and the cube comes to you",
			last.ok() and goes(moved, Things.center(player) - up))

	print("The book")
	check("the castle's book does not take nu: from and to say all it said",
			not slate.unlock("nu") and not Runes.NEGATE in slate.known)
	for word: String in ["shu", "beh", "leh", "em", "from", "to", "rot", "along"]:
		slate.unlock(word)
	check("from, to and rot are runes in it once their names are written there",
			Runes.FROM in slate.known and Runes.TO in slate.known and Runes.ROT in slate.known)
	spell("shu beh from em to leh")
	check("shove this from me to that: six runes the book can read", not slate.misspelled() and slate.spell().size() == 6)
	spell("shu beh rot beh to leh")
	check("shove this along the arc from this to that: six", not slate.misspelled() and slate.spell().size() == 6)
	spell("shu leh rot beh")
	check("shove that round my line of sight to this: four", not slate.misspelled() and slate.spell().size() == 4)
	spell("shu em along leh")
	check("shove me the way that is going: four", not slate.misspelled() and slate.spell().size() == 4)
	spell("nu shu beh")
	check("a spell with nu in it is not one the book can read", slate.misspelled())

	print("FAILURES: %d" % failures)
	quit(failures)

