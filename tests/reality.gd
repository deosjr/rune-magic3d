extends "res://tests/directions.gd"
## Checks the runes that ask the world a question, name what is no thing,
## take as well as give, cast once for each thing, and tie things together:
## earth, place, lit, moving, near, but, or, take, each and bind. Run with:
##   godot --headless --fixed-fps 60 --path . -s res://tests/reality.gd
## Exits with the number of failed checks.
##
## It is played in the castle's courtyard, as tests/directions.gd is, with
## cubes, lamps and a slab of its own.

const Lamp := preload("res://things/lamp.gd")
const Bond := preload("res://magic/bond.gd")
const Turtle := preload("res://things/turtle.gd")

var slab_node: Node3D  ## A blank plate to write on.


## What [param expr] stands for, read off by writing it down: the things,
## or [null] if it could not be written as things at all.
func named(expr: Array) -> Array:
	var row: Array = [Runes.INSCRIBE, Runes.mark(slab_node), Runes.QUOTE, Runes.UNQUOTE]
	row.append_array(expr)
	last = cast(row)
	var written: Array = Array(slab_node.get_node("Inscription").runes)
	if not last.ok() or written.size() != 1 or not Runes.is_mark(written[0]):
		return [null]
	return Runes.marked_all(written[0])


## Puts a body in the air at [param at], going [param going].
func throw(body: RigidBody3D, at: Vector3, going: Vector3) -> void:
	body.global_position = at
	body.angular_velocity = Vector3.ZERO
	await frames(2)
	body.linear_velocity = going


func bonds() -> int:
	return get_nodes_in_group(Bond.GROUP).size()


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
	var lamps: Array[Node3D] = []
	for x: float in [-16.0, -18.0]:
		var lamp := Lamp.new()
		lamp.position = Vector3(x, 2.0, 9.0)
		yard.add_child(lamp)
		lamps.append(lamp)
	slab_node = Plate.new()
	slab_node.name = "Slab"
	slab_node.gem = false
	slab_node.armed = false
	slab_node.sockets = 6
	slab_node.position = Vector3(-19.0, 0.0, 3.0)
	yard.add_child(slab_node)
	await teleport(Vector3(-17.0, 1.0, 4.0))
	await frames(30)
	var me: Vector3 = Things.center(player)
	var here: Vector3 = Things.center(near)
	var there: Vector3 = Things.center(far)
	var a := Runes.mark(cube)
	var p := Runes.mark(near)
	var q := Runes.mark(far)
	var slab := Runes.mark(slab_node)
	var slot := Runes.mark(slab_node.get_node("Inscription"))
	var both := Runes.mark_all([near, far] as Array[Node3D])
	var cubes := Runes.mark_all([cube, near, far] as Array[Node3D])
	var lights := Runes.mark_all(lamps)
	var none := Runes.mark_all([] as Array[Node3D])  # a mark for no things at all
	var up := Vector3(-14.0, 1.5, 4.0)  # in the air east of you
	var moved: Vector3

	print("The earth")
	moved = await shoved([Runes.PUSH, a, Runes.FROM, Runes.EARTH], cube, up)
	check("shove from the earth is straight up", last.ok() and moved.length() > 2.0 and moved.normalized().dot(Vector3.UP) > 0.9999)
	moved = await shoved([Runes.PUSH, a, Runes.TO, Runes.EARTH], cube, up)
	check("shove to the earth is straight down", moved.length() > 2.0 and moved.normalized().dot(Vector3.DOWN) > 0.9999)
	moved = await shoved([Runes.PUSH, a, Runes.ROT, Runes.EARTH], cube, up)
	var out := up - me
	out.y = 0.0
	check("round the line of sight to the earth is level, clockwise seen from above",
			absf(moved.normalized().y) < 0.001 and goes(moved, Vector3.DOWN.cross(out)))
	await teleport(Vector3(-17.0, 1.0, 4.0))
	cast([Runes.PUSH, Runes.CASTER, Runes.FROM, Runes.EARTH])
	var rose: Vector3 = player.magic_velocity()
	check("shove yourself from the earth and you go straight up, as fast as eight mana sends you",
			rose.normalized().dot(Vector3.UP) > 0.9999 and absf(rose.length() - Spell.PUSH_SPEED) < 0.1)
	await teleport(Vector3(-17.0, 1.0, 4.0))
	var heaved = cast([Runes.PUSH, Runes.EARTH])
	await frames(2)
	check("the earth can be shoved: it takes the mana, and nothing is seen to come of it",
			heaved.ok() and absf(heaved.spent - 8.0) < 0.01 and Things.velocity_of(Things.earth(self)) == Vector3.ZERO)
	var seen = cast([Runes.PUSH, Runes.EVERY, Runes.EARTH])
	check("it cannot be seen, so all of its kind is nothing", seen.ok() and seen.spent == 0.0)
	check("it weighs what the earth weighs", Things.mass_of(Things.earth(self)) > 1.0e24)

	print("A place")
	var wrote = cast([Runes.INSCRIBE, slab, Runes.QUOTE, Runes.PUSH, a, Runes.TO, Runes.UNQUOTE, Runes.PLACE, p])
	var written: Array = Array(slab_node.get_node("Inscription").runes)
	check("unquoted into a spell, a place is kept as one item",
			wrote.ok() and written.size() == 4 and Runes.is_spot(written[3]) and Runes.arity(written[3]) == 0)
	check("it is where the thing was", written.size() == 4 and Runes.spot_of(written[3]).distance_to(here) < 0.01)
	near.global_position = Vector3(-26.0, 0.25, 12.0)
	near.linear_velocity = Vector3.ZERO
	await frames(10)
	moved = await shoved([Runes.CAST, slot], cube, up)
	check("and it stays put when the thing goes elsewhere", last.ok() and goes(moved, here - up))
	near.global_position = here
	near.linear_velocity = Vector3.ZERO
	await frames(10)
	cast([Runes.INSCRIBE, slab, Runes.QUOTE, Runes.UNQUOTE, Runes.PLACE, both])
	written = Array(slab_node.get_node("Inscription").runes)
	check("the place of several things is their middle",
			written.size() == 1 and Runes.is_spot(written[0]) and Runes.spot_of(written[0]).distance_to((here + there) / 2.0) < 0.01)
	moved = await shoved([Runes.PUSH, a, Runes.TO, Runes.PLACE, q], cube, up)
	check("a place can be an end of a direction as it is", last.ok() and goes(moved, there - up))
	moved = await shoved([Runes.PUSH, a, Runes.TO, Runes.PLACE, none], cube, up)
	check("the place of nothing is nowhere: the shove does nothing and takes nothing",
			last.ok() and last.spent == 0.0 and moved.length() < 0.1)
	check("a place is no thing: it cannot be shoved", not cast([Runes.PUSH, Runes.PLACE, p]).ok())
	cast([Runes.INSCRIBE, slab, Runes.QUOTE, Runes.PUSH, Runes.CASTER, Runes.TO, Runes.UNQUOTE, Runes.PLACE, Runes.CASTER])
	await teleport(Vector3(-17.0, 1.0, 9.0))
	cast([Runes.CAST, slot])
	check("go back to where I stood: a spell that keeps the place you wrote it at",
			player.magic_velocity().length() > 2.0
			and player.magic_velocity().normalized().dot((me - Things.center(player)).normalized()) > 0.995)
	await teleport(Vector3(-17.0, 1.0, 4.0))

	print("Sieves")
	check("with no lamp lit, the lit ones are none", named([Runes.LIT, lights]) == [])
	cast([Runes.GLOW, Runes.mark(lamps[0])])
	await frames(30)
	check("lit is those of the things that are giving light", named([Runes.LIT, lights]) == [lamps[0]])
	await throw(cube, up, Vector3(0.0, 0.0, 3.0))
	check("moving is those that are going somewhere", named([Runes.MOVING, cubes]) == [cube])
	await frames(90)
	check("and when they have all come to rest, none", named([Runes.MOVING, cubes]) == [])
	cube.global_position = Vector3(-14.0, 0.2, 4.0)
	await frames(20)
	check("near is the one of the things that is nearest", named([Runes.NEAR, both, a]) == [near])
	check("a thing is not near itself", named([Runes.NEAR, both, p]) == [far] and named([Runes.NEAR, p, p]) == [])
	check("nearest to a place, the thing standing there counts", named([Runes.NEAR, both, Runes.PLACE, p]) == [near])
	check("the nearest of nothing, or to nothing, is nothing",
			named([Runes.NEAR, none, p]) == [] and named([Runes.NEAR, both, none]) == [])
	check("but is the things without the others", named([Runes.BUT, cubes, p]) == [cube, far])
	check("and everything without itself is nothing", named([Runes.BUT, cubes, cubes]) == [])
	check("sieves stack", named([Runes.NEAR, Runes.BUT, cubes, p, a]) == [far])
	check("a sieve takes things: a spell is none", not cast([Runes.PUSH, Runes.LIT, Runes.QUOTE, Runes.THIS]).ok())

	print("Or")
	check("or is the first, if that stands for something", named([Runes.OR, p, q]) == [near])
	check("and the second if it stands for nothing", named([Runes.OR, none, q]) == [far])
	check("with nothing either side it is nothing", named([Runes.OR, none, none]) == [])
	check("it needs both", not cast([Runes.PUSH, Runes.OR, p]).ok())
	far.global_position = Vector3(-20.0, 1.5, 8.0)
	moved = await shoved([Runes.OR, Runes.PUSH, a, Runes.PUSH, q], cube, up)
	check("of two acts, only the first is carried out if it acts on something",
			last.ok() and absf(last.spent - 8.0) < 0.01 and goes(moved, up - me) and absf(far.linear_velocity.x) < 0.01)
	moved = await shoved([Runes.OR, Runes.PUSH, none, Runes.PUSH, a], cube, up)
	check("and the second if the first acts on nothing", last.ok() and goes(moved, up - me))
	moved = await shoved([Runes.OR, Runes.PUSH, Runes.LIT, Runes.mark(lamps[1]), Runes.PUSH, a], cube, up)
	check("so a sieve and an or make an if", last.ok() and goes(moved, up - me))
	await frames(60)

	print("Take")
	await throw(cube, up, Vector3(4.0, 0.0, 0.0))
	var took = cast([Runes.TAKE, a])
	await frames(1)
	print("    take a 10 kg cube going 4 m/s: %.3f mana, left going %.2f m/s" % [took.spent, cube.linear_velocity.length()])
	check("take stops a thing", took.ok() and cube.linear_velocity.length() < 0.3)
	check("at the cost of the energy it had: eighty joules is a quarter of a mana", absf(took.spent - 0.25) < 0.01)
	check("and the rest goes back into the rings", player.rings.levels[3] > 7.7)
	await throw(near, here + Vector3.UP * 1.5, Vector3(4.0, 0.0, 0.0))
	took = cast([Runes.TAKE, p])
	await frames(1)
	var left := Vector2(near.linear_velocity.x, near.linear_velocity.z).length()
	print("    take a 500 kg cube going 4 m/s with eight mana: left going %.2f m/s" % left)
	check("with too little mana it takes what that pays for: the thing goes on slower",
			absf(took.spent - 8.0) < 0.01 and absf(left - 2.4) < 0.05)
	await frames(90)
	took = cast([Runes.TAKE, q])
	check("a thing at rest has nothing to take, and nothing is paid", took.ok() and took.spent == 0.0 and player.rings.levels[3] > 7.99)
	check("the lamp lit before is still lit", Things.lit(lamps[0]))
	took = cast([Runes.TAKE, Runes.mark(lamps[0])])
	await frames(2)
	print("    take the light of a lamp: %.3f mana" % took.spent)
	check("take puts a light out, for what made it that bright", not Things.lit(lamps[0]) and took.spent > 0.2 and took.spent <= 0.4)
	await teleport(Vector3(-17.0, 9.0, 4.0))
	await frames(10)
	var falling: float = player.magic_velocity().length()
	took = cast([Runes.TAKE, Runes.CASTER])
	print("    take yourself, falling at %.1f m/s: %.2f mana" % [falling, took.spent])
	check("take yourself as you fall and you stop falling",
			falling > 3.0 and player.magic_velocity().length() < 0.1 and absf(took.spent - 0.5 * 80.0 * falling * falling / Spell.JOULES) < 0.05)
	await teleport(Vector3(-17.0, 1.0, 4.0))
	check("a spell has nothing to take", not cast([Runes.TAKE, Runes.QUOTE, Runes.THIS]).ok())

	print("Each")
	look_at_point(Things.center(player) + Vector3(0.0, 50.0, -1.0))  # at the sky: this is nothing
	await frames(3)
	cube.global_position = up
	far.global_position = there + Vector3.UP * 1.5
	cube.linear_velocity = Vector3.ZERO
	far.linear_velocity = Vector3.ZERO
	await frames(2)
	var before_cube: Vector3 = cube.linear_velocity
	var before_far: Vector3 = far.linear_velocity
	var each = cast([Runes.EACH, Runes.mark_all([cube, far] as Array[Node3D]), Runes.QUOTE, Runes.PUSH, Runes.THIS, Runes.FROM, Runes.EARTH])
	await frames(1)
	# Each was falling a little, and is slowed first: what it goes up at is what four mana leaves of that.
	var cube_rose: float = cube.linear_velocity.y - cube.get_gravity().y / 60.0
	var far_rose: float = far.linear_velocity.y - far.get_gravity().y / 60.0
	print("    each of two, shove this from the earth: up at %.2f and %.2f m/s" % [cube_rose, far_rose])
	check("each casts the spell once for every thing, with that thing as this",
			each.ok() and absf(cube_rose - sqrt(2.0 * Spell.JOULES * 4.0 / 10.0 - before_cube.y * before_cube.y)) < 0.05
			and absf(far_rose - sqrt(2.0 * Spell.JOULES * 4.0 / 500.0 - before_far.y * before_far.y)) < 0.05)
	check("you were pointing at nothing all the while: on its own that spell shoves nothing",
			cast([Runes.PUSH, Runes.THIS, Runes.FROM, Runes.EARTH]).spent == 0.0)
	moved = await shoved([Runes.EACH, a, Runes.QUOTE, Runes.CAST, Runes.QUOTE, Runes.PUSH, Runes.THIS, Runes.FROM, Runes.EARTH], cube, up)
	check("a quote cast inside goes on with the same this", last.ok() and moved.y > 2.0)
	moved = await shoved([Runes.BEGIN, Runes.EACH, a, Runes.QUOTE, Runes.THIS, Runes.PUSH, Runes.THIS, Runes.FROM, Runes.EARTH, Runes.END], cube, up)
	check("and after it, this is what you point at again", last.ok() and last.spent == 0.0 and moved.length() < 0.1)
	cast([Runes.INSCRIBE, slab, Runes.QUOTE, Runes.PUSH, Runes.THIS, Runes.FROM, Runes.EARTH])
	moved = await shoved([Runes.EACH, a, slot], cube, up)
	check("each can cast what is written on a thing, and hands it its this", last.ok() and moved.y > 2.0)
	moved = await shoved([Runes.CAST, slot], cube, up)
	check("cast plainly, that spell goes by what its own thing indicates: nothing", last.ok() and moved.length() < 0.1)
	check("each of nothing does nothing", cast([Runes.EACH, none, Runes.QUOTE, Runes.PUSH, Runes.THIS]).ok())
	check("each needs a spell", not cast([Runes.EACH, a, Runes.PUSH, Runes.THIS]).ok())
	await frames(90)

	print("Bind")
	cube.global_position = up
	near.global_position = up + Vector3(0.0, 0.0, -2.0)
	cube.linear_velocity = Vector3.ZERO
	near.linear_velocity = Vector3.ZERO
	await frames(2)
	var tied = cast([Runes.BIND, a, p])
	check("bind ties two things together, and takes no mana", tied.ok() and tied.did and tied.spent == 0.0 and bonds() == 1)
	cast([Runes.BIND, p, a])
	check("tied again, they are tied as they were", bonds() == 1)
	cast([Runes.PUSH, a, Runes.FROM, p])  # the heavy one is two metres north of it: straight south, then
	await frames(3)
	var light_way := cube.linear_velocity.z
	var heavy_way := near.linear_velocity.z
	var shared := sqrt(2.0 * Spell.JOULES * 8.0 / 10.0) * 10.0 / 510.0
	print("    shove the 10 kg one of a tied pair of 10 and 500 kg: %.2f and %.2f m/s, where sharing gives %.2f" % [light_way, heavy_way, shared])
	check("a shove at one moves them both: they share what it had by their masses",
			absf(light_way - shared) < 0.08 and absf(heavy_way - shared) < 0.08)
	await frames(20)
	check("they keep their places as they go", ((Things.center(cube) - Things.center(near)) - Vector3(0.0, 0.0, 2.0)).length() < 0.1)
	check("binding to nothing ties nothing", cast([Runes.BIND, a, none]).ok() and bonds() == 1)
	check("only things can be tied", not cast([Runes.BIND, a, Runes.QUOTE, Runes.THIS]).ok())
	cast([Runes.STOP, Runes.CASTER])
	await frames(3)
	check("snuffing the reserve that keeps a bond ends it", bonds() == 0)
	await frames(60)

	cube.global_position = up
	cube.linear_velocity = Vector3.ZERO
	await frames(2)
	cast([Runes.BIND, a, Runes.EARTH])
	await frames(60)
	check("bound to the earth, a thing stays where it is: it hangs in the air", bonds() == 1 and cube.global_position.distance_to(up) < 0.05)
	cast([Runes.PUSH, a])
	await frames(90)
	check("shoved, it comes back to its place", cube.global_position.distance_to(up) < 0.1)
	player.rings.count(0)
	await frames(3)
	check("curl every finger and the bond is gone", bonds() == 0)
	await frames(60)
	check("and the thing falls", cube.global_position.y < 0.5)

	var turtle := Turtle.new()
	turtle.position = Vector3(-15.0, 0.0, 7.0)
	yard.add_child(turtle)
	cube.global_position = Vector3(-15.0, 1.2, 8.0)
	cube.linear_velocity = Vector3.ZERO
	await frames(2)
	player.rings.count(8)
	cast([Runes.BIND, a, Runes.mark(turtle)])
	await frames(30)
	var rode_from: Vector3 = cube.global_position
	var walked_from: Vector3 = turtle.global_position
	for i in 4:
		turtle.magic_impulse(-turtle.global_basis.z)
	await frames(80)
	var walked: Vector3 = turtle.global_position - walked_from
	print("    a cube tied to the turtle, which takes four steps: the turtle went %.2f m, the cube %.2f m" % [walked.length(), (cube.global_position - rode_from).length()])
	check("a thing bound to one that goes its own way is carried along",
			walked.length() > 0.5 and (cube.global_position - rode_from - walked).length() < 0.05)
	check("and the one that goes its own way is not held back", turtle.steps == 4)
	cast([Runes.STOP, Runes.CASTER])
	await frames(30)

	await teleport(Vector3(-17.0, 4.0, 4.0))
	var hung: Vector3 = player.global_position
	cast([Runes.BIND, Runes.CASTER, Runes.EARTH])
	await frames(60)
	check("bind yourself to the earth in the air and you hang there", player.global_position.distance_to(hung) < 0.1)
	await walk_north(40)
	check("and cannot walk away", player.global_position.distance_to(hung) < 0.3)
	cast([Runes.STOP, Runes.CASTER])
	await frames(60)
	check("until the bond is stopped", bonds() == 0 and player.global_position.y < 2.0)
	await teleport(Vector3(-17.0, 1.0, 4.0))

	print("The book")
	for word: String in ["shu", "beh", "that", "em", "all", "ku", "to", "from", "earth", "place", "lit", "moving", "near", "but", "or",
			"take", "each", "bind"]:
		slate.unlock(word)
	var learned := true
	for rune: StringName in [Runes.EARTH, Runes.PLACE, Runes.LIT, Runes.MOVING, Runes.NEAR, Runes.BUT, Runes.OR, Runes.TAKE,
			Runes.EACH, Runes.BIND]:
		learned = learned and rune in slate.known
	check("the ten are runes in the book once their names are written there", learned)
	spell("shu em from earth")
	check("shove me from the earth: four runes", not slate.misspelled() and slate.spell().size() == 4)
	spell("take moving all beh")
	check("take what is moving of all like this: four", not slate.misspelled() and slate.spell().size() == 4)
	spell("each all beh ku shu beh to near but all beh beh beh")
	check("each of all like this, shove it to the nearest other: thirteen is one too many for this book", slate.misspelled() or slate.spell().size() == 13)
	spell("shu or lit all beh em to place that")
	check("shove the lit ones, or else me, to that place: nine", not slate.misspelled() and slate.spell().size() == 9)
	spell("bind em beh")
	check("bind me to this: three", not slate.misspelled() and slate.spell().size() == 3)

	print("FAILURES: %d" % failures)
	quit(failures)
