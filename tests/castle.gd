extends "res://tests/playtest.gd"
## Scripted playthrough of the castle, where the game starts: checks that
## its opening can be played through in the order it was planned. Run with:
##   godot --headless --fixed-fps 60 --path . -s res://tests/castle.gd
## Exits with the number of failed checks.
##
## It uses the helpers of the playthrough of the rooms, tests/playtest.gd,
## and builds the other world.

const Tome := preload("res://things/tome.gd")
const Plate := preload("res://things/plate.gd")


func _init() -> void:
	world = &"castle"


func _run() -> void:
	await frames(10)
	player = main.get_node("Player")
	slate = player.slate
	var rings = player.rings
	var hall: Node3D = main.get_node("Hall")
	var tower: Node3D = main.get_node("SmallTower")
	var upstairs: Node3D = main.get_node("Braziers")
	var lamps: Array = [1, 2, 3, 4].map(func(n): return hall.get_node("Lamp%d" % n))
	var plate = hall.get_node("LightPlate")

	print("The courtyard")
	var ahead: Vector3 = -player.global_basis.z
	check("you start in the courtyard, facing the open door of the big tower",
			player.global_position.x < -10.0 and absf(player.global_position.z - 4.0) < 0.5 and ahead.x > 0.9)
	check("with nothing: no spellbook, no ring on any finger, and every finger held out",
			not slate.has_book and not rings.owned.has(true) and not rings.out.has(false) and rings.strength() == 0.0)
	check("the rooms built before are not here", not main.has_node("Hub") and not main.has_node("Lessons"))
	await press(KEY_TAB)
	check("there is no book to open", not slate.is_open())
	slate.write(0, "shu beh")
	var before: Variant = player.last_cast
	player.cast()
	await frames(5)
	check("and nothing to cast", player.saying < 0 and player.last_cast == before)
	slate.write(0, "")
	check("the hall is dark", lamps.all(func(l): return l.brightness == 0.0))
	player.camera.rotation.x = 0.0
	hold_forward(true)
	for i in 400:
		await physics_frame
		if player.global_position.x > -3.9:
			break
	hold_forward(false)
	await frames(60)
	print("    walked in to %s" % player.global_position)
	check("you walk in through the door, onto the gallery at the level of the ground",
			player.global_position.x > -4.5 and absf(player.global_position.y - 0.9) < 0.2)

	print("The reception hall")
	var lit: Array = lamps.filter(func(l): return l.brightness > 0.9)
	print("    lamps: %s" % [lamps.map(func(l): return snappedf(l.brightness, 0.01))])
	check("the plate inside the door has lit every lamp in the hall, from its own small gem",
			lit.size() == lamps.size() and plate.get_node("Reserve").limit == 2.0)
	check("there are four, and no other lamp in the hall", lamps.size() == 4 and not hall.has_node("Lamp5"))
	check("its gem, like the one on the east wall, fills in thirty-six seconds and not in a beat",
			absf(plate.get_node("Reserve").refill - 2.0 / 36.0) < 0.001
			and absf(hall.get_node("Gem").get_node("Reserve").refill - 24.0 / 36.0) < 0.001)
	check("its spell is three runes: glow, all, and a mark for one lamp",
			Array(plate.get_node("Inscription").runes) == [Runes.GLOW, Runes.EVERY, Runes.mark(lamps[0])])
	check("a plaque over the plate names the two runes", hall.get_node("Plaque").runes == [Runes.GLOW, Runes.EVERY])
	await frames(600)
	check("ten seconds on the lamps are still bright", lit.all(func(l): return l.brightness > 0.7))

	var tome = hall.get_node("Tome")
	var by_tome: Vector3 = tome.global_position + Vector3(0.0, 1.0, 1.5)
	await teleport(by_tome)
	await look_at_point(tome.magic_center())
	check("the tome lies on a lectern in the hall below, and can be pointed at", player.target == tome)
	player.read()
	await frames(2)
	check("read without a spellbook, there is nothing to copy it into",
			slate.notes.is_empty() and not slate.is_open() and slate._told != "")
	var book = hall.get_node("Spellbook")
	await teleport(book.global_position + Vector3(0.0, 1.0, 0.75))
	check("walking up to the spellbook, you have it", slate.has_book and not hall.has_node("Spellbook"))
	await press(KEY_TAB)
	check("and Tab opens it, at its two pages", slate.is_open() and slate.pages().size() == 2)
	await press(KEY_TAB)
	var ring8 = hall.get_node("Ring8")
	await teleport(ring8.global_position + Vector3(0.0, 1.0, 0.75))
	check("the ring is the green one, of eight, and gives at once",
			rings.owned == [false, false, false, true, false, false, false, false] and rings.strength() == 8.0
			and not hall.has_node("Ring8"))
	await teleport(by_tome)
	await look_at_point(tome.magic_center())
	player.read()
	await frames(2)
	check("read now, the tome's notes are copied into the book, and it opens at them",
			slate.notes.size() == Tome.NOTES.size() and slate.is_open() and slate._page == slate.Page.NOTES
			and slate.pages().size() == 3)
	var named: Array = slate.notes.filter(func(note): return note[0] != &"").map(func(note): return note[0])
	check("the notes name this, that, shove, cast and tap", named == [Runes.THIS, Runes.THAT, Runes.PUSH, Runes.CAST, Runes.TAP])
	check("and what tap does is torn off",
			slate.notes.any(func(note): return note[0] == Runes.TAP and "torn" in note[1]))
	check("naming a rune is still yours to do: the book knows none", slate.known.is_empty())
	await press(KEY_ESCAPE)
	check("Esc closes the book", not slate.is_open())
	for word: String in ["beh", "leh", "shu", "zu", "tap"]:
		slate.unlock(word)
	check("the five runes are in the book once their names are written there", slate.known.size() == 5)
	check("a spell holds out every ringed finger unless told otherwise", slate.presets[0] == 15)
	check("the castle's book holds twelve runes to a spell", slate.cap == 12)

	print("The heavy box")
	var crate = hall.get_node("Crate")
	var gem = hall.get_node("Gem")
	var stood: Vector3 = crate.global_position
	check("a heavy box stands before the door to the small tower, and is not a thing that can be carried",
			absf(stood.x - 1.0) < 0.1 and not crate is RigidBody3D and crate.mass > 80.0)
	await teleport(Vector3(1.0, 1.0, 4.2))
	await walk_toward(Vector3(1.0, 1.0, 9.0), 90)
	check("it is in the way", player.global_position.z < 5.0)
	await teleport(Vector3(-0.5, 1.4, 5.2))  # on the hump beside it, in its lane
	await walk_toward(Vector3(6.0, 1.4, 5.2), 120)
	await frames(60)
	check("and walking into it from along its rails does not move it",
			player.global_position.x < 0.0 and absf(crate.global_position.x - stood.x) < 0.01)
	var from_west := Vector3(-2.0, 1.0, 4.4)
	await teleport(from_west)
	spell("shu beh")
	var farthest := 0.0
	for i in 3:
		await rested()  # the ring fills slowly: you wait for it
		player.cast()
		while player.saying >= 0:
			face(crate.global_position)
			await physics_frame
		for frame in 150:
			await physics_frame
			farthest = maxf(farthest, crate.global_position.x - stood.x)
	print("    with the ring alone it went %.2f m up the hump at most, and stands %.2f m from where it stood"
			% [farthest, crate.global_position.x - stood.x])
	check("shoved with the ring alone it slides up a hump and settles back, three times over",
			absf(player.last_cast.spent - 8.0) < 0.01 and farthest > 0.3 and absf(crate.global_position.x - stood.x) < 0.2)
	# The plate's small gem is not enough either.
	await look_at_point(plate.magic_center())
	await press(KEY_E)
	check("the ring hand is fixed on the light plate", Things.host_of(player.locks[player.THIS_HAND]) == plate)
	spell("tap beh shu leh")
	check("tap this, shove that: four runes the book can read", not slate.misspelled() and slate.spell().size() == 4)
	await rested()
	await say_at(crate.global_position)
	await frames(150)
	print("    with the plate's gem tapped the shove had %.1f" % player.last_cast.spent)
	check("with the plate's small gem tapped for it, the box still settles back",
			absf(player.last_cast.spent - 10.0) < 0.1 and absf(crate.global_position.x - stood.x) < 0.2)
	free_hands()
	await look_at_point(gem.magic_center())
	check("the gem on the east wall is in view from the gallery", player.target == gem)
	await press(KEY_E)
	check("the ring hand is fixed on the gem", Things.host_of(player.locks[player.THIS_HAND]) == gem)
	await rested()
	await say_at(crate.global_position)
	await frames(200)
	var taps: Array = player.last_cast.shown.filter(func(what): return what.has("tap"))
	print("    with the gem tapped the shove had %.1f, and the box ends %.2f m along" % [player.last_cast.spent,
			crate.global_position.x - stood.x])
	check("with the gem tapped for it, one hand on the gem and the other on the box, the box goes over the hump",
			taps.size() == 1 and absf(player.last_cast.spent - 32.0) < 0.1 and crate.global_position.x > stood.x + 2.25)
	free_hands()
	await teleport(Vector3(1.0, 1.0, 4.2))
	await walk_toward(Vector3(1.0, 1.0, 9.0), 90)
	print("    walked on to %s" % player.global_position)
	check("and the way into the small tower is open", player.global_position.z > 6.7)

	print("The small tower")
	var pad = tower.get_node("Pad")
	check("it has doorways through to the big tower at the ground and a storey up, and no gates",
			tower.get_node("Dressing").north_doors == [0, 1] and not tower.has_node("GateOut"))
	check("its outer door is shut", tower.has_node("OuterDoor"))
	check("the ring at the top of it fills as slowly as any: the quick one is in the rooms built before",
			tower.get_node("Ring16").fill_time == rings.FILL_TIME and rings.FILL_TIME == 12.0)
	check("the pad in the shaft is carved to shove what is on it, and has no trigger line and no gem",
			Array(pad.get_node("Inscription").runes) == [&"push", &"this"] and pad.get_node_or_null("Trigger") == null
			and pad.get_node_or_null("Reserve") == null)
	# The pad is the top of a block sunk in the floor, and shoves away from the middle of that block.
	var under: Vector3 = pad.magic_shove_from(Vector3.ZERO)
	check("its shoves come from a point under it, as deep as half its width",
			absf(tower.to_local(under).y - (Plate.SIZE.y - Plate.SIZE.x / 2.0)) < 0.01 and Vector2(tower.to_local(under).x,
			tower.to_local(under).z).length() < 0.01)
	await teleport(tower.to_global(Vector3(0.0, 1.0, -0.5)))
	var leans: Vector3 = (Things.center(player) - under).normalized()
	spell("zu beh")
	await look_at_point(writing(pad))
	player.cast()
	while player.saying >= 0:
		face(writing(pad))
		await physics_frame
	await spell_over()  # the pad's spell comes about a beat after yours
	var launch: Vector3 = player.magic_velocity()
	await frames(200)
	var thrown: Vector3 = tower.to_local(player.global_position)
	print("    cast from half a metre north of its middle: you leave at %s, %.0f degrees off straight up, and end at %s"
			% [launch, rad_to_deg(launch.angle_to(Vector3.UP)), thrown])
	check("cast from half a metre north of its middle, it throws you up and north: out from under the pad",
			launch.normalized().dot(leans) > 0.98 and launch.z < -1.0 and launch.y > 5.0)
	await teleport(tower.to_global(Vector3(0.0, 1.0, 0.0)))
	spell("zu beh")
	await look_at_point(writing(pad))
	player.cast()
	while player.saying >= 0:
		face(writing(pad))
		await physics_frame
	await spell_over()
	var hop: float = player.last_cast.spent
	await frames(120)
	print("    cast again a few seconds after the last, the ring had %.1f to give" % hop)
	check("cast again too soon, with the ring only part full, it does not get you to the landing",
			hop < 7.0 and tower.to_local(player.global_position).y < 2.0)
	await rested()
	player.cast()
	while player.saying >= 0:
		face(writing(pad))
		await physics_frame
	await spell_over()
	launch = player.magic_velocity()
	check("from its middle the launch is straight up", Vector2(launch.x, launch.z).length() < 0.2 and launch.y > 7.0)
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	hold_forward(true)
	await frames(200)
	hold_forward(false)
	await frames(20)
	var landed: Vector3 = tower.to_local(player.global_position)
	print("    cast this on the pad with the ring of eight: you end at %s in the tower" % landed)
	check("cast with the one ring, it lifts you to the first landing, out of the shaft's north doorway",
			absf(landed.y - 3.9) < 0.1 and landed.z < -1.2)
	await walk_toward(tower.to_global(Vector3(1.0, 3.9, -3.2)), 18)
	await walk_toward(upstairs.to_global(Vector3(0.0, 0.9, 3.5)), 120)
	var arrived: Vector3 = upstairs.to_local(player.global_position)
	print("    walked on to %s on the floor above the hall" % arrived)
	check("a doorway there leads into the big tower, onto the floor above the hall",
			arrived.z < 5.5 and absf(arrived.y - 0.9) < 0.2 and absf(arrived.x) < 5.5)

	print("The lights and the heavy door")
	var braziers: Array = [1, 2, 3, 4, 5, 6].map(func(n): return upstairs.get_node("Room1Brazier%d" % n))
	var iron = upstairs.get_node("Room1Door")
	var example: Array[Node3D] = [braziers[0]]
	check("six braziers burn there, and the door is iron, half a tonne of it", braziers.all(func(b): return b.brightness > 0.9) and iron.mass == 500.0)
	await teleport(upstairs.to_global(Vector3(0.0, 1.0, 5.2)))
	check("from the doorway all six are in view", Things.all_like(example, player).size() == 6)
	var seen_all := true
	for spot: Vector3 in [Vector3(-2.2, 1.0, 2.0), Vector3(2.2, 1.0, -3.0), Vector3(0.0, 1.0, -5.0), Vector3(1.5, 1.0, 0.0),
			Vector3(-2.4, 1.0, -4.8)]:
		await teleport(upstairs.to_global(spot))
		seen_all = seen_all and Things.all_like(example, player).size() == 6
	check("and from anywhere between the two rows of pillars", seen_all)
	await teleport(upstairs.to_global(Vector3(5.0, 1.0, 0.0)))
	var from_aisle: Array = Things.all_like(example, player)
	print("    from the aisle behind the middle pillar on the east side, %d are in view" % from_aisle.size())
	check("from the aisle behind a pillar, the brazier at its foot is hidden",
			from_aisle.size() < 6 and not from_aisle.has(braziers[4]))
	await teleport(upstairs.to_global(Vector3(0.0, 1.0, 3.0)))
	spell("shu beh")
	await rested()
	await say_at(iron.magic_center())
	await frames(60)
	check("the ring alone only rattles it", absf(player.last_cast.spent - 8.0) < 0.01 and not iron.is_open())
	await look_at_point(iron.magic_center())
	await press(KEY_Q)
	check("the other hand is fixed on the door", player.locks[player.THAT_HAND] == iron)
	spell("tap beh shu leh")
	await say_at(braziers[4].magic_center())
	await frames(60)
	print("    one brazier tapped gave the shove %.1f" % player.last_cast.spent)
	check("what moved the box, one gem tapped, only rattles it too", player.last_cast.spent < 17.0 and not iron.is_open())
	check("a brazier's gem fills as slowly as any other, so one that was tapped stays dark a good while",
			absf(braziers[4].get_node("Reserve").refill - 8.0 / 36.0) < 0.001 and braziers[4].brightness < 0.3)
	await frames(1800)
	print("    thirty seconds on its flame is at %.2f and its gem holds %.2f" % [braziers[4].brightness, braziers[4].get_node("Reserve").level])
	check("its spell waits for the gem it found empty to fill: thirty seconds on the gem is most of the way, and the flame still out",
			braziers[4].brightness < 0.05 and braziers[4].get_node("Reserve").level > 6.0)
	await frames(600)  # the brazier comes back
	await rested()
	print("    forty seconds on its flame is at %.2f and its gem holds %.2f" % [braziers[4].brightness, braziers[4].get_node("Reserve").level])
	check("forty seconds on the gem has filled, and the flame burns as before", braziers[4].brightness > 0.9)
	spell("tap all beh shu leh")
	check("all is not in the book until its name is written there", slate.misspelled())
	check("the plaque downstairs has its name", slate.unlock("all") and not slate.misspelled() and slate.spell().size() == 5)
	await say_at(braziers[4].magic_center())
	taps = player.last_cast.shown.filter(func(what): return what.has("tap"))
	print("    six braziers and the ring gave the shove %.1f" % player.last_cast.spent)
	await frames(60)
	check("the lights have gone out", braziers.all(func(b): return b.brightness < 0.3))
	await frames(60)
	check("tap all this, shove that: every brazier is tapped for the one shove, and the iron door opens",
			taps.size() == 6 and player.last_cast.spent > 50.0 and iron.is_open())
	free_hands()
	check("past the door a room says that the castle is built no further", upstairs.has_node("Sign"))

	print("FAILURES: %d" % failures)
	quit(failures)
