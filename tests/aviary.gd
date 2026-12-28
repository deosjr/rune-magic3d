extends "res://tests/playtest.gd"
## Checks the aviary: a hall with a flock of birds, each flying by the spell
## on its back. Run with:
##   godot --headless --fixed-fps 60 --path . -s res://tests/aviary.gd
## Exits with the number of failed checks.
##
## It uses the helpers of the playthrough of the rooms, tests/playtest.gd.

const Bird := preload("res://things/bird.gd")
const Mote := preload("res://things/mote.gd")


func _init() -> void:
	world = &"aviary"


## How the flock is doing: [its mean speed, how much of that is one way (0 to
## 1), how far a bird is from the middle of them on average, that middle].
func flock(birds: Array) -> Array:
	var speed := 0.0
	var mean := Vector3.ZERO
	var middle := Vector3.ZERO
	for bird in birds:
		speed += bird.linear_velocity.length() / birds.size()
		mean += bird.linear_velocity / birds.size()
		middle += bird.global_position / birds.size()
	var spread := 0.0
	for bird in birds:
		spread += bird.global_position.distance_to(middle) / birds.size()
	return [speed, mean.length() / maxf(speed, 0.01), spread, middle]


func _run() -> void:
	await frames(10)
	player = main.get_node("Player")
	slate = player.slate
	var hall: Node3D = main.get_node("Aviary")
	var birds: Array = hall.get_children().filter(func(n): return n is Bird)
	var stone: Node3D = hall.get_node("Lodestone")

	print("The aviary")
	check("the castle and the rooms are not here", not main.has_node("Hall") and not main.has_node("Hub"))
	check("two dozen birds are in the hall, and a lodestone hangs in its middle",
			birds.size() == 24 and stone.global_position.distance_to(Vector3(0.0, 4.5, 0.0)) < 0.1)
	check("you have the book, with every rune in it but nu", slate.has_book and slate.known.size() == Runes.ALL.size() - 1
			and not Runes.NEGATE in slate.known)
	var written: Array = Array(birds[0].get_node("Inscription").runes)
	check("a bird's spell is three shoves at itself, round and round: from what is near, to the birds it sees, along them",
			written.slice(4, 18) == [Runes.PUSH, Runes.ORIGIN, Runes.FROM, Runes.THIS, Runes.PUSH, Runes.ORIGIN, Runes.TO,
			Runes.EVERY, Runes.ORIGIN, Runes.PUSH, Runes.ORIGIN, Runes.ALONG, Runes.EVERY, Runes.ORIGIN])
	check("it weighs three hundred grams, does not fall, and the air holds it back",
			absf(birds[0].mass - 0.3) < 0.001 and birds[0].gravity_scale == 0.0 and birds[0].drag > 0.0)
	check("its gem is a small quick one", birds[0].get_node("Reserve").limit == birds[0].power
			and birds[0].get_node("Reserve").refill == birds[0].power / 0.25)
	check("the lodestone is carved to draw in all like one bird",
			Array(stone.get_node("Inscription").runes).slice(4, 9) == [Runes.PUSH, Runes.EVERY, Runes.mark(birds[0]), Runes.TO,
			Runes.ORIGIN])

	print("The flock")
	var began: Array = flock(birds)
	print("    to begin with: speed %.2f, %.0f%% one way, %.1f m from their middle" % [began[0], began[1] * 100.0, began[2]])
	check("to begin with they fly every which way", began[1] < 0.3)
	var roamed := 0.0
	var together := 0.0
	var was: Vector3 = began[3]
	for second in 40:
		await frames(60)
		var now: Array = flock(birds)
		roamed += now[3].distance_to(was)
		was = now[3]
		if second >= 20:
			together += now[1] / 20.0
	var after: Array = flock(birds)
	print("    forty seconds on: speed %.2f, %.0f%% one way over the last twenty, %.1f m from their middle; the flock went %.0f m"
			% [after[0], together * 100.0, after[2], roamed])
	check("forty seconds on they are a flock: most of their flying is one way", together > 0.5)
	check("still flying, neither stalled nor run away with", after[0] > 1.0 and after[0] < 6.0)
	check("and going somewhere: the flock has crossed the hall more than once", roamed > 40.0)
	var inside := true
	for bird in birds:
		var at: Vector3 = bird.global_position
		inside = inside and absf(at.x) < 10.0 and absf(at.z) < 10.0 and at.y > 0.0 and at.y < 9.0
	check("every bird is still in the hall", inside)

	print("The hall of motes")
	var dust: Node3D = main.get_node("Motes")
	var motes: Array = dust.get_children().filter(func(n): return n is Mote)
	var puller: Node3D = dust.get_node("Lodestone")
	var stirrer: Node3D = dust.get_node("Stirrer")
	check("a second hall lies east of the aviary, with three hundred motes in it", motes.size() == 300
			and dust.global_position.distance_to(Vector3(20.0, 0.0, 0.0)) < 0.1)
	check("a mote has no spell and no gem: a few grams that hang in the air", motes[0].get_node_or_null("Inscription") == null
			and motes[0].get_node_or_null("Reserve") == null and motes[0].gravity_scale == 0.0 and motes[0].mass < 0.025)
	check("a shove moves it by what it weighs, light as it is", absf(Things.mass_of(motes[0]) - motes[0].mass) < 0.0001)
	check("a lodestone hangs there, carved to draw in every mote",
			Array(puller.get_node("Inscription").runes).slice(4, 9) == [Runes.PUSH, Runes.EVERY, Runes.mark(motes[0]), Runes.TO,
			Runes.ORIGIN])
	check("and a second stone stands on the floor, carved to send every mote round its line of sight to the lodestone",
			Array(stirrer.get_node("Inscription").runes).slice(4, 9) == [Runes.PUSH, Runes.EVERY, Runes.mark(motes[0]), Runes.ROT,
			Runes.mark(puller)] and stirrer.position.y < 1.0)
	# By now the two stones have had three quarters of a minute.
	var axis: Vector3 = (puller.position - stirrer.position).normalized()
	var off := 0.0
	var far := 0
	var turning := 0
	var light: Array = []
	var heavy: Array = []
	for mote in motes:
		var at: Vector3 = dust.to_local(mote.global_position) - puller.position
		var out: Vector3 = at - axis * at.dot(axis)
		off += absf(at.dot(axis)) / motes.size()
		if at.length() > 8.5:
			far += 1
		if mote.linear_velocity.dot(axis.cross(out)) > 0.0:
			turning += 1
		if mote.mass < 0.006:
			light.append(out.length())
		elif mote.mass > 0.019:
			heavy.append(out.length())
	light.sort()
	heavy.sort()
	print("    the cloud: %.1f m off the whirl's plane on average, %d motes far out, %d of %d going round the one way" % [off, far,
			turning, motes.size()])
	print("    the lightest motes are %.1f m out at the middle of them, the heaviest %.1f m" % [light[light.size() / 2],
			heavy[heavy.size() / 2]])
	check("the cloud has gathered into a whirl round the lodestone: flat, and going round one way",
			off < 1.0 and far < 15 and turning > motes.size() * 0.85)
	check("the lighter a mote, the further out it goes round", light[light.size() / 2] > heavy[heavy.size() / 2] + 1.0)
	var pulled: int = Things.all_like([motes[0]] as Array[Node3D], puller).size()
	var stirred: int = Things.all_like([motes[0]] as Array[Node3D], stirrer).size()
	print("    the lodestone has %d motes in sight and the other stone %d" % [pulled, stirred])
	check("the pillars hide some motes from each stone: those get nothing from it", pulled < motes.size() and stirred < motes.size()
			and pulled > 150 and stirred > 150)
	await teleport(Vector3(8.2, 1.0, 0.0))
	await walk_toward(Vector3(14.0, 1.0, 0.0), 150)
	check("a doorway in the aviary's east wall leads through to it", player.global_position.x > 11.0
			and absf(player.global_position.z) < 1.0)
	await teleport(Vector3(0.0, 1.0, 7.5))

	print("One bird")
	var one: Bird = birds[5]
	var seen: Array = Things.all_like([one] as Array[Node3D], one)
	var within := 0
	for bird in birds:
		if bird != one and bird.global_position.distance_to(one.global_position) <= Bird.SIGHT:
			within += 1
	print("    one bird has %d of the other %d within five metres, and sees %d" % [within, birds.size() - 1, seen.size()])
	check("a bird sees only the birds within five metres of it", seen.size() == within)
	check("you see them all", Things.all_like([one] as Array[Node3D], player).size() == birds.size())
	player.global_position = one.global_position + Vector3(0.0, -0.6, 0.5)
	await physics_frame
	print("    with you beside it, a bird indicates %s" % one.indicated())
	check("what it indicates is the nearest thing within reach of it, and that can be you", one.indicated() != null
			and (one.indicated() == player or one.indicated() is Bird))
	await teleport(Vector3(0.0, 1.0, 7.5))
	# Stopped, its spell ends, the air slows it, and after a moment it casts again.
	strength(1)
	var stopped = Spell.cast([Runes.STOP, Runes.mark(one)] as Array[StringName], player, player)
	await frames(25)
	check("stop a bird and its spell ends", stopped.ok() and not one._casting.running)
	one.linear_velocity = Vector3(4.0, 0.0, 0.0)
	one.global_position = Vector3(-6.0, 1.5, 6.0)
	await frames(60)
	print("    a bird let go at 4 m/s is at %.2f m/s a second later" % one.linear_velocity.length())
	check("with nothing shoving it the air slows it down", one.linear_velocity.length() < 3.9)
	await frames(120)
	check("a while after, it casts what is written on it again", one._casting.running)

	print("Reading a bird")
	check("its spell does not show on it, and a bird is not a thing to pick up",
			not one.get_node("Inscription").visible and not one.liftable)
	await teleport(Vector3(0.0, 1.0, 7.5))
	for i in 8:  # held still in front of you, as it would be for a moment in flight
		one.global_position = Vector3(0.0, 2.0, 4.5)
		one.linear_velocity = Vector3.ZERO
		face(one.global_position)
		await physics_frame
	check("you can point at one", player.target == one)
	player.read()  # what a click does on a thing that is not picked up
	check("reading it brings up the spell on its back, and does not pick it up",
			slate._reading.size() == one.get_node("Inscription").runes.size() and slate._reading.size() == 23
			and player.held == null)
	slate._reading.clear()

	print("Written on anew")
	var other: Bird = birds[7]
	other.global_position = Vector3(1.5, 1.6, 6.0)
	other.linear_velocity = Vector3.ZERO
	strength(1)
	var wrote = Spell.cast([Runes.INSCRIBE, Runes.mark(other), Runes.QUOTE, Runes.PUSH, Runes.ORIGIN, Runes.FROM,
			Runes.mark(stone)] as Array[StringName], player, player)
	check("a bird's spell is not carved in: you can write another on it",
			wrote.ok() and Array(other.get_node("Inscription").runes) == [Runes.PUSH, Runes.ORIGIN, Runes.FROM, Runes.mark(stone)])
	await frames(20)
	check("the spell it was casting ends", not other._casting.running)
	other.global_position = Vector3(1.5, 1.6, 6.0)
	other.linear_velocity = Vector3.ZERO
	await frames(40)
	var away: Vector3 = other.global_position - stone.global_position
	print("    written to shove itself from the lodestone, it now flies %s" % other.linear_velocity)
	check("and it casts what is written there now: it flies from the lodestone",
			other.linear_velocity.length() > 0.5 and other.linear_velocity.normalized().dot(away.normalized()) > 0.9)

	print("FAILURES: %d" % failures)
	quit(failures)
