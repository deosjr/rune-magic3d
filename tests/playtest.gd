extends SceneTree
## Scripted playthrough: checks that every room teaches and can be solved the
## intended way. Run with:
##   godot --headless --fixed-fps 60 --path . -s res://tests/playtest.gd
## Exits with the number of failed checks.
##
## With --fixed-fps the game does not wait for the clock, and the run takes
## well under a minute. Without it everything happens in real time and it
## takes about a quarter of an hour; the results are the same. Nothing in
## the game may go by the clock on the wall, or the two would differ.

const Runes := preload("res://magic/runes.gd")
const Voice := preload("res://magic/voice.gd")
const Spell := preload("res://magic/spell.gd")
const Things := preload("res://magic/things.gd")

const ROOM := 12.0  ## Rooms are this far apart, running north (-Z).

var main: Node3D
var player: Node3D
var slate: Control
var failures := 0
var world := &"rooms"  ## Which world the checks are made in: see main.gd. These are for the rooms; tests/castle.gd has the castle's.


func _initialize() -> void:
	main = load("res://main.tscn").instantiate()
	main.world = world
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
	face(point)
	await frames(3)


## Turns to [param point] this instant.
func face(point: Vector3) -> void:
	var dir: Vector3 = point - player.camera.global_position
	player.rotation.y = atan2(-dir.x, -dir.z)
	player.camera.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())


## A note for a measured height that is as high as the room lets you go.
func capped(peak: float) -> String:
	return " (stopped by the ceiling)" if peak > 7.05 else ""


## Walks from [param from] toward [param toward], as a player would onto a
## plate, lets go once launched, and waits for it to play out.
func walk_onto(from: Vector3, toward: Vector3) -> void:
	await teleport(from)
	await frames(30)
	var dir := toward - from
	player.rotation.y = atan2(-dir.x, -dir.z)
	player.camera.rotation.x = 0.0
	hold_forward(true)
	for i in 240:
		await physics_frame
		if player.global_position.y > 1.3:
			break
	hold_forward(false)
	await frames(200)


## Says the ready spell as a player would, the aim held on [param first]
## until rune [param turn] is being said and on [param second] after that.
func say_at(first: Vector3, turn: int = 999, second: Vector3 = Vector3.ZERO) -> void:
	face(first)
	await frames(3)
	player.cast()
	while player.saying >= 0:
		face(first if player.saying < turn else second)
		await physics_frame
	await frames(3)


## Waits for the spell last spoken to come to its end. Where spells are
## paced by their casts, what a spell does is paid for on the beat after,
## and what it casts comes about a beat later: this comes back on the beat
## that ends it, before anything has moved.
func spell_over() -> void:
	for i in 1200:
		if player.last_cast == null or not player.last_cast.running:
			return
		if Spell.paced_by_runes:
			await physics_frame
		else:
			await Spell.clock(self).beat


## Presses and lets go of a key, as the player would.
func press(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = key
		event.keycode = key
		event.pressed = pressed
		Input.parse_input_event(event)
		await frames(2)


## Frees both of the player's hands.
func free_hands() -> void:
	player.locks[player.THIS_HAND] = null
	player.locks[player.THAT_HAND] = null


## Waits until the player is saying rune [param index] of a spell, or is done.
func until_saying(index: int) -> void:
	while player.saying >= 0 and player.saying < index:
		await physics_frame


## Waits until the spell the player is saying has been said and cast.
func until_said() -> void:
	while player.saying >= 0:
		await physics_frame
	await frames(1)


## Writes [param text] into the first slot of the book and readies it.
func spell(text: String) -> void:
	slate.select(0)
	slate.write(0, text)


## The runes a line of names stands for, whether the book knows them or not.
func runes(text: String) -> Array[StringName]:
	var row: Array[StringName] = []
	for word in text.split(" ", false):
		var rune := Runes.named(word)
		if rune == &"":
			push_error("no rune is called " + word)
		row.append(rune)
	return row


## Casts `cast this` from the second slot at whatever we are looking at.
func set_off() -> void:
	slate.write(1, "zu beh")
	slate.select(1)
	player.cast_now()
	slate.select(0)
	await frames(1)


## Writes the spell [param text] on whatever we are looking at, from the
## third slot.
func inscribe(text: String) -> void:
	slate.write(2, "rit beh ku " + text)
	slate.select(2)
	player.cast_now()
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


## Where the slot of a statue or a plate is written.
func writing(thing: Node3D) -> Vector3:
	return thing.get_node("Inscription").global_position


## Holds out the ringed fingers that add up to [param amount], and fills
## every ring.
func strength(amount: int) -> void:
	player.rings.count(amount)
	for ring in player.rings.COUNT:
		player.rings.levels[ring] = player.rings.SIZES[ring]


## Presses a key down, or lets it go, and leaves it so.
func hold(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	await frames(2)


## Ends every spell the player's rings are keeping going.
func snuff() -> void:
	player.get_node("Reserve").snuff()
	await frames(20)


## Waits, as a player would, until every ring held out is full again.
func rested() -> void:
	var rings = player.rings
	for i in 1200:
		var full := true
		for ring in rings.COUNT:
			if rings.gives(ring) and rings.levels[ring] < rings.SIZES[ring]:
				full = false
		if full:
			return
		await physics_frame


## The ringed hand as you start out: its index finger held out, every ring
## full.
func rest() -> void:
	strength(1)


## Whether each of [param values] is [param wanted], give or take a little:
## a ring that has just filled may be a hair short.
func about(values: Array, wanted: Array) -> bool:
	if values.size() != wanted.size():
		return false
	for i in values.size():
		if absf(values[i] - wanted[i]) > 0.05:
			return false
	return true


## How much mana each shove of a cast had, in the order they happened.
func shares(result) -> Array:
	var had := []
	for what in result.shown:
		if what.has("mana"):
			had.append(what["mana"])
	return had


func on_ledge(height: float) -> bool:
	return player.global_position.y > height + 0.7


func chest(statue: Node3D) -> Vector3:
	return statue.magic_center() + Vector3(0.0, -0.6, 0.0)


func _run() -> void:
	await frames(5)
	player = main.get_node("Player")
	slate = player.slate
	var rings = player.rings
	check("you have a ring on each finger of one hand, shown on screen, and start with its index finger held out",
			rings == player.get_node("Reserve") and slate.reserve == rings
			and rings.owned == [true, true, true, true, false, false, false, false]
			and rings.out.slice(0, 4) == [true, false, false, false] and rings.strength() == 1.0)
	check("the rings hold 1, 2, 4 and 8, and are told apart by four colours, not by size",
			rings.SIZES.slice(0, 4) == [1.0, 2.0, 4.0, 8.0] and slate._shown_rings() == [0, 1, 2, 3]
			and rings.COLORS[0].r > 0.8 and rings.COLORS[1].b > 0.8 and rings.COLORS[3].g > 0.8
			and rings.COLORS[2].r > 0.8 and rings.COLORS[2].g > 0.8)
	check("the other hand has four fingers and no rings yet: there is a place on each for a ring twice the last",
			rings.out.slice(4) == [true, true, true, true] and rings.SIZES.slice(4) == [16.0, 32.0, 64.0, 128.0]
			and rings.counted() == 1)
	rest()

	print("Hub")
	var hub := Vector3(0.0, 1.0, ROOM)
	check("you start in the hub", player.global_position.distance_to(hub) < 4.0)
	check("both wings lead off it", main.has_node("Lessons") and main.has_node("Puzzles"))

	print("Orrery")
	var orrery = main.get_node("Hub/Orrery")
	var tablet = orrery.get_node("Inscription")
	var inner = orrery.get_node("Sun/InnerRing/Inner")
	var third = orrery.get_node("Sun/ThirdRing/Third")
	var third_slot = third.get_node("Inscription")
	var outer = orrery.get_node("Sun/OuterRing/Outer")
	var moon = third.get_node("Ball/Moon")
	var marks := 0
	for item: StringName in tablet.runes:
		if Runes.is_mark(item):
			marks += 1
	check("its spell names the four planets by marks, one of them twice",
			marks == 5 and Runes.marked(tablet.runes[5]) == inner
			and Runes.marked(tablet.runes[17]) == third_slot)
	check("it holds one round with let, casts it, and each round ends by casting it again",
			Array(tablet.runes.slice(0, 4)) == [&"cast", &"let", &"quote", &"begin"]
			and Array(tablet.runes.slice(-3)) == [&"cast", &"let", &"end"])
	check("the third planet carries a spell that turns its moon",
			Things.spell_of(third_slot).size() == 3
			and Array(Things.spell_of(third_slot).slice(0, 2)) == [&"push", Runes.mark(moon)]
			and Runes.is_way(Things.spell_of(third_slot)[2]))
	var kept := 0
	for item: StringName in tablet.runes:
		if Runes.is_way(item):
			kept += 1
	check("each planet is shoved a way of its own, kept in the spell",
			kept == 4 and tablet.runes[4] == &"push" and Runes.is_way(tablet.runes[6])
			and tablet.runes[6] != tablet.runes[9])
	var second = orrery.get_node("Sun/SecondRing/Second")
	var axes := [inner.global_basis.y, second.global_basis.y, third.global_basis.y,
			outer.global_basis.y]
	var least := PI
	for i in axes.size():
		for j in i:
			least = minf(least, axes[i].angle_to(axes[j]))
	print("    least angle between two rings: %.0f degrees" % rad_to_deg(least))
	check("each planet's ring is tilted its own way", least > deg_to_rad(30.0))
	var lowest := INF
	for planet in [inner, second, third, outer]:
		lowest = minf(lowest, orrery.magic_center().y
				- planet.reach * sin(planet.global_basis.y.angle_to(Vector3.UP)) - planet.size)
	print("    lowest point any planet reaches: %.2f m above the floor" % lowest)
	check("no ring dips to head height", lowest > 2.0)
	var was := [inner.angle(), third.angle(), outer.angle(), moon.angle()]
	await frames(240)
	var went := [inner.angle() - was[0], third.angle() - was[1], outer.angle() - was[2],
			moon.angle() - was[3]]
	print("    in four seconds: inner %.2f, third %.2f, outer %.2f, moon %.2f rad" % went)
	check("the planets go round", went[0] > 0.5 and went[1] > 0.2 and went[2] > 0.1)
	check("the nearer the sun, the faster", went[0] > went[1] and went[1] > went[2])
	check("and by a wide margin: the inner goes round several times for the outer's once",
			went[0] > went[2] * 4.0)
	var from_sun := [inner.magic_center().distance_to(orrery.magic_center()),
			outer.magic_center().distance_to(orrery.magic_center())]
	check("each stays on its circle",
			absf(from_sun[0] - inner.reach) < 0.001 and absf(from_sun[1] - outer.reach) < 0.001)
	check("the moon goes round its planet", went[3] > 0.5)
	var gem = orrery.get_node("Reserve")
	check("its spell is still running, fed by its gem", gem.feeding() == 1)
	await look_at_point(orrery.global_position + Vector3(0.0, 0.5, 0.0))
	check("you start facing the orrery", player.indicated() == orrery)
	var r = Spell.cast(runes("rit beh ku shu beh"), player, player)
	check("its tablet cannot be rewritten", r.fizzled and tablet.runes.size() == 21)
	check("it has a gemstone, and its moon's planet is cast by the orrery itself, so on that gem",
			orrery.get_node("Reserve").gem and Array(tablet.runes.slice(16, 18))
			== [&"cast", Runes.mark(third_slot)])
	player.read()
	check("a click reads its whole spell", slate.is_open() and slate._reading.size() == 21)
	for pressed in [true, false]:
		var any_key := InputEventKey.new()
		any_key.physical_keycode = KEY_Q
		any_key.pressed = pressed
		Input.parse_input_event(any_key)
		await process_frame
		await frames(2)
	check("any key puts it away", not slate.is_open())
	await look_at_point(inner.magic_center())
	check("a planet can be pointed at", player.indicated() == inner)
	# A shove from where you stand may speed a planet up or slow it down,
	# so the extra one is given the way the tablet gives its own.
	was = [inner.angle()]
	inner.magic_impulse(inner.magic_velocity().normalized() * Spell.PUSH_SPEED)
	await frames(30)
	var kicked: float = inner.angle() - was[0]
	was = [inner.angle()]
	await frames(60)
	was = [inner.angle()]
	await frames(30)
	print("    with one more shove %.2f rad, without %.2f rad" % [kicked, inner.angle() - was[0]])
	check("one more sideways shove sends it round faster for a moment",
			kicked > inner.angle() - was[0] + 0.05)
	was = [third.angle()]
	await frames(120)
	var slow: float = third.angle() - was[0]
	tablet.fire(player)
	was = [third.angle()]
	await frames(120)
	var again: float = third.angle() - was[0]
	print("    third planet in two seconds: %.2f rad; set off a second time: %.2f rad" % [slow, again])
	check("set off again, a second copy of its spell shares the gem and it turns no faster",
			again > slow * 0.7 and again < slow * 1.3 and gem.feeding() == 2)
	await look_at_point(orrery.global_position + Vector3(0.0, 0.5, 0.0))
	r = Spell.cast(runes("zu beh"), player, player)
	check("cast this at the orrery itself fizzles: a thing is not a spell",
			r.fizzled and gem.feeding() == 2)
	await look_at_point(tablet.global_position)
	check("aimed at its tablet, what you indicate is the inscription, and it brightens",
			player.indicated() == tablet and player.target == orrery and tablet._aimed)
	strength(0)
	r = Spell.cast(runes("zu beh"), player, player)
	await frames(30)
	check("a copy cast by you is your spell, not the orrery's: with your hand a fist nothing keeps it or pays for it, and it ends with its first beat",
			not r.running and r.ran_dry and r.ok() and gem.feeding() == 2)
	strength(15)
	r = Spell.cast(runes("zu beh"), player, player)
	was = [third.angle()]
	await frames(120)
	var driven: float = third.angle() - was[0]
	var mine = r
	check("with fingers held out your rings keep it going, and give it what they have every beat",
			mine.running and rings.feeding() == 1 and gem.feeding() == 2)
	await snuff()
	was = [third.angle()]
	await frames(120)
	print("    with a copy cast on your rings: %.2f rad; after your rings are snuffed: %.2f rad"
			% [driven, third.angle() - was[0]])
	check("it makes the orrery turn faster, until your rings are snuffed",
			driven > slow * 1.2 and not mine.running and mine.stopped and mine.ok()
			and third.angle() - was[0] < slow * 1.5 and rings.feeding() == 0)
	rest()
	await look_at_point(orrery.global_position + Vector3(0.0, 0.5, 0.0))
	r = Spell.cast(runes("stop beh"), player, player)
	await frames(240)
	was = [third.angle()]
	await frames(60)
	print("    after stop: %.3f rad in a second" % (third.angle() - was[0]))
	check("stop this at the orrery snuffs its gem, and the planets come to rest",
			r.ok() and gem.feeding() == 0 and third.angle() - was[0] < 0.02)
	check("away from the tablet it is no longer lit", not tablet._aimed)
	await look_at_point(tablet.global_position)
	strength(5)
	r = Spell.cast(runes("zu beh"), player, player)
	await frames(240)
	was = [third.angle()]
	await frames(120)
	print("    cast again by you, on five fingers: %.2f rad in two seconds" % (third.angle() - was[0]))
	check("cast again by you, it is your spell: your rings keep it going and pay for it, and it turns only as fast as they fill, which is slowly",
			r.running and gem.feeding() == 0 and rings.feeding() == 1 and third.angle() - was[0] > 0.0
			and third.angle() - was[0] < slow * 0.7)
	await snuff()
	rest()
	tablet.fire(orrery)
	await frames(240)
	was = [third.angle()]
	await frames(120)
	check("set going by the orrery itself, it turns on its own gem as before",
			gem.feeding() == 1 and third.angle() - was[0] > slow * 0.7 and third.angle() - was[0] < slow * 1.3)

	await teleport(hub + Vector3(1.5, 0.0, 0.0))
	player.rotation.y = -PI / 2.0  # east
	hold_forward(true)
	await frames(150)
	hold_forward(false)
	print("    walked east to %s" % player.global_position)
	check("east is the way into the puzzles", player.global_position.x > 8.0)
	await teleport(hub + Vector3(0.0, 0.0, -1.5))
	await walk_north(80)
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
	spell("shu nu")
	check("a rune not yet named is marked", slate.misspelled())
	check("a marked spell has no chant", slate.chant() == "")
	spell("push this")
	check("the internal ids are marked too", slate.misspelled())
	spell("nu shu beh")
	check("naming the rune clears the mark", slate.unlock("NU") and not slate.misspelled()
			and Array(slate.spell()) == [&"negate", &"push", &"this"])
	spell("beh ".repeat(slate.CAP))
	check("twelve runes fit", not slate.misspelled() and slate.spell().size() == 12)
	spell("beh ".repeat(slate.CAP + 1))
	check("a thirteenth is marked", slate.misspelled())
	slate.write(2, "nu shu beh")
	spell("shu beh")
	slate.select(2)
	check("selecting a slot readies its spell", Array(slate.spell()) == [&"negate", &"push", &"this"])
	slate.select(0)
	check("and back", Array(slate.spell()) == [&"push", &"this"])
	check("there are eight spells, on the keys 1 to 8", slate.SLOTS == 8 and slate.SLOT_KEYS == "12345678")
	await press(KEY_3)
	check("3 readies the third", slate.active == 2 and Array(slate.spell()) == [&"negate", &"push", &"this"])
	await press(KEY_8)
	check("8 the eighth", slate.active == 7)
	await press(KEY_1)
	check("and 1 the first", slate.active == 0)

	print("Fingers")
	rest()
	var this_hand: int = player.THIS_HAND
	var that_hand: int = player.THAT_HAND
	check("Z X C V are the ringed hand's fingers as they lie in view: Z its index finger, V its little finger",
			player.finger_on_key(this_hand, 0) == 0 and player.finger_on_key(this_hand, 3) == 3)
	check("for the other hand they run the other way: V is its index finger",
			player.finger_on_key(that_hand, 3) == 0 and player.finger_on_key(that_hand, 0) == 3)
	await press(KEY_X)
	check("X holds out the middle finger: with the index finger that is three", rings.out[1] and rings.strength() == 3.0)
	await press(KEY_Z)
	check("Z curls the index finger: two", not rings.out[0] and rings.strength() == 2.0)
	await press(KEY_C)
	await press(KEY_V)
	await frames(15)  # a finger takes a moment to curl
	check("the hand in view shows it: a finger held out lies straight, a curled one is folded under",
			player._fingers[this_hand][1].rotation.x == 0.0 and player._fingers[this_hand][0].rotation.x == player.CURL)
	await press(KEY_Z)
	check("all four out is fifteen", rings.strength() == 15.0 and rings.counted() == 15)
	await press(KEY_F)
	check("F with every finger out clenches the hand into a fist", rings.strength() == 0.0)
	await press(KEY_F)
	check("F again opens it", rings.strength() == 15.0)
	await press(KEY_C)
	await press(KEY_F)
	check("F with one finger curled opens the hand too", rings.strength() == 15.0)
	rest()
	await press(KEY_5)
	check("the number keys no longer move fingers: 5 readies the fifth spell", rings.counted() == 1 and slate.active == 4)
	await press(KEY_1)

	print("Fingers a spell comes with")
	check("each spell has its own setting of the fingers, the index finger alone to begin with",
			slate.presets.size() == 8 and slate.presets.all(func(fingers): return fingers == 1))
	slate.set_preset(2, 5)
	check("changing it for a spell that is not ready leaves your fingers be", rings.counted() == 1)
	await press(KEY_3)
	check("readying that spell sets your fingers as it has them", slate.active == 2 and rings.counted() == 5)
	await press(KEY_X)
	check("they can be moved after", rings.counted() == 7)
	await press(KEY_3)
	check("and its key again sets them back", rings.counted() == 5)
	await press(KEY_1)
	check("another spell, its own fingers", rings.counted() == 1)
	slate.set_preset(0, 3)
	check("changing the ready spell's setting moves your fingers at once", rings.counted() == 3)
	slate.set_preset(0, 1)
	slate._set_open(true)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = slate._preset_rect(1, 2).get_center()
	slate._gui_input(click)
	check("in the book, a click on a ring before a spell holds that finger out for it",
			slate.presets[1] == 5 and rings.counted() == 1)
	slate._gui_input(click)
	check("and a second click curls it again", slate.presets[1] == 1)
	slate._set_open(false)
	slate.set_preset(2, 1)
	await frames(3)

	print("Renaming")
	check("a rune starts out going by its true name", slate.name_of(&"push") == "SHU")
	check("it can be given another", slate.rename(&"push", " Fus ") and slate.name_of(&"push") == "Fus")
	check("spells already written follow the rename",
			slate.text_of(0) == "Fus beh" and slate.text_of(2) == "nu Fus beh"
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
			and slate.unlock("unk") and slate.unlock("begin")
			and slate.unlock("end") and slate.unlock("let") and slate.unlock("way")
			and slate.unlock("stop") and slate.unlock("when") and slate.unlock("all")
			and slate.unlock("leh") and slate.unlock("tap") and slate.unlock("glow")
			and slate.unlock("from") and slate.unlock("to") and slate.unlock("rot") and slate.unlock("along")
			and slate.unlock("earth") and slate.unlock("place") and slate.unlock("lit") and slate.unlock("moving")
			and slate.unlock("near") and slate.unlock("but") and slate.unlock("or") and slate.unlock("take")
			and slate.unlock("each") and slate.unlock("bind")
			and slate.known.size() == Runes.ALL.size())
	spell("zu let ku begin shu beh zu let end")
	check("let is written once to take a value and again to be it: a loop needs no word of your own",
			not slate.misspelled() and slate.spell().size() == 9
			and slate.spell()[1] == Runes.LET and slate.spell()[7] == Runes.LET)
	check("it is spoken as written", slate.chant() == "zu let ku begin shu beh zu let end")
	spell("let loop ku begin shu beh zu loop end zu loop")
	check("a word that is no rune is a mistake, after let as anywhere", slate.misspelled())
	spell("shu beh")

	print("Evaluator")
	r = Spell.cast(runes("shu"), player, player)
	check("a verb with no argument fizzles", r.fizzled and r.shown.is_empty())
	await look_at_point(Vector3(4.0, 3.0, 5.9))  # bare wall
	r = Spell.cast(runes("shu beh"), player, player)
	check("this, when you point at nothing, is an empty set: the spell goes through and nothing comes of it",
			r.ok() and not r.acted and pulses(r) == 0 and r.spent == 0.0)
	# Aimed at yourself a shove changes nothing, so it can be counted freely.
	r = Spell.cast(runes("shu em"), player, player)
	check("a shove takes all that the fingers held out have: one finger, one mana",
			r.ok() and not r.running and pulses(r) == 1 and r.spent == 1.0 and rings.levels[0] == 0.0)
	r = Spell.cast(runes("shu em"), player, player)
	check("cast again at once, the ring has nothing yet, and the shove comes to nothing without a fizzle",
			r.ok() and pulses(r) == 0 and r.ran_dry)
	await frames(15)
	check("a beat later the ring has a little back: it takes twelve seconds to fill",
			absf(rings.levels[0] - 0.25 / rings.FILL_TIME) < 0.01 and rings.FILL_TIME == 12.0)
	await frames(roundi(rings.FILL_TIME * 60.0))
	check("twelve seconds on it is full again", rings.levels[0] == 1.0)
	strength(0)
	r = Spell.cast(runes("shu em"), player, player)
	check("with no finger held out a shove comes to nothing",
			r.ok() and pulses(r) == 0 and r.ran_dry and r.spent == 0.0)
	strength(5)
	r = Spell.cast(runes("shu em"), player, player)
	check("the counting hand counts in binary: the first and third fingers are five",
			rings.out.slice(0, 4) == [true, false, true, false] and r.spent == 5.0)
	strength(6)
	r = Spell.cast(runes("shu em shu em"), player, player)
	check("a spell shares what it takes evenly over its shoves",
			r.ok() and shares(r) == [3.0, 3.0] and r.spent == 6.0)
	rest()
	r = Spell.cast(runes("em shu"), player, player)
	check("a fizzle keeps what came before it", r.fizzled and r.shown.size() == 1
			and r.shown[0].get("flash") == player)

	print("Room 1: cast this at a statue with no trigger")
	var statue1 = main.get_node("Lessons/Room1Statue")
	var insc1 = statue1.get_node("Inscription")
	var door1 = main.get_node("Lessons/Room1Door")
	var at_tablet := room(1) + Vector3(2.2, 1.0, -4.3)
	check("the first statue carries push this and has no trigger line",
			Array(insc1.runes) == [&"push", &"this"] and statue1.get_node_or_null("Trigger") == null
			and statue1.get_meta(Spell.WATCHING, 0) == 0)
	check("it looks at the door", statue1.indicated() == door1)
	# Walk in from the entrance and across its gaze, up to the door.
	await teleport(room(1) + Vector3(0.0, 1.0, 5.0))
	await walk_north(150)
	await frames(60)
	check("walking through its gaze to the door sets nothing off",
			player.global_position.z < room(1).z - 4.0 and absf(player.global_position.x) < 0.3
			and not door1.is_open())
	await teleport(at_tablet)
	await look_at_point(door1.magic_center())
	spell("zu beh")
	check("the two runes on the tablet make a spell", not slate.misspelled())
	player.cast_now()
	await frames(60)
	check("cast this at the door fizzles, and the door stays shut",
			player.indicated() == door1 and not door1.is_open())
	await look_at_point(writing(statue1))
	check("from the tablet the statue's inscription can be aimed at",
			player.indicated() == insc1 and statue1.indicated() == door1)
	player.read()
	check("read, it has one line: there is no trigger on it", slate._reading.size() == 2)
	slate._reading.clear()
	player.cast_now()
	await frames(90)
	check("cast this at its inscription has the statue shove the door open", door1.is_open())
	check("it has no gem: the shove was paid for by the one finger you hold out",
			statue1.get_node_or_null("Reserve") == null and rings.strength() == 1.0)
	spell("shu beh")

	print("Room 2: a statue shoves you, then push the door")
	var statue2 = main.get_node("Lessons/Room2Statue")
	check("statue carries push this", Array(statue2.get_node("Inscription").runes) == [&"push", &"this"])
	await teleport(room(2) + Vector3(0.0, 1.0, 4.0))
	var east := 0.0
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		east = maxf(east, player.global_position.x)
	hold_forward(false)
	print("    shoved to x = %.2f" % east)
	check("crossing its gaze shoves you away from it", east > 0.4)

	var door2 = main.get_node("Lessons/Room2Door")
	await teleport(room(2) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(door2.magic_center())
	check("player indicates the door", player.indicated() == door2)
	r = Spell.cast(runes("beh"), player, player)
	check("this alone flashes what you look at", r.ok() and r.shown[0].get("flash") == door2)
	r = Spell.cast(runes("em"), player, player)
	check("caster cast by hand flashes you", r.shown[0].get("flash") == player)

	print("  Effects, cast and quote")
	var shut: float = door2.rotation.y
	r = Spell.cast(runes("ku shu beh"), player, player)
	check("a quoted spell does nothing and is no fizzle",
			r.ok() and r.shown.is_empty() and r.spent == 0.0)
	r = Spell.cast(runes("zu shu beh"), player, player)
	check("cast refuses an effect, and the effect is dropped", r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("shu shu beh"), player, player)
	check("a verb refuses an effect", r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("zu beh"), player, player)
	check("cast refuses a thing with nothing written on it", r.fizzled)
	r = Spell.cast(runes("ku shu"), player, player)
	check("quote needs a whole expression", r.fizzled)
	spell("zu shu beh")
	player.cast_now()
	spell("nu shu beh")
	player.cast_now()
	await frames(60)
	check("none of that moved the door", door2.rotation.y == shut)

	rest()
	r = Spell.cast(runes("zu ku shu em"), player, player)
	check("cast quote push is push, and costs no more for its two runes",
			r.ok() and pulses(r) == 1 and r.spent == 1.0)
	rest()
	r = Spell.cast(runes("zu zu ku ku shu em"), player, player)
	check("cast twice undoes quote twice", r.ok() and pulses(r) == 1 and r.spent == 1.0)
	await frames(20)
	r = Spell.cast(runes("shu em shu"), player, player)
	check("a later fizzle keeps what was already done", r.fizzled and pulses(r) == 1)
	r = Spell.cast(runes("zu em"), player, player)
	check("cast refuses the caster: you are not a spell", r.fizzled)
	r = Spell.cast(runes("zu mu"), player, player)
	check("and the origin", r.fizzled)
	spell("zu let ku begin em zu let end")
	check("the rooms keep the pace they were built for: a spell may evaluate thirty-two runes in a beat, and a cast takes no time",
			Spell.paced_by_runes and Spell.BUDGET == 32)
	strength(0)
	r = Spell.cast(slate.spell(), player, player)
	# Three runes to set up, then four a round: seven rounds fit in the first beat.
	check("with your hand a fist, a spell that casts itself runs a beat's worth of runes at once and ends there: nothing keeps it going",
			not r.running and r.ok() and r.ran_dry and r.shown.size() == 7)
	rest()
	r = Spell.cast(slate.spell(), player, player)
	check("with a finger held out, the spell is suspended, and your rings keep it going",
			r.running and r.shown.size() == 7 and rings.feeding() == 1)
	await frames(40)
	print("    rounds in forty frames: %d" % r.shown.size())
	check("a beat later it goes on where it stopped, eight rounds of four runes to a beat",
			r.running and r.ok() and r.shown.size() == 23)
	var newer = Spell.cast(runes("em"), player, player)
	await frames(40)
	check("another cast does not end it", r.running and newer.ok() and not newer.running)
	var stop = Spell.cast(runes("stop em"), player, player)
	await frames(60)
	check("a spell that stops your rings does: they are emptied and the loop ends",
			stop.ok() and not r.running and r.ok() and r.stopped and rings.feeding() == 0)
	await snuff()
	rest()

	print("  Unquote and negate")
	# These only ask whether a shove happened: the rings are filled before each.
	strength(1)
	r = Spell.cast(runes("shu unk em"), player, player)
	check("outside a quote, unquote changes nothing", r.ok() and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("zu ku shu unk em"), player, player)
	check("unquote in a quote is resolved when the quote is made",
			r.ok() and pulses(r) == 1 and r.shown.size() == 2)
	strength(1)
	r = Spell.cast(runes("zu zu ku ku shu unk em"), player, player)
	check("an unquote belongs to the innermost quote", r.ok() and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("zu ku unk ku shu em"), player, player)
	check("unquoting a spell splices it in", r.ok() and pulses(r) == 1)
	r = Spell.cast(runes("ku shu unk shu em"), player, player)
	check("an effect cannot be unquoted", r.fizzled)
	strength(1)
	r = Spell.cast(runes("nu shu em"), player, player)
	check("a shove can be negated", r.ok() and pulses(r) == 1)
	r = Spell.cast(runes("nu em"), player, player)
	check("a thing cannot", r.fizzled)
	r = Spell.cast(runes("nu rit em ku shu beh"), player, player)
	check("nor can writing", r.fizzled)

	var cube2: RigidBody3D = null
	for c in main.get_node("Lessons").get_children():
		if c is RigidBody3D and c.global_position.distance_to(room(2) + Vector3(-2.5, 0.4, -2.5)) < 0.5:
			cube2 = c
	await teleport(room(2) + Vector3(0.0, 1.0, -2.5))
	await look_at_point(cube2.global_position)
	var apart: float = cube2.global_position.distance_to(player.global_position)
	check("the big cube weighs fifty kilograms", Things.mass_of(cube2) == 50.0 and cube2.mass == 50.0)
	strength(1)
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(60)
	var nudged: float = cube2.global_position.distance_to(player.global_position) - apart
	print("    one finger moves the big cube %.2f m" % nudged)
	check("one finger's worth moves it a little", r.ok() and pulses(r) == 1 and nudged > 0.05 and nudged < 0.7)
	cube2.global_position = room(2) + Vector3(-2.5, 0.4, -2.5)
	cube2.linear_velocity = Vector3.ZERO
	await look_at_point(cube2.global_position)
	apart = cube2.global_position.distance_to(player.global_position)
	strength(5)  # a mana for every ten kilograms of it: the speed one finger gives a door
	r = Spell.cast(runes("nu nu shu beh"), player, player)
	await frames(60)
	var further: float = cube2.global_position.distance_to(player.global_position)
	check("negated twice, a shove is a plain shove again, and five moves it much further than one did",
			r.ok() and further > apart + 0.3 and further - apart > nudged * 2.0)
	await look_at_point(cube2.global_position)
	strength(5)
	r = Spell.cast(runes("nu shu beh"), player, player)
	await frames(60)
	var nearer: float = cube2.global_position.distance_to(player.global_position)
	print("    cube from %.2f m away to %.2f m, then back to %.2f m" % [apart, further, nearer])
	check("a negated shove comes straight toward you", r.ok() and nearer < further - 0.3)

	print("  Ways")
	cube2.linear_velocity = Vector3.ZERO
	await frames(40)
	await look_at_point(cube2.global_position)
	strength(5)
	r = Spell.cast(runes("shu beh way beh"), player, player)
	check("a thing at rest has no way to capture", r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("shu em em"), player, player)
	check("a thing is not a way: it is left for the next clause", r.ok() and pulses(r) == 1)
	# Set the cube sliding across your line of sight, then shove it its own way.
	var sideways: Vector3 = Vector3.UP.cross(
			(cube2.global_position - player.global_position).normalized())
	sideways.y = 0.0
	cube2.linear_velocity = sideways.normalized() * 3.0
	await frames(2)
	await look_at_point(cube2.global_position)
	var going: float = cube2.linear_velocity.dot(sideways.normalized())
	strength(5)
	r = Spell.cast(runes("shu beh way beh"), player, player)
	await frames(2)
	print("    going %.2f m/s, then %.2f m/s" % [going, cube2.linear_velocity.dot(sideways.normalized())])
	check("a shove given a thing's own way sends it on its way, not away from you",
			r.ok() and pulses(r) == 1 and cube2.linear_velocity.dot(sideways.normalized()) > going + 1.0)
	cube2.linear_velocity = sideways.normalized() * 3.0
	await frames(2)
	await look_at_point(cube2.global_position)
	strength(1)
	r = Spell.cast(runes("zu ku shu beh unk way beh"), player, player)
	check("unquoted, a way is kept in the spell as it was", r.ok() and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("let way beh shu beh let"), player, player)
	check("a later let after a shove is taken as its way", r.ok() and pulses(r) == 1)
	r = Spell.cast(runes("let beh shu beh let"), player, player)
	check("and fizzles if what it holds is something else", r.fizzled and pulses(r) == 0)
	cube2.linear_velocity = Vector3.ZERO
	await frames(30)

	print("  Begin, let and loops")
	strength(2)
	r = Spell.cast(runes("begin shu em shu em end"), player, player)
	check("begin carries out its clauses in order", r.ok() and pulses(r) == 2 and shares(r) == [1.0, 1.0])
	strength(2)
	r = Spell.cast(runes("zu ku begin shu em shu em end"), player, player)
	check("so a quote can hold more than one clause", r.ok() and pulses(r) == 2)
	strength(1)
	r = Spell.cast(runes("begin shu em"), player, player)
	check("a begin with no end fizzles, after what it did", r.fizzled and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("shu em end"), player, player)
	check("an end with nothing to end fizzles", r.fizzled and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("shu let em"), player, player)
	check("the first let of a spell takes what follows it, and is that", r.ok() and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("let em shu let"), player, player)
	check("a later let takes nothing: it is what the first one took", r.ok() and pulses(r) == 1)
	r = Spell.cast(runes("shu let"), player, player)
	check("a first let with nothing after it to take fizzles", r.fizzled and pulses(r) == 0)
	strength(2)
	r = Spell.cast(runes("begin let em zu ku shu let end shu let"), player, player)
	check("what let holds, it holds to the end of the spell: in a quote cast later, and after it", r.ok() and pulses(r) == 2)
	strength(1)
	r = Spell.cast(runes("zu ku begin let ku shu em zu let end"), player, player)
	check("a quoted spell can hold a shove with let and cast it: the let in it takes when the quote is cast",
			r.ok() and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("begin ku begin let mu end shu let em end"), player, player)
	check("a let in a quote that is never cast takes nothing: the first let carried out is the one that takes",
			r.ok() and pulses(r) == 1)
	strength(1)
	r = Spell.cast(runes("let em let em"), player, player)
	check("there is one let to a spell: a second cannot take another value, so what follows it is its own clause",
			r.ok() and r.shown.size() == 2)

	# A loop of your own, and the rings that keep it going. Three runes set it
	# up and a round is five, so about six rounds fit in a beat.
	strength(3)
	r = Spell.cast(runes("zu let ku begin shu em zu let end"), player, player)
	print("    a loop's shoves in its first beat had: %s" % str(shares(r)))
	check("a quoted spell can cast itself by let: a beat's worth of rounds happen at once, sharing what your fingers have",
			r.running and shares(r).size() == 6 and absf(r.spent - 3.0) < 0.001
			and about(shares(r), [0.5, 0.5, 0.5, 0.5, 0.5, 0.5]))
	var loop_spent: float = r.spent
	await frames(60)
	print("    in the second after: %.1f more" % (r.spent - loop_spent))
	check("every beat after, it has only what has come back into the rings: a forty-eighth part of three a beat",
			r.running and r.ok() and r.spent - loop_spent > 0.6 * 3.0 / rings.FILL_TIME
			and r.spent - loop_spent < 1.4 * 3.0 / rings.FILL_TIME)
	var aside = Spell.cast(runes("shu em"), player, player)
	check("a spell cast beside it shares the same rings: it gets what is in them just then", aside.ok() and aside.spent <= 3.0)
	var nested = Spell.cast(runes("zu let ku begin zu let shu em end"), player, player)
	check("a spell that casts itself before it is done nests, a beat's worth at a time",
			nested.running and not nested.fizzled)
	await frames(120)
	check("until it is nested too deep and fizzles, with nothing shoved",
			nested.fizzled and not nested.running and pulses(nested) == 0)
	check("and the loop went on beside it", r.running and r.ok())
	var other_loop = Spell.cast(runes("zu let ku begin shu em zu let end"), player, player)
	await frames(20)
	check("a second loop goes on beside the first", other_loop.running and r.running and rings.feeding() == 2)
	rings.hold_out(1, false)
	loop_spent = r.spent + other_loop.spent
	await frames(60)
	print("    two loops on one finger had %.1f between them in a second" % (r.spent + other_loop.spent - loop_spent))
	check("with a finger curled they go on, on what is left: what comes back into the one ring, shared between the two",
			r.running and other_loop.running and r.spent + other_loop.spent - loop_spent > 0.5 / rings.FILL_TIME
			and r.spent + other_loop.spent - loop_spent < 1.5 / rings.FILL_TIME)
	await press(KEY_F)
	await press(KEY_F)
	check("F twice makes a fist, by way of the open hand", rings.strength() == 0.0)
	await frames(20)
	check("clenching your hand into a fist ends every lasting spell of yours, without a fizzle",
			not r.running and not other_loop.running and r.ok() and other_loop.ok() and r.ran_dry
			and other_loop.ran_dry and rings.feeding() == 0)
	rest()
	r = Spell.cast(runes("zu let ku begin shu em zu let end"), player, player)
	await frames(20)
	await snuff()
	check("snuffing your rings ends one too", not r.running and r.stopped and rings.feeding() == 0)
	rest()
	# A spell that does not loop but is longer than a beat's worth lasts too.
	var long_spell: Array[StringName] = []
	for i in 40:
		long_spell.append(Runes.CASTER)
	strength(0)
	r = Spell.cast(long_spell, player, player)
	check("a spell of forty runes is cut off after thirty-two if your hand is a fist",
			not r.running and r.ran_dry and r.shown.size() == 32)
	rest()
	r = Spell.cast(long_spell, player, player)
	check("with a finger out it is suspended there", r.running and r.shown.size() == 32)
	await frames(20)
	check("and finishes a beat later",
			not r.running and r.ok() and not r.ran_dry and r.shown.size() == 40 and rings.feeding() == 0)
	rest()

	# Many lasting spells on one gem: that of the second room's statue,
	# which keeps the statue's own trigger going already.
	var gem_many = statue2.get_node("Reserve")
	var loops := []
	for i in 7:
		loops.append(Spell.cast(runes("zu let ku zu let"), player, statue2))
	var ninth = Spell.cast(runes("zu let ku zu let"), player, statue2)
	check("a gem keeps eight lasting spells going at once and no more: here its trigger and seven loops",
			ninth.fizzled and gem_many.feeding() == 8)
	var passing = Spell.cast(runes("mu"), player, statue2)
	check("a spell that does not last needs no keeping: it still goes through", passing.ok() and not passing.running)
	await frames(60)
	var all_fed := true
	for loop in loops:
		all_fed = all_fed and loop.running
	check("all seven go on", all_fed)
	gem_many.snuff()
	await frames(30)
	all_fed = false
	for loop in loops:
		all_fed = all_fed or loop.running
	check("snuffed, all of them end, the trigger too", not all_fed and gem_many.feeding() == 0
			and statue2.get_meta(Spell.WATCHING, 0) == 0)
	Spell.cast(statue2.get_node("Trigger").runes, statue2, statue2)
	await frames(5)
	check("the statue's carved line, cast by the statue, arms it again", statue2.get_meta(Spell.WATCHING, 0) == 1)

	print("  Reserves")
	r = Spell.cast(runes("shu em"), player, door2)
	check("a thing with no reserve can cast, but its shoves come to nothing",
			r.ok() and pulses(r) == 0 and r.ran_dry and r.spent == 0.0)
	r = Spell.cast(runes("zu let ku zu let"), player, door2)
	check("and nothing keeps a loop from it going past its first beat", not r.running and r.ran_dry and r.ok())
	await look_at_point(door2.magic_center())
	r = Spell.cast(runes("stop beh"), player, player)
	check("stopping a thing with no reserve fizzles", r.fizzled)
	var gem2 = statue2.get_node("Reserve")
	await frames(30)
	# A statue shoving itself changes nothing, so that can be counted freely too.
	r = Spell.cast(runes("shu mu"), player, statue2)
	check("a statue's shove has all its gem holds: what shoves a person", r.ok() and r.spent == 8.0 and gem2.limit == 8.0)
	r = Spell.cast(runes("shu mu"), player, statue2)
	check("its gem is empty right after", r.ok() and r.ran_dry and gem2.level < 1.0)
	await frames(20)
	check("and full again a beat later", gem2.level == gem2.limit)
	gem2.level = 3.0
	r = Spell.cast(runes("shu mu"), player, statue2)
	check("a gem that is part full gives what it has", r.ok() and r.spent > 2.9 and r.spent < 3.6)
	await frames(30)

	print("  Mana is energy")
	# A statue's shove at you, read off before you have moved: how fast it
	# sends you, from rest, already going its way, and coming against it.
	await teleport(room(2) + Vector3(0.0, 1.0, -2.5))
	var shove_way: Vector3 = (player.global_position - statue2.magic_center()).normalized()
	var shoved_by := func(mana: float, already: float, spell_text: String) -> float:
		player.velocity = Vector3.ZERO
		player.knock = shove_way * already
		player._knock_moved = Vector3.ZERO
		player.velocity.y = shove_way.y * already
		player.knock.y = 0.0
		gem2.level = mana
		Spell.cast(runes(spell_text), player, statue2)
		var now: Vector3 = Vector3(player.knock.x, player.velocity.y, player.knock.z)
		player.knock = Vector3.ZERO
		player.velocity = Vector3.ZERO
		return now.dot(shove_way)
	var e_full: float = shoved_by.call(8.0, 0.0, "shu em")
	var e_quarter: float = shoved_by.call(2.0, 0.0, "shu em")
	var e_double: float = shoved_by.call(8.0, 0.0, "shu em shu em")
	var e_going: float = shoved_by.call(8.0, 6.0, "shu em")
	var e_against: float = shoved_by.call(8.0, -8.0, "shu em")
	var e_against_fast: float = shoved_by.call(8.0, -10.0, "shu em")
	var e_against_slow: float = shoved_by.call(8.0, -4.0, "shu em")
	print("    from rest with 8: %.2f m/s; with 2: %.2f; with 8 over two shoves: %.2f" % [e_full, e_quarter, e_double])
	print("    already going 6 its way: %.2f; coming at 8: %.2f; at 10: %.2f; at 4: %.2f"
			% [e_going, e_against, e_against_fast, e_against_slow])
	check("a mana for every ten kilograms of you sends you off at the speed of an ordinary shove", absf(e_full - 8.0) < 0.01)
	check("a quarter of the mana gives half the speed: mana is energy, and energy goes by the square of speed",
			absf(e_quarter - 4.0) < 0.01)
	check("two shoves at one thing in one spell add up in energy, not in speed: splitting a shove gains nothing",
			absf(e_double - 8.0) < 0.01)
	check("a thing already going that way gains less speed from the same mana: from 6 to 10, not to 14",
			absf(e_going - 10.0) < 0.01)
	check("a shove against a thing's motion spends itself stopping it: coming at 8, the same 8 mana brings it to rest",
			absf(e_against) < 0.01)
	check("coming faster it is only slowed, and coming slower it is sent back with what is left",
			absf(e_against_fast + 6.0) < 0.01 and absf(e_against_slow - sqrt(48.0)) < 0.01)
	gem2.level = gem2.limit
	await teleport(room(2) + Vector3(0.0, 1.0, -2.5))
	await frames(30)

	print("  Tap")
	# Aimed at yourself a shove changes nothing, so what it had can be counted.
	await teleport(room(2) + Vector3(0.0, 1.0, -2.5))
	await look_at_point(statue2.magic_center())
	check("the statue can be pointed at from out of its gaze", player.indicated() == statue2
			and statue2.indicated() != player)
	strength(1)
	r = Spell.cast(runes("tap beh shu em"), player, player)
	var taps: Array = r.shown.filter(func(what): return what.has("tap"))
	check("tap adds a thing's gem to what you shove with: one finger and the statue's eight",
			r.ok() and r.spent == 9.0 and gem2.level == 0.0 and rings.levels[0] == 0.0)
	check("the gem that gave shows it, and how much", taps.size() == 1 and taps[0]["drawn"] == 8.0
			and taps[0]["tap"][0].distance_to(gem2.global_position) < 0.01)
	check("tapping ends nothing: the statue's trigger is still on it",
			statue2.get_meta(Spell.WATCHING, 0) == 1 and gem2.feeding() == 1)
	r = Spell.cast(runes("tap beh shu em"), player, player)
	check("tapped again at once, there is nothing in it yet", r.ok() and r.ran_dry and r.spent == 0.0)
	await frames(20)
	check("a beat later the gem is full again", gem2.level == gem2.limit)
	strength(2)
	r = Spell.cast(runes("tap beh shu em shu em"), player, player)
	check("tap covers the one expression after it: the second shove has only its share of your fingers",
			r.ok() and shares(r) == [9.0, 1.0])
	await frames(20)
	strength(2)
	r = Spell.cast(runes("tap beh begin shu em shu em end"), player, player)
	check("with begin it covers several, and each reserve is shared over them", r.ok() and shares(r) == [5.0, 5.0])
	await frames(20)
	strength(1)
	r = Spell.cast(runes("nu tap beh shu em"), player, player)
	check("what tap gives back is the shove, to be negated like any other", r.ok() and r.spent == 9.0)
	await frames(20)
	strength(1)
	r = Spell.cast(runes("zu ku tap beh shu em"), player, player)
	check("a tap can be quoted and cast", r.ok() and r.spent == 9.0)
	await frames(20)
	await look_at_point(writing(statue2))
	strength(1)
	r = Spell.cast(runes("tap beh shu em"), player, player)
	check("pointed at an inscription, it is the gem of the thing that inscription is on",
			player.indicated() == statue2.get_node("Inscription") and r.ok() and r.spent == 9.0)
	await frames(20)
	strength(3)
	r = Spell.cast(runes("tap em shu em"), player, player)
	check("tapping your own rings adds nothing: they pay already", r.ok() and r.spent == 3.0)
	await look_at_point(door2.magic_center())
	strength(1)
	r = Spell.cast(runes("tap beh shu em"), player, player)
	check("a thing with no reserve adds nothing either, and that is no fizzle",
			player.indicated() == door2 and r.ok() and r.spent == 1.0)
	r = Spell.cast(runes("tap ku em shu em"), player, player)
	check("a spell has no reserve to tap: that fizzles", r.fizzled)
	r = Spell.cast(runes("tap beh"), player, player)
	check("tap with nothing to do fizzles", r.fizzled)
	await frames(20)
	var two_statues: Array[Node3D] = [statue2, main.get_node("Lessons/Room3Statue")]
	var tap_both: Array[StringName] = [Runes.TAP, Runes.mark_all(two_statues), Runes.PUSH, Runes.CASTER]
	strength(1)
	r = Spell.cast(tap_both, player, player)
	taps = r.shown.filter(func(what): return what.has("tap"))
	check("a set of things is tapped all at once: two statues' gems and your finger make seventeen",
			r.ok() and r.spent == 17.0 and taps.size() == 2)
	r = Spell.cast(runes("zu beh em"), player, player)
	check("cast no longer takes a thing to draw on: what follows it is a clause of its own",
			r.fizzled and r.shown.size() == 1 and r.shown[0].get("flash") == door2)
	await frames(30)
	rest()

	print("  A trigger of your own")
	await look_at_point(Vector3(4.0, 3.0, 5.9))  # bare wall
	strength(0)
	r = Spell.cast(runes("when shu beh"), player, player)
	check("with your hand a fist, nothing keeps a trigger: none is left, and that is no fizzle",
			r.ok() and not r.acted and player.get_meta(Spell.WATCHING, 0) == 0)
	rest()
	r = Spell.cast(runes("when shu beh"), player, player)
	check("with a finger out, when leaves a trigger on you, kept by your rings, and the spell is over at once",
			r.ok() and not r.running and player.get_meta(Spell.WATCHING, 0) == 1 and rings.feeding() == 1)
	await frames(30)
	var cube_at: Vector3 = cube2.global_position
	strength(5)  # a mana for every ten kilograms of the cube
	await look_at_point(cube2.global_position)
	await frames(40)
	check("after that, the next thing you look at is shoved, with what your fingers have",
			cube2.global_position.distance_to(cube_at) > 0.3)
	rings.count(0)
	await frames(3)
	check("clenching your fist removes the trigger", player.get_meta(Spell.WATCHING, 0) == 0)
	rest()
	r = Spell.cast(runes("when shu beh"), player, player)
	await frames(3)
	await snuff()
	check("and so does snuffing your rings", r.ok() and player.get_meta(Spell.WATCHING, 0) == 0)
	rest()
	cube_at = cube2.global_position
	await look_at_point(Vector3(4.0, 3.0, 5.9))
	await look_at_point(cube2.global_position)
	await frames(40)
	check("and looking at things does nothing again",
			cube2.global_position.distance_to(cube_at) < 0.05)
	await teleport(room(2) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(door2.magic_center())

	r = Spell.cast(runes("zu zu ku shu beh"), player, player)
	var path: Array = r.shown[1].get("pulse", []) if r.shown.size() > 1 else []
	check("the inner cast happens though the outer one fizzles",
			r.fizzled and pulses(r) == 1 and path.size() == 2
			and path[0].distance_to(player.global_position) < 0.1
			and path[1].distance_to(door2.magic_center()) < 0.6)
	await frames(90)
	check("so the door opens", door2.is_open())

	print("  Sets")
	var set_cubes: Array = main.get_node("Lessons").find_children("*", "RigidBody3D", true, false).filter(
			func(c): return c.global_position.distance_to(room(2)) < 9.0)
	check("the room has two cubes to try sets on", set_cubes.size() == 2)
	var near_cube = set_cubes[0]
	var far_cube = set_cubes[1]
	var lay_out := func() -> void:
		near_cube.global_position = room(2) + Vector3(-1.0, 0.5, 0.0)
		far_cube.global_position = room(2) + Vector3(1.5, 0.5, -2.5)
		for cube in set_cubes:
			cube.linear_velocity = Vector3.ZERO
			cube.angular_velocity = Vector3.ZERO
		await frames(30)
		await look_at_point(far_cube.global_position)
	await teleport(room(2) + Vector3(0.0, 1.0, 3.0))
	await lay_out.call()
	check("cubes are one kind of thing, a door is another, and a carved trigger line is not a slot's kind",
			Things.kind_of(near_cube) == Things.kind_of(far_cube)
			and Things.kind_of(near_cube) != Things.kind_of(door2)
			and Things.kind_of(statue2.get_node("Inscription")) != Things.kind_of(statue2.get_node("Trigger")))
	check("the far cube is the one pointed at", player.indicated() == far_cube)
	strength(10)
	r = Spell.cast(runes("shu all beh"), player, player)
	var shoved: Array = r.shown.filter(func(what): return what.has("pulse"))
	check("all this is every cube in sight: each is shoved, the nearest first, with an equal share of what you have",
			r.ok() and r.acted and shoved.size() == 2 and shares(r) == [5.0, 5.0]
			and shoved[0]["pulse"][1].distance_to(player.global_position)
			< shoved[1]["pulse"][1].distance_to(player.global_position))
	await frames(60)
	check("both moved", near_cube.global_position.distance_to(room(2) + Vector3(-1.0, 0.5, 0.0)) > 0.5
			and far_cube.global_position.distance_to(room(2) + Vector3(1.5, 0.5, -2.5)) > 0.5)
	await lay_out.call()
	r = Spell.cast(runes("shu all em"), player, player)
	check("all never holds the one it is cast from: all like you is nobody", r.ok() and pulses(r) == 0)
	strength(10)
	r = Spell.cast(runes("zu ku shu unk all beh"), player, player)
	check("an unquoted set is those particular things, and a spell holding it acts on each",
			r.ok() and pulses(r) == 2)
	await frames(60)
	var both: Array[Node3D] = [near_cube, far_cube]
	var none: Array[Node3D] = []
	check("a set is written as one mark, an empty one too",
			Runes.is_mark(Runes.mark_all(both)) and Runes.marked_all(Runes.mark_all(both)) == both
			and Runes.is_mark(Runes.mark_all(none)) and Runes.marked_all(Runes.mark_all(none)).is_empty()
			and Runes.marked(Runes.mark_all(both)) == near_cube)
	await lay_out.call()
	r = Spell.cast(runes("way all beh"), player, player)
	check("way wants one thing: a set of two fizzles", r.fizzled)
	r = Spell.cast(runes("all ku em"), player, player)
	check("all wants things: a spell is of no kind", r.fizzled)
	r = Spell.cast(runes("zu all beh"), player, player)
	check("cast still wants inscriptions: a set of cubes fizzles", r.fizzled)
	strength(1)
	r = Spell.cast(runes("shu all beh"), player, player)
	await frames(40)
	check("on one finger each of the two gets half a mana, whatever it weighs",
			r.ok() and not r.running and shares(r) == [0.5, 0.5])
	rest()
	await look_at_point(Vector3(4.0, 3.0, 5.9))  # bare wall
	r = Spell.cast(runes("shu beh shu em"), player, player)
	check("after a verb that found nothing the spell goes on, and its one shove gets it all",
			r.ok() and pulses(r) == 1 and shares(r) == [1.0])
	r = Spell.cast(runes("zu beh"), player, player)
	check("cast on nothing casts nothing, and is no fizzle", r.ok() and not r.acted)
	spell("shu beh")
	player.cast_now()
	check("the book shows a spell that went through and did nothing in its own pale colour",
			slate._cast_color == slate.NOTHING_COLOR)
	await frames(40)
	await look_at_point(far_cube.global_position)
	strength(0)
	player.cast_now()
	check("and the same for a shove at something with no finger held out",
			player.indicated() == far_cube and slate._cast_color == slate.NOTHING_COLOR)
	await frames(40)
	rest()
	player.cast_now()
	check("with a finger out it is lit", slate._cast_color == slate.LIT_COLOR)
	await frames(40)

	print("  Saying a spell")
	var door3 = main.get_node("Lessons/Room3Door")
	var wall3 := room(3) + Vector3(4.0, 3.0, 5.9)
	await teleport(room(3) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(door3.magic_center())
	spell("nu shu beh")
	player.cast()
	check("a spell is said a rune at a time, and the book shows which",
			player.saying == 0 and slate._saying == 0)
	await frames(60)
	check("nothing happens until the last rune is said",
			player.saying == 2 and door3.rotation.y == 0.0)
	player.cast()
	await frames(90)
	check("casting again breaks it off with nothing done",
			player.saying == -1 and slate._saying == -1 and door3.rotation.y == 0.0)
	player.cast()
	await frames(30)
	player.select(0)
	await frames(90)
	check("so does readying a spell", player.saying == -1 and door3.rotation.y == 0.0)
	player.cast()
	await look_at_point(wall3)
	await until_said()
	await frames(60)
	check("this is what you point at when the spell has been said: at nothing, nothing comes of it",
			player.last_cast.ok() and not player.last_cast.acted and door3.rotation.y == 0.0)
	# The other way about: looking away while it is said, and at the door at the end.
	spell("nu shu beh em")
	await look_at_point(wall3)
	var began := Engine.get_physics_frames()  # game time: the run may go faster than the clock
	rest()  # each of these is said with the ring full: in play you would wait for it
	player.cast()
	await until_saying(3)
	check("the door has not moved yet", door3.rotation.y == 0.0)
	await look_at_point(door3.magic_center())
	await until_said()
	print("    four runes took %.2f s to say" % ((Engine.get_physics_frames() - began) / 60.0))
	await frames(90)
	check("what you point at when the last rune has been said is what the spell acts on, wherever you looked before",
			player.last_cast.ok() and door3.is_open())
	# let0 ku1 shu2 beh3 zu4 let5: the quote is cast at the end.
	spell("let ku shu beh zu let")
	check("a spell that holds a quote with let can be said", not slate.misspelled())
	await look_at_point(door3.magic_center())
	rest()
	player.cast()
	await until_saying(4)
	await look_at_point(wall3)
	await until_said()
	check("the same holds for a this inside a quote: looked at as it was said, not at the end, it is nothing",
			player.last_cast.ok() and not player.last_cast.acted)
	rest()
	player.cast()
	await until_saying(4)
	await look_at_point(door3.magic_center())
	await until_said()
	check("and looked at at the end, it is that", player.last_cast.ok() and player.last_cast.acted)
	check("each rune is said by the name it goes by, let both times",
			Array(player.said) == ["let", "ku", "shu", "beh", "zu", "let"])
	check("a rune can be given a long name", slate.rename(&"negate", "Abracadabra"))
	spell("abracadabra shu em")
	var long_frames := int(Voice.time_of("abracadabra") * 60.0)
	var short_frames := int(Voice.time_of("shu") * 60.0)
	var frame_began := Engine.get_physics_frames()
	player.cast()
	await until_saying(1)
	var first_rune := int(Engine.get_physics_frames() - frame_began)
	await until_saying(2)
	var second_rune := int(Engine.get_physics_frames() - frame_began) - first_rune
	await until_said()
	print("    abracadabra %d frames, shu %d frames, the spell %d" % [first_rune, second_rune,
			Engine.get_physics_frames() - frame_began])
	check("a rune takes as long as its name takes to say: a long name is slower than a short one",
			absi(first_rune - long_frames) <= 2 and absi(second_rune - short_frames) <= 2
			and long_frames > short_frames + 20)
	check("a renamed rune is said by its new name", Array(player.said) == ["abracadabra", "shu", "em"]
			and player.last_cast.ok())
	check("no name is over in no time", Voice.time_of("") >= Voice.SHORTEST and Voice.time_of("a") >= Voice.SHORTEST)
	# How a name's length is learned, with the voice's reports played by hand:
	# a name is being said silently while a word said out loud is still sounding.
	Voice._learning = "zzz"
	Voice._learning_id = 9001
	Voice._started = -1
	Voice._cold = false
	Voice._aloud[9000] = Time.get_ticks_msec()
	Voice._on_ended(9000)
	check("the end of a word said out loud is not taken for the end of a name being learned",
			not Voice.knows("zzz") and Voice._learning == "zzz" and Voice._aloud.is_empty())
	Voice._on_started(9001)
	OS.delay_msec(40)
	Voice._on_ended(9001)
	check("the name's own end is, and gives its length",
			Voice.knows("zzz") and Voice.length_of("zzz") >= 0.03 and Voice.length_of("zzz") < 0.5
			and Voice._learning == "")
	Voice._learning = "zzz"
	Voice._learning_id = 9002
	Voice._on_cut_off(9002)
	check("a name cut off while being learned goes back in line", Voice._learning == "" and "zzz" in Voice._waiting)
	Voice._waiting.erase("zzz")
	# The silence a voice leaves after a word, from the probe said once and twice.
	check("a voice that has not said the probe is taken to leave the usual silence",
			absf(Voice.tail() - (Voice.TAIL)) < 0.001 and absf(Voice.time_of("zzz") - (Voice.SHORTEST)) < 0.001)
	Voice._lengths[Voice._key("zzz")] = 1.4
	check("a learned name takes the time the voice is busy with it, less that silence",
			absf(Voice.time_of("zzz") - (1.4 - Voice.TAIL)) < 0.001)
	Voice._lengths[Voice._key(Voice.PROBE)] = 1.9   # wait 0.1, the word 0.9 with its stretch, silence 0.9
	Voice._lengths[Voice._key(Voice.TWICE)] = 2.7   # and one more word of 0.8
	check("a voice that leaves a long silence has it measured: once, less the one word more that twice takes",
			absf(Voice.tail() - (1.9 - 0.8 - Voice.STRETCH)) < 0.001)
	Voice._leads[Voice._key(Voice.PROBE)] = 0.1
	check("the wait before the word is not silence after it",
			absf(Voice.tail() - (0.9)) < 0.001 and absf(Voice.time_of("zzz") - (0.5)) < 0.001)
	check("a name not yet learned is still guessed from its letters, whatever the voice",
			absf(Voice.time_of("shu") - (0.42 + 0.065 * 3.0 - Voice.TAIL)) < 0.001)
	Voice._lengths[Voice._key(Voice.TWICE)] = 9.0
	check("a measure that makes no sense leaves no silence, and none makes a name over in no time",
			absf(Voice.tail() - (0.0)) < 0.001 and absf(Voice.time_of("zzz") - (1.4)) < 0.001)
	for learned: String in ["zzz", Voice.PROBE, Voice.TWICE]:
		Voice._lengths.erase(Voice._key(learned))
	Voice._leads.erase(Voice._key(Voice.PROBE))
	check("and the rune takes its name back", slate.rename(&"negate", "nu"))
	await said_yourself()
	spell("shu beh")
	await frames(30)

	print("Room 3: a statue yanks you, then the door comes toward you")
	var statue3 = main.get_node("Lessons/Room3Statue")
	check("statue carries negate push this",
			Array(statue3.get_node("Inscription").runes) == [&"negate", &"push", &"this"])
	await teleport(room(3) + Vector3(0.0, 1.0, 5.0))
	var west := 0.0
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		west = minf(west, player.global_position.x)
	hold_forward(false)
	print("    yanked to x = %.2f (statue at %.2f)" % [west, statue3.global_position.x])
	check("crossing its gaze yanks you toward it", west < -1.5)
	check("its door, opened a moment ago by the negated shove, swings toward you",
			door3.is_open())

	print("Room 4: a statue that writes")
	var statue4 = main.get_node("Lessons/Room4Statue")
	var plate4 = main.get_node("Lessons/Room4Plate")
	var pinsc4 = plate4.get_node("Inscription")
	check("statue carries inscribe this quote push this",
			Array(statue4.get_node("Inscription").runes)
			== [&"inscribe", &"this", &"quote", &"push", &"this"])
	check("it stares at a plate it has left blank",
			Things.host_of(statue4.indicated()) == plate4 and pinsc4.runes.is_empty())
	await teleport(room(4) + Vector3(-2.5, 1.0, 0.0))
	check("in its gaze it sees you instead, and has nothing to write on",
			statue4.indicated() == player and pinsc4.runes.is_empty())
	await teleport(room(4) + Vector3(-2.5, 1.0, 3.0))
	check("when you leave, it sees the plate anew and writes push this on it",
			Array(pinsc4.runes) == [&"push", &"this"])
	pinsc4.runes.clear()
	await teleport(room(4) + Vector3(0.0, 1.0, 3.0))
	await walk_north(60)
	print("    walked to %s" % player.global_position)
	check("walking across the blank plate is enough to get it written",
			Array(pinsc4.runes) == [&"push", &"this"] and not on_ledge(2.5))
	await teleport(room(4) + Vector3(0.0, 1.0, 3.0))
	await walk_north(240)
	print("    ends at %s" % player.global_position)
	check("the written plate launches you onto the ledge", on_ledge(2.5))
	await teleport(room(4) + Vector3(0.0, 3.5, -3.0))
	await look_at_point(main.get_node("Lessons/Room4Door").magic_center())
	r = Spell.cast(runes("rit beh ku shu beh"), player, player)
	check("writing on a door fizzles: it has nowhere to write", r.fizzled and pulses(r) == 1)
	spell("shu beh")
	player.cast_now()
	await frames(90)
	check("door on the ledge opens", main.get_node("Lessons/Room4Door").is_open())

	print("Room 5: write on a plate yourself")
	var plate = main.get_node("Lessons/Room5Plate")
	var pinsc = plate.get_node("Inscription")
	await teleport(room(5) + Vector3(0.0, 1.0, 3.0))
	await look_at_point(plate.magic_center())
	check("player indicates the plate", player.target == plate)
	check("it starts blank", pinsc.runes.is_empty())
	await inscribe("shu beh")
	check("push this is written on it", pinsc.runes.size() == 2)
	await walk_north(240)
	print("    ends at %s" % player.global_position)
	check("the plate launches you onto the ledge", on_ledge(2.5))
	var cube5: RigidBody3D = null
	for c in main.get_node("Lessons").get_children():
		if c is RigidBody3D and absf(c.global_position.z - room(5).z) < 5.0:
			cube5 = c
	cube5.global_position = plate.global_position + Vector3(0, 1.0, 0)
	cube5.linear_velocity = Vector3.ZERO
	var top := 0.0
	for i in 120:
		await physics_frame
		top = maxf(top, cube5.global_position.y)
	print("    cube peak %.2f" % top)
	check("the plate launches a cube that lands on it", top > 2.0)
	# Jumping as the plate launches you: energies add, so the heights do.
	cube5.global_position = room(5) + Vector3(-3.0, 0.5, 2.0)  # off the plate
	cube5.linear_velocity = Vector3.ZERO
	await teleport(room(5) + Vector3(3.0, 1.0, 3.0))
	await frames(40)
	player.global_position = plate.global_position + Vector3(0.0, 1.0, 0.0)
	player.velocity = Vector3(0.0, 4.5, 0.0)
	var jump_peak := 0.0
	for i in 150:
		await physics_frame
		jump_peak = maxf(jump_peak, player.global_position.y)
	print("    jumping as the plate launches you: feet reach %.2f m%s" % [jump_peak - 0.9, capped(jump_peak)])
	check("a jump and a launch together reach about the height of the one on top of the other, not far beyond",
			jump_peak - 0.9 > 3.6 and jump_peak - 0.9 < 4.8)
	var door5 = main.get_node("Lessons/Room5Door")
	await teleport(room(5) + Vector3(0.0, 3.5, -3.0))
	await look_at_point(door5.magic_center())
	spell("nu shu beh")
	player.cast_now()
	await frames(90)
	check("door on the ledge opens toward you", door5.is_open())

	var low := 2.0
	var high := 4.5
	var draw_this := [&"negate", &"push", &"this"]
	var draw_caster := [&"negate", &"push", &"caster"]
	var pen_spell := [&"inscribe", &"this", &"quote", &"negate", &"push", &"this"]
	var beside := Vector3(-2.0, 1.0, -1.4)  # in reach of a ledge statue, out of its gaze
	var under := Vector3(-3.0, 1.0, -1.2)   # close underneath it
	var across := Vector3(2.0, 1.0, 2.0)

	print("Room 6: write on a blank statue, one rune more")
	var statue6 = main.get_node("Lessons/Room6Statue")
	var insc6 = statue6.get_node("Inscription")
	await teleport(room(6) + across)
	await look_at_point(chest(statue6))
	check("player indicates the statue", player.target == statue6)
	check("statue starts blank with three sockets and sees nothing",
			insc6.runes.is_empty() and insc6.sockets == 3 and statue6.indicated() == null)
	r = Spell.cast(runes("rit beh ku nu shu beh"), player, player)
	var reach: Array = r.shown.back().get("pulse", [])
	check("from across the room inscribe falls short, four metres out",
			r.fizzled and insc6.runes.is_empty() and reach.size() == 2
			and absf(reach[0].distance_to(reach[1]) - Spell.INSCRIBE_RANGE) < 0.01)
	await teleport(room(6) + beside)
	await look_at_point(chest(statue6))
	check("from beside the ledge the statue is in reach, and does not see you",
			player.target == statue6 and statue6.indicated() == null)
	r = Spell.cast(runes("rit beh ku nu nu shu beh"), player, player)
	check("four runes do not fit three sockets, and the spell fizzles",
			r.fizzled and pulses(r) == 1 and insc6.runes.is_empty())
	r = Spell.cast(runes("rit beh nu shu beh"), player, player)
	check("inscribe refuses a spell that is not quoted", r.fizzled and pulses(r) == 0)
	r = Spell.cast(runes("rit ku nu shu beh beh"), player, player)
	check("inscribe wants the thing first", r.fizzled and insc6.runes.is_empty())
	r = Spell.cast(runes("rit beh ku nu shu"), player, player)
	check("a spell with a piece missing is not written", r.fizzled and insc6.runes.is_empty())
	r = Spell.cast(runes("ku rit beh ku nu shu beh"), player, player)
	check("quoted, inscribe writes nothing", r.ok() and insc6.runes.is_empty())
	await look_at_point(statue6.get_node("Trigger").global_position)
	r = Spell.cast(runes("rit beh ku shu beh"), player, player)
	check("aimed at its carved trigger line, inscribe still writes in the statue's free slot",
			player.indicated() == statue6.get_node("Trigger") and r.ok()
			and Array(insc6.runes) == [&"push", &"this"]
			and Array(statue6.get_node("Trigger").runes).size() == 3)
	insc6.runes.clear()
	insc6._redraw()
	await look_at_point(chest(statue6))
	await inscribe("nu shu beh")
	await frames(3)
	check("negate push this is written on it", Array(insc6.runes) == draw_this)
	await set_off()
	await frames(60)
	check("set off while it sees nothing, it does nothing", not on_ledge(low))
	await teleport(room(6) + Vector3(-3.0, 1.0, 2.5))
	await frames(60)
	check("its gaze does not reach out into the room",
			statue6.indicated() == null and not on_ledge(low))
	await teleport(room(6) + under)
	var peak := 0.0
	for i in 150:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	print("    peak %.2f, ends at %s" % [peak, player.global_position])
	check("stepping into its gaze under the ledge lifts you onto it", on_ledge(low))
	var door6 = main.get_node("Lessons/Room6Door")
	await teleport(room(6) + Vector3(0.0, low + 1.0, -4.0))
	await look_at_point(door6.magic_center())
	spell("shu beh")
	player.cast_now()
	await frames(90)
	check("door on the ledge opens", door6.is_open())

	print("Room 8: cast")
	var statue8 = main.get_node("Lessons/Room8Statue")
	var insc8 = statue8.get_node("Inscription")
	check("statue carries negate push caster", Array(insc8.runes) == draw_caster)
	await teleport(room(8) + across)
	await look_at_point(chest(statue8))
	check("player indicates the statue", player.indicated() == statue8.get_node("Inscription"))
	check("it stares at the sky and sees nothing", statue8.indicated() == null)
	r = Spell.cast(runes("rit beh ku shu beh"), player, player)
	check("it is carved in: writing on it fizzles", r.fizzled and Array(insc8.runes) == draw_caster)
	await look_at_point(main.get_node("Lessons/Room8Door").magic_center())
	await set_off()
	await frames(60)
	check("cast this at the door only fizzles", player.global_position.distance_to(room(8) + across) < 0.5)
	await look_at_point(statue8.magic_center())
	r = Spell.cast(runes("zu beh"), player, player)
	await frames(60)
	check("cast this at the statue's head fizzles too: only its inscription can be cast",
			player.indicated() == statue8 and r.fizzled
			and player.global_position.distance_to(room(8) + across) < 0.5)
	await look_at_point(chest(statue8))
	var far: float = player.global_position.distance_to(statue8.global_position)
	rest()
	await set_off()
	await frames(90)
	print("    with one finger, tugged from %.2f m to %.2f m" % [far, player.global_position.distance_to(statue8.global_position)])
	check("cast this at its inscription with one finger out only tugs at you: whoever casts a spell pays for it",
			not on_ledge(low) and player.global_position.distance_to(statue8.global_position) > far - 1.0
			and player.global_position.distance_to(statue8.global_position) < far - 0.02)
	await teleport(room(8) + across)
	await look_at_point(chest(statue8))
	strength(8)
	await set_off()
	await frames(90)
	print("    with eight, dragged from %.2f m to %.2f m" % [far, player.global_position.distance_to(statue8.global_position)])
	check("with eight held out, from across the room it drags you toward it",
			not on_ledge(low) and player.global_position.distance_to(statue8.global_position) < far - 2.5)
	for start in [under, beside]:
		await teleport(room(8) + start)
		await look_at_point(chest(statue8))
		strength(8)
		await set_off()
		await frames(150)
		check("from underneath at %s it brings you up" % start, on_ledge(low))
	# How much is gained by a second cast on top of the first. Measured, not
	# checked: it is what the pace of speaking has to be judged by.
	print("  Piling one cast on another")
	# Without its trigger, so that nothing but the casts counted here moves you.
	statue8.get_node("Reserve").snuff()
	await frames(5)
	check("snuffed, the statue is disarmed for the measurement", statue8.get_meta(Spell.WATCHING, 0) == 0)
	for way in ["once, spoken", "twice, at once and a second later (the rule before)",
			"twice, spoken one after the other"]:
		strength(8)
		await teleport(room(8) + under)
		await look_at_point(chest(statue8))
		slate.write(1, "zu beh")
		slate.select(1)
		peak = 0.0
		var casts := 1 if way.begins_with("once") else 2
		for n in casts:
			if way.contains("rule before"):
				player.cast_now()
				for i in (60 if n == 0 else 0):
					face(chest(statue8))
					await physics_frame
					peak = maxf(peak, player.global_position.y)
			else:
				player.cast()
				while player.saying >= 0:
					face(chest(statue8))
					await physics_frame
					peak = maxf(peak, player.global_position.y)
		for i in 150:
			await physics_frame
			peak = maxf(peak, player.global_position.y)
		slate.select(0)
		print("    %s: feet reach %.2f m%s" % [way, peak - 0.9, capped(peak)])
	Spell.cast(statue8.get_node("Trigger").runes, statue8, statue8)
	await frames(5)
	check("and armed again after it", statue8.get_meta(Spell.WATCHING, 0) == 1)
	var gem8 = statue8.get_node("Reserve")
	check("the statue has a gemstone to draw on", gem8 != null and gem8.gem)
	check("it holds eight, what shoves a person of eighty kilograms, and is drawn the size that goes with that",
			gem8.limit == 8.0 and absf(gem8.gem_size - 0.14) < 0.001 and player.magic_mass() == 80.0)
	check("in these rooms a gem left to itself is a quick one: it fills in a beat, where the castle's take thirty-six seconds",
			gem8.refill == gem8.limit / gem8.QUICK and gem8.FILL_TIME == 36.0)
	gem8.level = 0.0
	gem8.refill = 0.0
	await teleport(room(8) + under)
	await look_at_point(chest(statue8))
	strength(8)
	r = Spell.cast(runes("zu beh"), player, player)
	await frames(150)
	check("its own gem has no part in a cast of yours: with that gem empty, your eight bring you up all the same",
			r.ok() and not r.running and r.spent == 8.0 and on_ledge(low))
	# Measured, not checked: the statue's pull on every ring you start with.
	await teleport(room(8) + under)
	await look_at_point(chest(statue8))
	strength(15)
	r = Spell.cast(runes("zu beh"), player, player)
	peak = 0.0
	for i in 150:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	print("    the statue's pull on all four of your rings, fifteen: feet reach %.2f m%s" % [peak - 0.9, capped(peak)])
	gem8.refill = gem8.limit / gem8.QUICK
	gem8.level = gem8.limit
	await teleport(room(8) + under)
	await look_at_point(chest(statue8))
	strength(1)
	r = Spell.cast(runes("tap beh zu beh"), player, player)
	await frames(150)
	check("its gem is there to be tapped: tap this, cast this has the statue's eight on top of your one, and brings you up",
			r.ok() and r.spent == 9.0 and on_ledge(low))
	rest()
	var door8 = main.get_node("Lessons/Room8Door")
	await teleport(room(8) + Vector3(0.0, low + 1.0, -4.0))
	await look_at_point(door8.magic_center())
	spell("shu beh")
	player.cast_now()
	await frames(90)
	check("door on the ledge opens", door8.is_open())

	print("Room 9: caster and origin")
	var statue9 = main.get_node("Lessons/Room9Statue")
	var insc9 = statue9.get_node("Inscription")
	await teleport(room(9) + beside)
	await look_at_point(chest(statue9))
	check("player indicates the statue", player.indicated() == statue9.get_node("Inscription"))
	check("the statue has no eye: it points at nothing, and there is nothing in the room for it to point at",
			not statue9.sighted and statue9.indicated() == null
			and main.get_node("Lessons").get_node_or_null("Room9Shelf") == null)
	await inscribe("nu shu mu")
	r = Spell.cast(insc9.runes, player, statue9)
	check("origin on the statue flashes the statue", r.shown[0].get("flash") == statue9)
	await frames(30)
	strength(8)
	await set_off()
	await frames(90)
	check("drawing the origin in leaves you on the floor", not on_ledge(low))
	await inscribe("nu shu beh")
	r = Spell.cast(insc9.runes, player, statue9)
	check("this on a statue with no eye is nothing: the spell goes through and does nothing",
			r.ok() and not r.acted)
	strength(8)
	await set_off()
	await frames(150)
	check("so drawing this in leaves you on the floor too", not on_ledge(low))
	await look_at_point(chest(statue9))
	await inscribe("nu shu em")
	check("negate push caster is written on it", Array(insc9.runes) == draw_caster)
	r = Spell.cast(runes("em"), player, statue9)
	check("caster on the statue flashes you", r.shown[0].get("flash") == player)
	await teleport(room(9) + across)
	await look_at_point(chest(statue9))
	strength(8)
	await set_off()
	await frames(90)
	check("from across the room drawing the caster in only drags you", not on_ledge(low))
	for start in [under, beside]:
		await teleport(room(9) + start)
		await look_at_point(chest(statue9))
		strength(8)
		await set_off()
		var top9 := 0.0
		for i in 150:
			await physics_frame
			top9 = maxf(top9, player.global_position.y - 0.9)
		print("    from %s: feet reach %.1f m" % [start, top9])
		check("from underneath at %s it brings you up, with one pull: nothing sets it off a second time" % start,
				on_ledge(low) and top9 < 4.0)
	var door9 = main.get_node("Lessons/Room9Door")
	await teleport(room(9) + Vector3(0.0, low + 1.0, -4.0))
	await look_at_point(door9.magic_center())
	spell("shu beh")
	player.cast_now()
	await frames(90)
	rest()
	check("the door opens", door9.is_open())

	print("  Casting a slot")
	var plate5 = main.get_node("Lessons/Room5Plate")
	insc9.inscribe(runes("em"))
	r = Spell.cast(runes("zu em"), statue9, plate5)
	check("a thing with a spell written on it still cannot be cast", r.fizzled)
	var by_mark: Array[StringName] = [Runes.CAST, Runes.mark(insc9)]
	r = Spell.cast(by_mark, statue9, plate5)
	check("a cast slot runs from the thing it is on, caused by what cast it",
			r.ok() and r.shown.back().get("flash") == plate5)

	print("Room 10: a longer spell")
	var statue10 = main.get_node("Lessons/Room10Statue")
	check("statue carries cast quote push this",
			Array(statue10.get_node("Inscription").runes) == [&"cast", &"quote", &"push", &"this"])
	await teleport(room(10) + Vector3(0.0, 1.0, 5.0))
	east = 0.0
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		east = maxf(east, player.global_position.x)
	hold_forward(false)
	print("    shoved to x = %.2f" % east)
	check("crossing its gaze shoves you, as in room 2", east > 0.4)
	var door10 = main.get_node("Lessons/Room10Door")
	await teleport(room(10) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(door10.magic_center())
	spell("ku shu beh")
	player.cast_now()
	await frames(60)
	check("the copy with cast left off does nothing", not door10.is_open())
	spell("zu ku shu beh")
	player.cast_now()
	await frames(90)
	check("the copied spell opens the door", door10.is_open())
	await teleport(room(6) + beside)
	await look_at_point(chest(statue6))
	var before: Array = Array(insc6.runes)
	await inscribe("zu ku shu beh")
	check("it does not fit a statue with three sockets", Array(insc6.runes) == before)
	await inscribe("nu shu unk em")
	check("an unquoted caster is written as a mark that stands for you",
			insc6.runes.size() == 3 and Runes.marked(insc6.runes[2]) == player)
	r = Spell.cast(insc6.runes, statue9, statue6)
	await frames(150)
	check("so that statue draws you up, whatever sets it off", r.ok() and on_ledge(low))

	print("Triggers on a statue")
	var gem6 = statue6.get_node("Reserve")
	check("a statue starts with one trigger on it, fed by its gem",
			statue6.get_meta(Spell.WATCHING, 0) == 1 and gem6.feeding() == 1)
	var trigger6 = statue6.get_node("Trigger")
	check("it comes from a second inscription, carved, that names the slot by a mark",
			trigger6.sealed and Array(trigger6.runes.slice(0, 2)) == [&"when", &"cast"]
			and Runes.marked(trigger6.runes[2]) == insc6)
	var trigger5 = plate5.get_node("Trigger")
	check("a plate has the same two inscriptions",
			trigger5.sealed and Runes.marked(trigger5.runes[2]) == plate5.get_node("Inscription"))
	await teleport(room(6) + beside)
	await look_at_point(chest(statue6))
	player.read()
	check("reading the statue shows both, the trigger first",
			slate.is_open() and slate._reading.size() == trigger6.runes.size() + 1 + insc6.runes.size()
			and slate._reading[0] == &"when" and slate._reading[3] == slate.LINE_BREAK)
	for pressed in [true, false]:
		var close_key := InputEventKey.new()
		close_key.physical_keycode = KEY_Q
		close_key.pressed = pressed
		Input.parse_input_event(close_key)
		await process_frame
		await frames(2)
	r = Spell.cast(trigger6.runes, player, statue6)
	await frames(3)
	check("casting the carved inscription again leaves a second trigger",
			r.ok() and statue6.get_meta(Spell.WATCHING, 0) == 2)
	gem6.snuff()
	await frames(20)
	Spell.cast(trigger6.runes, player, statue6)
	await frames(3)
	check("snuffed and cast once more, it is armed as it began",
			statue6.get_meta(Spell.WATCHING, 0) == 1 and gem6.feeding() == 1)
	await teleport(room(6) + beside)
	await look_at_point(chest(statue6))
	await inscribe("nu shu em")
	await teleport(room(6) + under)
	await frames(150)
	check("in a spell the trigger sets off, the caster is whatever came", on_ledge(low))
	await teleport(room(6) + beside)
	await look_at_point(chest(statue6))
	r = Spell.cast(runes("stop beh"), player, player)
	await frames(20)
	check("stop this at the statue takes its trigger away",
			r.ok() and statue6.get_meta(Spell.WATCHING, 0) == 0 and gem6.feeding() == 0)
	await teleport(room(6) + under)
	await frames(120)
	check("then nothing happens in its gaze", not on_ledge(low))
	await teleport(room(6) + beside)
	await look_at_point(chest(statue6))
	await frames(60)
	await inscribe("when shu beh")
	check("a spell with when in it fits its three sockets",
			Array(insc6.runes) == [&"when", &"push", &"this"])
	rest()
	await set_off()
	await frames(5)
	check("set off by you, it leaves a trigger on the statue that your rings keep, not its gem",
			statue6.get_meta(Spell.WATCHING, 0) == 1 and gem6.feeding() == 0 and rings.feeding() == 1)
	strength(8)
	await teleport(room(6) + under)
	await frames(60)
	print("    shoved to %s" % (player.global_position - room(6)))
	check("it shoves away whatever steps into the statue's gaze, with what your fingers hold out",
			not on_ledge(low) and player.global_position.distance_to(room(6) + under) > 0.15)
	rings.count(0)
	await frames(5)
	check("and is gone when your hand is a fist", statue6.get_meta(Spell.WATCHING, 0) == 0 and rings.feeding() == 0)
	rest()
	Spell.cast(trigger6.runes, statue6, statue6)
	await frames(5)
	check("the statue's own carved line, cast by the statue, arms it on its own gem again",
			statue6.get_meta(Spell.WATCHING, 0) == 1 and gem6.feeding() == 1)

	print("The way back")
	for wing_name in ["Lessons", "Puzzles", "Workshop", "Workshop II"]:
		var wing: Node3D = main.get_node(wing_name)
		var last: int = {"Lessons": 15, "Puzzles": 5, "Workshop": 6, "Workshop II": 2}[wing_name]
		var gate = wing.get_node("Room%dGate" % last)
		var out: Vector3 = wing.to_global(Vector3(0.0, 1.0, ROOM / 2.0 + 2.5))
		var end_room: Vector3 = wing.to_global(Vector3(0.0, 1.0, -(last - 1) * ROOM))
		if wing_name == "Workshop":
			# Its last room is the lift, and its gate is up on the gallery.
			end_room = wing.to_global(Vector3(0.0, 8.5, -(last - 1) * ROOM - 3.4))
		await teleport(end_room)
		# Carrying something through, once: a cube borrowed from a lesson
		# that is finished with it. The puzzles' cubes are left where they are.
		var cube = null
		if wing_name == "Lessons":
			cube = wing.find_children("*", "RigidBody3D", true, false)[0]
			cube.global_position = end_room + Vector3(0.0, 0.3, 0.0) - wing.global_basis.z * 1.2
			await look_at_point(cube.global_position)
			player.grab(cube)
		player.rotation.y = wing.rotation.y
		player.camera.rotation.x = 0.0
		hold_forward(true)
		var came_out := Vector3.INF
		for i in 300:
			await physics_frame
			if player.global_position.distance_to(out) < 4.0:
				came_out = player.global_position
				break
		hold_forward(false)
		await frames(5)
		print("    out of the %s at %s" % [wing_name.to_lower(), came_out])
		check("the gate at the end of the %s lets you out in the hub, by that wing's door, looking in"
				% wing_name.to_lower(),
				gate.title == "Hub" and came_out.distance_to(out) < 0.2
				and absf(wrapf(player.rotation.y - wing.rotation.y - PI, -PI, PI)) < 0.01
				and player.global_position.distance_to(main.get_node("Hub").global_position) < 5.5)
		if cube != null:
			check("and what you carried stays behind",
					player.held == null and cube.global_position.distance_to(end_room) < 8.0)

	print("Puzzle 1: leg up")
	var p1_statue = main.get_node("Puzzles/Room1Statue")
	var p1_plate = main.get_node("Puzzles/Room1Plate")
	var plate_at := Vector3(-3.0, 1.0, 4.9)
	var by_plate := Vector3(-1.6, 1.0, 4.9)
	check("the statue is carved to draw in what it sees, and sees nothing",
			Array(p1_statue.get_node("Inscription").runes) == draw_this and p1_statue.indicated() == null)
	await teleport(puzzle(1, by_plate))
	await look_at_point(chest(p1_statue))
	check("player indicates the statue", player.indicated() == p1_statue.get_node("Inscription"))
	await set_off()
	await frames(60)
	check("setting it off from the floor does nothing", not on_ledge(high))
	await teleport(puzzle(1, plate_at + Vector3(0.0, 0.0, 0.4)))
	check("the blank plate does nothing", not on_ledge(high))
	var caught := false
	for i in 3:
		player.velocity.y = 4.5  # jump
		for frame in 60:
			await physics_frame
			caught = caught or p1_statue.indicated() == player
	check("its gaze passes too high over the plate to jump into", not caught and not on_ledge(high))
	await teleport(puzzle(1, by_plate))
	await look_at_point(p1_plate.magic_center())
	await inscribe("shu beh")
	check("push this is written on the plate",
			Array(p1_plate.get_node("Inscription").runes) == [&"push", &"this"])
	await walk_toward(puzzle(1, plate_at), 16)
	peak = 0.0
	for i in 200:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	print("    walking on: peak %.2f, ends at %s" % [peak, player.global_position])
	check("walking onto the plate, launch and statue together bring you up", on_ledge(high))
	await teleport(puzzle(1, plate_at))
	await frames(200)
	print("    standing still: ends at %s" % player.global_position)
	check("and so they do standing still", on_ledge(high))
	await teleport(puzzle(1, Vector3(0.0, high + 1.0, -4.0)))
	await look_at_point(main.get_node("Puzzles/Room1Door").magic_center())
	spell("shu beh")
	player.cast_now()
	await frames(90)
	check("the door on the high ledge opens", main.get_node("Puzzles/Room1Door").is_open())

	print("Puzzle 2: clear the view")
	var p2_statue = main.get_node("Puzzles/Room2Statue")
	var p2_cube: RigidBody3D = null
	for c in main.get_node("Puzzles").get_children():
		if c is RigidBody3D:
			p2_cube = c
	check("the statue sees the cube on the pillar", p2_cube != null and p2_statue.indicated() == p2_cube)
	check("the plate is carved to launch",
			Array(main.get_node("Puzzles/Room2Plate/Inscription").runes) == [&"push", &"this"])
	await teleport(puzzle(2, plate_at))
	peak = 0.0
	for i in 150:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	print("    peak %.2f" % peak)
	check("the plate launches you, but the statue does not see you", peak > 3.0 and not on_ledge(high))
	await teleport(puzzle(2, Vector3(1.0, 1.0, 3.0)))
	await look_at_point(p2_cube.global_position)
	check("player indicates the cube", player.indicated() == p2_cube)
	check("the cube is a big one: it weighs fifty kilograms", Things.mass_of(p2_cube) == 50.0)
	strength(5)
	spell("nu shu beh")
	player.cast_now()
	await frames(120)
	check("drawing the cube toward you from below only presses it onto its pillar",
			p2_statue.indicated() == p2_cube)
	# Measured, not checked: what one finger's worth does, cast after cast.
	var p2_cube_was: Vector3 = p2_cube.global_position
	rest()
	spell("shu beh")
	var p2_nudges := 0
	while p2_nudges < 12 and p2_statue.indicated() == p2_cube:
		await look_at_point(p2_cube.global_position)
		strength(1)
		player.cast_now()
		await frames(60)
		p2_nudges += 1
		if p2_nudges == 1:
			print("    one finger's shove moves it %.2f m" % p2_cube.global_position.distance_to(p2_cube_was))
	print("    shoved again and again with one finger: %s" % ("still on its pillar after twelve"
			if p2_statue.indicated() == p2_cube else "off its pillar after %d" % p2_nudges))
	check("one finger is enough to get it off its pillar, in a shove or two", p2_nudges <= 2
			and p2_statue.indicated() != p2_cube)
	# Put back for the shove that does it in one. The statue is disarmed
	# meanwhile: a cube that comes into its gaze is new to it, and drawn in.
	p2_statue.get_node("Reserve").snuff()
	await frames(5)
	p2_cube.global_position = p2_cube_was
	p2_cube.linear_velocity = Vector3.ZERO
	p2_cube.angular_velocity = Vector3.ZERO
	p2_cube.rotation = Vector3.ZERO
	await frames(30)
	Spell.cast(p2_statue.get_node("Trigger").runes, p2_statue, p2_statue)
	await frames(30)
	await look_at_point(p2_cube.global_position)
	check("put back on its pillar, the cube is in the statue's gaze again, and you point at it",
			p2_statue.indicated() == p2_cube and player.indicated() == p2_cube
			and p2_cube.global_position.distance_to(p2_cube_was) < 0.05
			and p2_statue.get_meta(Spell.WATCHING, 0) == 1)
	strength(5)  # the first and third fingers: a mana for every ten kilograms of it
	player.cast_now()
	await frames(150)
	print("    cube now at %s" % p2_cube.global_position)
	check("a shove with five sends it up and away, and clears the view", p2_statue.indicated() == null)
	rest()
	await teleport(puzzle(2, plate_at))
	await frames(200)
	print("    ends at %s" % player.global_position)
	check("now the launch is caught and you are brought up", on_ledge(high))
	await teleport(puzzle(2, Vector3(0.0, high + 1.0, -3.0)))
	await look_at_point(main.get_node("Puzzles/Room2Door").magic_center())
	spell("nu shu beh")
	player.cast_now()
	await frames(90)
	check("the door opens toward you", main.get_node("Puzzles/Room2Door").is_open())

	print("Puzzle 3: a borrowed pen")
	var pen_high := 3.9
	var pen_plate := Vector3(1.0, 1.0, 4.4)
	var by_pen := Vector3(-2.6, 1.0, -0.35)  # behind the pen, where its writing is in view
	var p3_upper = main.get_node("Puzzles/Room3Upper")
	var p3_pen = main.get_node("Puzzles/Room3Pen")
	var p3_insc = p3_upper.get_node("Inscription")
	check("the pen is carved and looks at the blank upper statue",
			Array(p3_pen.get_node("Inscription").runes) == pen_spell
			and p3_pen.indicated() == p3_upper and p3_insc.runes.is_empty())
	# Seen from either side of the plate, and from the top of a jump.
	for spot in [Vector3(2.5, 1.0, 4.5), Vector3(1.8, 1.0, 5.45), Vector3(1.0, 2.0, 5.4)]:
		player.global_position = puzzle(3, spot)
		player.velocity = Vector3.ZERO
		await look_at_point(p3_upper.magic_center())
		r = Spell.cast(runes("rit beh ku nu shu beh"), player, player)
		check("the upper statue is out of reach from %s" % spot,
				player.target == p3_upper and r.fizzled and p3_insc.runes.is_empty())
	await teleport(puzzle(3, pen_plate))
	peak = 0.0
	for i in 150:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	print("    peak %.2f" % peak)
	check("the plate launches you, but not as high as the pier", peak > 3.0 and not on_ledge(pen_high))
	# A known gap, measured and not checked: a jump as the plate launches
	# you adds its height to the launch, and the pier is lower than the two
	# together. Steering toward the pier in the air.
	await teleport(puzzle(3, Vector3(4.0, 1.0, 4.4)))
	await frames(40)
	player.global_position = puzzle(3, pen_plate)
	player.velocity = Vector3(0.0, 4.5, 0.0)
	player.rotation.y = main.get_node("Puzzles").rotation.y
	player.camera.rotation.x = 0.0
	peak = 0.0
	hold_forward(true)
	for i in 70:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	hold_forward(false)
	await frames(120)
	print("    known gap, jumping as the pen room's plate launches you and steering for the pier: feet reach %.2f m, ending %s the pier"
			% [peak - 0.9, "on" if on_ledge(pen_high) else "below"])
	await teleport(puzzle(3, by_pen))
	await look_at_point(writing(p3_pen))
	check("the pen's writing can be pointed at from behind it", player.indicated() == p3_pen.get_node("Inscription"))
	await set_off()
	await frames(5)
	check("set off from there, the pen writes negate push this on the upper statue",
			Array(p3_insc.runes) == draw_this)
	await teleport(puzzle(3, pen_plate))
	await frames(200)
	print("    ends at %s" % player.global_position)
	check("now the launch is caught and you are brought up", on_ledge(pen_high))
	await teleport(puzzle(3, Vector3(1.0, pen_high + 1.0, 1.0)))
	await walk_toward(puzzle(3, Vector3(2.3, pen_high + 1.0, -0.5)), 26)
	await walk_toward(puzzle(3, Vector3(2.3, pen_high + 1.0, -3.0)), 40)
	print("    walked to %s" % player.global_position)
	check("from in front of the statue you can walk round it to the ledge",
			on_ledge(pen_high)
			and main.get_node("Puzzles").to_local(player.global_position).z < -ROOM * 2.0 - 2.2)

	print("Puzzle 4: your own pen")
	var p4_upper = main.get_node("Puzzles/Room4Upper")
	var p4_pen = main.get_node("Puzzles/Room4Pen")
	var p4_insc = p4_upper.get_node("Inscription")
	var p4_pen_insc = p4_pen.get_node("Inscription")
	var toward_ledge: float = main.get_node("Puzzles").rotation.y
	check("the pen is blank with six sockets and looks at the upper statue",
			p4_pen_insc.runes.is_empty() and p4_pen_insc.sockets == 6 and p4_pen.indicated() == p4_upper)
	# A known way round, measured and not checked: with the caster rune the
	# pen is a way up. Drawn to it from close by, you rise far enough to
	# write on the upper statue yourself. The pen used to be caged against
	# this; now the caster rune is meant to be taught after these rooms.
	check("nothing stands between you and the pen",
			main.get_node("Puzzles").get_node_or_null("Room4BarsWest0") == null)
	for spot in [by_pen, Vector3(-1.4, 1.0, -0.5)]:
		for jump in [false, true]:
			await teleport(puzzle(4, spot))
			await look_at_point(writing(p4_pen))
			if p4_pen_insc.runes.is_empty():
				check("the pen can be written on", player.target == p4_pen)
				await inscribe("nu shu em")
			slate.write(1, "zu beh")
			slate.select(1)
			strength(8)
			await frames(5)
			player.cast()
			if jump:
				# Jump as the last rune is being said, so that the spell lands in mid-air.
				await until_saying(1)
				await frames(int(player.rune_time(1) * 60.0) - 6)
				player.velocity.y = 4.5
			while player.saying >= 0:
				face(writing(p4_pen))
				await physics_frame
			slate.select(0)
			peak = 0.0
			var nearest := INF  # to the upper statue, as inscribe measures it
			for i in 150:
				await physics_frame
				peak = maxf(peak, player.global_position.y)
				nearest = minf(nearest, player.global_position.distance_to(p4_upper.magic_center()))
			print("    drawn to the pen from %s%s: feet reach %.2f m, upper statue %.2f m away at nearest (inscribe reaches %.1f)"
					% [spot, ", jumping first" if jump else "", peak - 0.9, nearest, Spell.INSCRIBE_RANGE])
	check("the pen carries the spell that draws its caster in", Array(p4_pen_insc.runes) == draw_caster)
	# The same way round with the pen's own gem tapped for the pull on top
	# of every ring you start with. Measured, not checked.
	await teleport(puzzle(4, Vector3(-1.4, 1.0, -0.5)))
	await look_at_point(writing(p4_pen))
	strength(15)
	r = Spell.cast(runes("tap beh zu beh"), player, player)
	peak = 0.0
	for i in 200:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	print("    drawn to the pen on its gem and fifteen of your own: feet reach %.2f m%s, ending %s the pier"
			% [peak - 0.9, capped(peak), "on" if on_ledge(pen_high) else "below"])
	rest()
	await teleport(puzzle(4, Vector3(2.5, 1.0, 4.5)))
	await look_at_point(p4_upper.magic_center())
	r = Spell.cast(runes("rit beh ku nu shu beh"), player, player)
	check("the upper statue is out of reach",
			player.target == p4_upper and r.fizzled and p4_insc.runes.is_empty())
	await teleport(puzzle(4, by_pen))
	await look_at_point(writing(p4_pen))
	spell("rit beh ku rit beh ku nu shu beh")
	check("the spell that writes a spell is nine runes and fits a slot",
			not slate.misspelled() and slate.spell().size() == 9)
	player.cast_now()
	await frames(3)
	check("it puts the pen's spell on the pen", Array(p4_pen_insc.runes) == pen_spell)
	check("which writes nothing until it is cast", p4_insc.runes.is_empty())
	await set_off()
	await frames(5)
	check("set off, the pen writes negate push this on the upper statue",
			Array(p4_insc.runes) == draw_this)
	await teleport(puzzle(4, pen_plate))
	await frames(200)
	print("    ends at %s" % player.global_position)
	check("now the launch is caught and you are brought up", on_ledge(pen_high))
	await teleport(puzzle(4, Vector3(0.0, pen_high + 1.0, -4.0)))
	await look_at_point(main.get_node("Puzzles/Room4Door").magic_center())
	spell("shu beh")
	player.cast_now()
	await frames(90)
	check("the last puzzle door opens", main.get_node("Puzzles/Room4Door").is_open())

	# Measured, not checked: jumping onto a launching plate with a statue
	# above that then draws you in. The jump adds its energy to the launch.
	await teleport(puzzle(2, Vector3(-1.8, 1.0, 4.9)))
	await frames(30)
	hold_forward(true)
	player.rotation.y = toward_ledge + PI / 2.0  # toward the plate, to the room's west
	player.velocity.y = 4.5
	peak = 0.0
	for i in 150:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	hold_forward(false)
	print("    known gap, jumping onto a launching plate: feet reach %.2f m%s" % [peak - 0.9, capped(peak)])

	print("Two pointings")
	var plate_w = main.get_node("Lessons/Room5Plate")
	var cube_w = cube5  # the plate room's cube, wherever the plate has sent it
	cube_w.global_position = room(5) + Vector3(-3.0, 0.5, 2.0)  # off the plate, wherever it was left
	cube_w.linear_velocity = Vector3.ZERO
	await teleport(room(5) + Vector3(1.5, 1.0, 2.0))
	await look_at_point(plate_w.magic_center())
	# Turning from one to the other while the spell is said no longer does it:
	# both this runes are what you point at when it ends.
	var plate_w_had: Array = Array(plate_w.get_node("Inscription").runes)
	spell("rit beh ku shu unk beh")
	await say_at(plate_w.magic_center(), 2, cube_w.global_position)
	check("with one hand, a spell about two things fizzles: it tries to write on the cube",
			player.last_cast.fizzled and Array(plate_w.get_node("Inscription").runes) == plate_w_had)
	await look_at_point(plate_w.magic_center())
	await press(KEY_E)
	check("the dominant hand is fixed on the plate", Things.host_of(player.locks[player.THIS_HAND]) == plate_w)
	await look_at_point(cube_w.global_position)
	check("and the other follows your look to the cube",
			Things.host_of(player.indicated()) == plate_w and player.indicated_other() == cube_w)
	spell("rit beh ku shu unk leh")
	await say_at(cube_w.global_position)
	check("with two hands, one spell is written on this, about that",
			player.last_cast.ok()
			and Array(plate_w.get_node("Inscription").runes) == [&"push", Runes.mark(cube_w)])
	free_hands()

	print("Workshop: a pen that looks away")
	var shop: Node3D = main.get_node("Workshop")
	var w_pen = shop.get_node("Room1Pen")
	var w_upper = shop.get_node("Room1Upper")
	var w_pen_insc = w_pen.get_node("Inscription")
	var w_upper_insc = w_upper.get_node("Inscription")
	var w_by_pen: Vector3 = shop.to_global(by_pen)
	check("the workshop opens off the hub's west wall",
			shop.global_position.distance_to(main.get_node("Hub").global_position + Vector3(-ROOM, 0.0, 0.0)) < 0.01
			and main.get_node("Hub").get_node_or_null("WallWest") == null)
	check("its pen is blank with six sockets, armed, and sees nothing",
			w_pen_insc.runes.is_empty() and w_pen_insc.sockets == 6 and w_pen.indicated() == null
			and w_pen.get_node_or_null("Trigger") != null and w_upper_insc.runes.is_empty())
	await teleport(w_by_pen)
	await look_at_point(writing(w_pen))
	check("the pen's writing faces the open side of the room and can be aimed at",
			player.indicated() == w_pen_insc)
	r = Spell.cast(runes("rit beh ku nu shu beh"), player, player)
	await look_at_point(w_upper.magic_center())
	check("the upper statue can be pointed at from there, but not written on",
			player.target == w_upper and Spell.cast(runes("rit beh ku nu shu beh"), player, player).fizzled
			and w_upper_insc.runes.is_empty())
	# The spell that did for the fourth puzzle: the pen writes on what it sees.
	await look_at_point(writing(w_pen))
	spell("rit beh ku rit beh ku nu shu beh")
	player.cast()
	await until_said()
	check("the old pen spell can still be written on it", Array(w_pen_insc.runes) == pen_spell)
	await look_at_point(writing(w_pen))
	await set_off()
	await frames(5)
	check("but set off it fizzles: this pen does not see the upper statue",
			w_upper_insc.runes.is_empty())
	# this is the pen, with a hand fixed on it; that follows your look to the upper statue
	await look_at_point(writing(w_pen))
	await press(KEY_E)
	await look_at_point(w_upper.magic_center())
	spell("rit beh ku rit unk leh ku nu shu beh")
	check("the spell with this and that is ten runes and fits a slot", not slate.misspelled()
			and slate.spell().size() == 10)
	await say_at(w_upper.magic_center())
	free_hands()
	check("said with one hand fixed on the pen and the other on the upper statue, it names the upper statue on the pen",
			player.last_cast.ok() and w_pen_insc.runes.size() == 6
			and Array(w_pen_insc.runes.slice(2)) == [&"quote", &"negate", &"push", &"this"]
			and w_pen_insc.runes[0] == &"inscribe" and Runes.is_mark(w_pen_insc.runes[1])
			and Things.host_of(Runes.marked(w_pen_insc.runes[1])) == w_upper)
	await look_at_point(writing(w_pen))
	await set_off()
	await frames(5)
	check("set off, the pen now writes negate push this on the upper statue",
			Array(w_upper_insc.runes) == draw_this)
	await teleport(shop.to_global(pen_plate))
	await frames(200)
	check("and the launch is caught: you are brought up", on_ledge(pen_high))
	await teleport(shop.to_global(Vector3(0.0, pen_high + 1.0, -4.0)))
	await look_at_point(shop.get_node("Room1Door").magic_center())
	spell("shu beh")
	player.cast_now()
	await frames(90)
	check("the workshop door opens", shop.get_node("Room1Door").is_open())

	print("Workshop, second room: all")
	var skip = shop.get_node("Room1Skip")
	await teleport(shop.to_global(Vector3(4.0, 1.0, 4.6)))
	player.rotation.y = shop.rotation.y - PI / 2.0  # toward the room's east wall
	player.camera.rotation.x = 0.0
	hold_forward(true)
	var into_next := false
	for i in 120:
		await physics_frame
		if shop.to_local(player.global_position).z < -ROOM / 2.0:
			into_next = true
			break
	hold_forward(false)
	await frames(10)
	check("the gate by the entrance of the first workshop room leads into the second",
			skip.title == "Next" and into_next
			and shop.to_local(player.global_position).distance_to(Vector3(0.0, 1.0, -ROOM + 4.5)) < 1.5)
	var all_upper = shop.get_node("Room2Statue")
	var all_catch = shop.get_node("Room2Catch")
	var all_plate = shop.get_node("Room2Plate")
	var all_slot = all_catch.get_node("Inscription")
	var in_room2 := func(local: Vector3) -> Vector3:
		return shop.to_global(Vector3(0.0, 0.0, -ROOM) + local)
	check("the statue on the ledge is carved to draw in what it sees, with no trigger line",
			Array(all_upper.get_node("Inscription").runes) == draw_this
			and all_upper.get_node_or_null("Trigger") == null and all_upper.get_meta(Spell.WATCHING, 0) == 0)
	check("the statue by the near wall is blank and armed",
			all_slot.runes.is_empty() and all_catch.get_meta(Spell.WATCHING, 0) == 1)
	check("the two statues look straight at each other over the plate",
			all_catch.indicated() == all_upper and all_upper.indicated() == all_catch)
	var all_plate_at := Vector3(-3.0, 1.0, 3.9)
	var all_write := Vector3(-1.5, 1.0, 3.6)  # on the floor beside the rails, in reach of the blank statue
	var all_lane_end := Vector3(-3.0, 1.0, 1.3)  # the open end of the rails, in reach of the blank statue
	# Walks onto the plate from the open end of the rails, as a player would,
	# letting go once launched. Returns whether that ended up on the ledge.
	var all_take_launch := func(from: Vector3) -> bool:
		await teleport(in_room2.call(from))
		await frames(30)
		player.rotation.y = shop.rotation.y + PI  # toward the room's south, where the plate is
		player.camera.rotation.x = 0.0
		hold_forward(true)
		for i in 240:
			await physics_frame
			if player.global_position.y > 1.3:
				break
		hold_forward(false)
		await frames(200)
		return on_ledge(4.5)
	check("as it stands the launch is not caught", not await all_take_launch.call(all_lane_end))
	var all_hidden := true
	for spot in [all_lane_end, Vector3(2.0, 1.0, 2.0), Vector3(-5.0, 1.0, 1.5), Vector3(4.5, 1.0, 5.0)]:
		await teleport(in_room2.call(spot))
		await look_at_point(all_upper.magic_center())
		if player.indicated() != all_upper:
			print("    from %s the statue itself is not in view" % spot)
		all_hidden = all_hidden and player.target == all_upper and player.indicated() == all_upper
		await look_at_point(writing(all_upper))
		if player.indicated() == all_upper.get_node("Inscription"):
			print("    from %s its inscription can be pointed at" % spot)
		all_hidden = all_hidden and player.indicated() != all_upper.get_node("Inscription")
	check("from the floor the statue on the ledge can be pointed at, its inscription never", all_hidden)
	await teleport(in_room2.call(all_write))
	await look_at_point(writing(all_catch))
	check("from beside the rails the blank statue's inscription can be pointed at, within reach",
			player.indicated() == all_slot)
	r = Spell.cast(runes("rit beh ku zu unk beh"), player, player)
	check("it can be written on from there", r.ok() and all_slot.runes.size() == 2)
	check("naming its own inscription only makes it cast itself: the launch is still not caught",
			not await all_take_launch.call(all_lane_end))
	# The solution, spoken as a player would, the aim held on the blank statue's inscription.
	await teleport(in_room2.call(all_write))
	await look_at_point(writing(all_catch))
	spell("rit beh ku zu all unk beh")
	player.cast()
	while player.saying >= 0:
		face(writing(all_catch))
		await physics_frame
	await frames(3)
	check("cast all like this inscription fits its three sockets",
			player.last_cast.ok() and all_slot.runes.size() == 3 and all_slot.runes[0] == &"cast"
			and all_slot.runes[1] == &"every" and Runes.marked(all_slot.runes[2]) == all_slot)
	var all_in_sight: Array[Node3D] = [all_slot]
	all_in_sight = Things.all_like(all_in_sight, all_catch)
	print("    inscriptions the blank statue sees: %s" % [all_in_sight.map(func(s): return s.get_parent().name)])
	check("from where it stands it sees the plate's inscription and the one on the ledge statue's back, not its own",
			all_in_sight.size() == 2 and all_in_sight[0] == all_plate.get_node("Inscription")
			and all_in_sight[1] == all_upper.get_node("Inscription"))
	# However the plate is come onto between the rails, the launch is caught.
	for from: Vector3 in [all_lane_end, all_lane_end + Vector3(0.28, 0.0, 0.0), all_lane_end + Vector3(-0.28, 0.0, 0.0)]:
		var all_caught: bool = await all_take_launch.call(from)
		print("    walking in from %s: ends at %s" % [from, shop.to_local(player.global_position) + Vector3(0.0, 0.0, ROOM)])
		check("walked onto from %s, the launch is caught: the blank statue casts the inscription nobody could point at" % from,
				all_caught)
	await teleport(in_room2.call(all_plate_at))
	await frames(200)
	check("and from the middle of the plate", on_ledge(4.5))
	# Pointing at the plate's inscription for the example works as well. The
	# rails hide it from beside them, so this is done from their open end.
	await teleport(in_room2.call(Vector3(-3.0, 1.0, 1.9)))
	await look_at_point(writing(all_catch))
	check("from the open end of the rails the blank statue is still within reach of inscribe",
			player.indicated() == all_slot
			and player.global_position.distance_to(all_catch.magic_center()) < Spell.INSCRIBE_RANGE)
	await press(KEY_E)  # this hand stays on the blank statue
	spell("rit beh ku zu all unk leh")
	await say_at(writing(all_plate))
	free_hands()
	check("with the plate's inscription as the example the spell written is as good",
			player.last_cast.ok() and all_slot.runes.size() == 3
			and Runes.marked(all_slot.runes[2]) == all_plate.get_node("Inscription"))
	check("and the launch is caught again", await all_take_launch.call(all_lane_end))
	await teleport(in_room2.call(Vector3(0.0, 5.5, -4.0)))
	await look_at_point(shop.get_node("Room2Door").magic_center())
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("the door of the second workshop room opens", shop.get_node("Room2Door").is_open())

	print("Workshop II: a statue with an arm")
	var shop2: Node3D = main.get_node("Workshop II")
	var a_statue = shop2.get_node("Room1Statue")
	var a_arm = a_statue.get_node("Arm")
	var a_plate := Vector3(-3.0, 1.0, 4.9)  # on the launching plate
	var a_stand: Vector3 = shop2.to_global(Vector3(-3.0, 1.0, 3.3))  # in line from the statue to the plate, just short of it
	var a_beside: Vector3 = shop2.to_global(Vector3(-1.2, 1.0, 3.6))  # beside the plate, off that line
	var pointing := func() -> Vector3:
		return shop2.global_basis.inverse() * -a_arm.tilt().global_basis.z  # as the room is laid out
	var settled := func() -> void:
		await frames(2)
		while a_arm.moving():
			await physics_frame
	check("the second workshop opens off the hub's south wall",
			main.get_node("Hub").get_node_or_null("WallSouth") == null
			and shop2.global_position.distance_to(main.get_node("Hub").global_position + Vector3(0.0, 0.0, ROOM)) < 0.01)
	check("its statue is carved to draw in what it indicates, and its arm is a thing of its own",
			Array(a_statue.get_node("Inscription").runes) == draw_this and a_arm.is_in_group(Things.GROUP)
			and Things.resolve(a_arm) == a_arm)
	check("the arm points along the ledge, a quarter turn from the plate, at nothing",
			pointing.call().x > 0.85 and absf(pointing.call().z) < 0.05 and a_statue.indicated() == null)
	await teleport(shop2.to_global(a_plate))
	await frames(200)
	check("as it stands the launch is not caught", not on_ledge(4.5))
	await teleport(a_stand)
	await look_at_point(a_arm.magic_center())
	check("the arm can be pointed at from the floor, apart from the statue",
			player.indicated() == a_arm and player.target == a_arm)
	check("the statue's own this is never its arm", a_statue.indicated() != a_arm)
	# From the east side of the room, where the arm stays in view as it turns.
	var a_side: Vector3 = shop2.to_global(Vector3(4.5, 1.0, 2.0))
	await teleport(a_side)
	await look_at_point(a_arm.magic_center())
	check("the arm can be pointed at from the side too", player.indicated() == a_arm)
	var yaw_was: float = a_arm.yaw()
	strength(1)
	r = Spell.cast(runes("shu beh"), player, player)
	await settled.call()
	print("    a push from the east side: arm from %.0f to %.0f degrees off the plate"
			% [rad_to_deg(yaw_was), rad_to_deg(a_arm.yaw())])
	check("a push swings the arm away from you, and it settles on a stop",
			r.ok() and a_arm.yaw() > yaw_was + 0.2
			and absf(a_arm.yaw() - roundf(a_arm.yaw() / a_arm.STOP) * a_arm.STOP) < 0.0001)
	await look_at_point(a_arm.magic_center())
	check("turned, it is still in view from there", player.indicated() == a_arm)
	strength(1)
	r = Spell.cast(runes("nu shu beh"), player, player)
	await settled.call()
	print("    a pull from the same place: arm at %.0f degrees" % rad_to_deg(a_arm.yaw()))
	check("a pull swings it back toward you", a_arm.yaw() < PI / 2.0 + 0.6)
	# The way to solve it: stand in line with the plate and pull the arm round to you.
	await teleport(a_stand)
	await frames(60)
	check("standing in line, short of the plate, is not standing on it", not on_ledge(0.5)
			and player.global_position.distance_to(a_stand) < 0.3)
	var pulls := 0
	while pulls < 8 and absf(a_arm.yaw()) > 0.01:
		await look_at_point(a_arm.magic_center())
		if player.indicated() != a_arm:
			print("    the arm is out of view from there")
			break
		strength(1)
		r = Spell.cast(runes("nu shu beh"), player, player)
		await settled.call()
		pulls += 1
		print("    pull %d from in line with the plate: arm %.0f degrees off the plate" % [pulls, rad_to_deg(a_arm.yaw())])
	check("pulls from in line with the plate swing it round until it points out over the plate",
			absf(a_arm.yaw()) < 0.01 and pointing.call().z > 0.85 and absf(pointing.call().x) < 0.01)
	await look_at_point(a_arm.magic_center())
	strength(1)
	r = Spell.cast(runes("nu shu beh"), player, player)
	await settled.call()
	check("once it points your way, another pull leaves it there", absf(a_arm.yaw()) < 0.01)
	# Measured, not checked: from off that line a pull drags it off the plate.
	await teleport(a_beside)
	await look_at_point(a_arm.magic_center())
	strength(1)
	r = Spell.cast(runes("nu shu beh"), player, player)
	await settled.call()
	print("    a pull from beside the plate, off the line: arm %.0f degrees off the plate" % rad_to_deg(a_arm.yaw()))
	await teleport(a_stand)
	for i in 4:
		await look_at_point(a_arm.magic_center())
		strength(1)
		r = Spell.cast(runes("nu shu beh"), player, player)
		await settled.call()
	check("and pulls from in line bring it back", absf(a_arm.yaw()) < 0.01)
	check("it still points at nothing: the launch has to come to it", a_statue.indicated() == null)
	await teleport(shop2.to_global(a_plate))
	await frames(200)
	print("    ends at %s" % player.global_position)
	check("now the launch is caught by the arm and you are brought up", on_ledge(4.5))
	check("you come down on the ledge or the statue, not on its arm: the arm is not solid",
			player.is_on_floor() and (absf(player.global_position.y - 5.4) < 0.1
			or absf(player.global_position.y - 7.4) < 0.1))
	await teleport(shop2.to_global(Vector3(0.0, 5.5, -4.0)))
	await look_at_point(shop2.get_node("Room1Door").magic_center())
	strength(1)
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("the second workshop's door opens", shop2.get_node("Room1Door").is_open())

	print("The gate to the later lessons")
	var hub_gate = main.get_node("Hub/LessonsGate")
	var hub_at: Vector3 = main.get_node("Hub").global_position
	await teleport(hub_at + Vector3(3.9, 1.0, -3.5))
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	hold_forward(true)
	var hub_gate_out := Vector3.INF
	for i in 120:
		await physics_frame
		if player.global_position.z < room(10).z:
			hub_gate_out = player.global_position
			break
	hold_forward(false)
	await frames(10)
	print("    out of the hub gate at %s (room eleven is at %s)" % [hub_gate_out, room(11)])
	check("a gate in the hub beside the lessons leads straight into the eleventh room",
			hub_gate.title == "More lessons"
			and hub_gate_out.distance_to(room(11) + Vector3(0.0, 1.0, 4.5)) < 0.3)

	print("Room 7: strength")
	var lessons: Node3D = main.get_node("Lessons")
	var l7_big = lessons.get_node("Room7Big")
	var l7_small = lessons.get_node("Room7Small")
	var l7_door = lessons.get_node("Room7Door")
	check("two statues carry push this, each with its trigger line",
			Array(l7_big.get_node("Inscription").runes) == [&"push", &"this"]
			and Array(l7_small.get_node("Inscription").runes) == [&"push", &"this"]
			and l7_big.get_node_or_null("Trigger") != null and l7_small.get_node_or_null("Trigger") != null)
	check("they differ in their gems: one holds eight like every statue before, the other one, and it shows",
			l7_big.get_node("Reserve").limit == 8.0 and l7_small.get_node("Reserve").limit == 1.0
			and l7_big.get_node("Reserve").gem_size > l7_small.get_node("Reserve").gem_size * 1.9)
	# Walks north from the entrance through one statue's gaze and no further.
	# Returns how far east it sent you.
	var l7_cross := func(from_z: float, to_z: float) -> float:
		await teleport(room(7) + Vector3(0.0, 1.0, from_z))
		await frames(30)
		player.rotation.y = 0.0
		player.camera.rotation.x = 0.0
		var sent := 0.0
		hold_forward(true)
		for i in 120:
			await physics_frame
			sent = maxf(sent, player.global_position.x - room(7).x)
			if player.global_position.z < room(7).z + to_z:
				break
		hold_forward(false)
		for i in 40:
			await physics_frame
			sent = maxf(sent, player.global_position.x - room(7).x)
		return sent
	var l7_nudge: float = await l7_cross.call(4.4, 1.0)
	var l7_shove: float = await l7_cross.call(0.6, -2.2)
	print("    the small gem sent you %.2f m east, the big one %.2f m" % [l7_nudge, l7_shove])
	check("crossing the gaze of the statue with the small gem only nudges you", l7_nudge > 0.03 and l7_nudge < 0.4)
	check("crossing the other's sends you across the room, as the statue in the second room did", l7_shove > 0.8)
	check("the door is stone, and weighs thirty kilograms", l7_door.mass == 30.0)
	rest()
	await teleport(room(7) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(l7_door.magic_center())
	spell("shu beh")
	await say_at(l7_door.magic_center())
	check("one finger's shove only rattles it", player.last_cast.ok() and l7_door._rattle > 0.0)
	await frames(90)
	check("and it is shut again", not l7_door.is_open() and l7_door.rotation.y == 0.0)
	await say_at(l7_door.magic_center())
	await frames(90)
	check("shoving again does not add up", not l7_door.is_open() and l7_door.rotation.y == 0.0)
	await press(KEY_Z)
	await press(KEY_X)
	check("with the middle finger out instead, there is two to shove with", rings.strength() == 2.0)
	await say_at(l7_door.magic_center())
	await frames(90)
	check("two is not enough either", not l7_door.is_open() and l7_door.rotation.y == 0.0)
	await press(KEY_Z)
	check("with both out, three", rings.strength() == 3.0)
	await rested()  # the rings fill slowly: you wait for them
	await say_at(l7_door.magic_center())
	await frames(90)
	check("a shove with a mana for every ten kilograms of the door swings it open", player.last_cast.ok() and l7_door.is_open())
	rest()
	# Measured, not checked: how far off to the side three still opens it.
	for l7_aside: float in [1.0, 2.0, 3.0]:
		l7_door._angle = 0.0
		l7_door.rotation.y = 0.0
		await teleport(room(7) + Vector3(l7_aside, 1.0, -2.0))
		await look_at_point(l7_door.magic_center())
		strength(3)
		r = Spell.cast(runes("shu beh"), player, player)
		await frames(90)
		print("    with three, from %.0f m to the side: %s" % [l7_aside, "opens" if l7_door.is_open() else "rattles"])
	l7_door._angle = 0.0
	l7_door.rotation.y = 0.0
	await teleport(room(7) + Vector3(0.0, 1.0, -2.0))
	await look_at_point(l7_door.magic_center())
	strength(4)
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("the fourth finger alone, four, opens it too", l7_door.is_open())
	rest()

	print("Room 11: all")
	var l11_shover = lessons.get_node("Room11Shover")
	var l11_high = lessons.get_node("Room11Statue")
	var l11_cubes: Array = lessons.find_children("*", "RigidBody3D", true, false).filter(
			func(c): return c.global_position.distance_to(room(11)) < 8.5)
	var l11_from := room(11) + Vector3(-3.0, 1.0, 2.6)   # north of the plate, on the line of the gaze
	var l11_plate := room(11) + Vector3(-3.0, 1.0, 4.9)
	check("a statue on the floor carries push all this and has no trigger line",
			Array(l11_shover.get_node("Inscription").runes) == [&"push", &"every", &"this"]
			and l11_shover.get_node_or_null("Trigger") == null)
	check("there are four cubes, and one of them is what the statue on the ledge sees",
			l11_cubes.size() == 4 and l11_high.indicated() in l11_cubes)
	check("the statue on the floor looks at a cube on a pillar", l11_shover.indicated() in l11_cubes
			and l11_shover.indicated().global_position.y > 4.0)
	await walk_onto(l11_from, l11_plate)
	check("with its gaze blocked, the launch is not caught", not on_ledge(4.5))
	var l11_were: Array = l11_cubes.map(func(c): return c.global_position)
	await teleport(room(11) + Vector3(-1.0, 1.0, 2.6))
	await look_at_point(writing(l11_shover))
	check("its inscription can be pointed at from the room", player.indicated() == l11_shover.get_node("Inscription"))
	check("it has no gem: what it shoves with is yours", l11_shover.get_node_or_null("Reserve") == null)
	spell("zu beh")
	strength(8)
	await say_at(writing(l11_shover))
	await frames(150)
	rest()
	var l11_moved := 0
	for i in l11_cubes.size():
		print("    cube at %s moved %.2f m" % [l11_were[i] - room(11), l11_cubes[i].global_position.distance_to(l11_were[i])])
		if l11_cubes[i].global_position.distance_to(l11_were[i]) > 0.5:
			l11_moved += 1
	print("    the statue's cast: %s" % [player.last_cast.shown.map(func(w): return w.keys()[0])])
	print("    cubes moved by the statue: %d of %d" % [l11_moved, l11_cubes.size()])
	check("cast, it shoves every cube it can see", player.last_cast.ok() and l11_moved == 4)
	check("and the view of the statue on the ledge is clear", l11_high.indicated() == null)
	await walk_onto(l11_from, l11_plate)
	print("    ends at %s" % (player.global_position - room(11)))
	check("now the launch is caught and you are brought up", on_ledge(4.5))
	await teleport(room(11) + Vector3(0.0, 5.5, -4.0))
	await look_at_point(lessons.get_node("Room11Door").magic_center())
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("door eleven opens", lessons.get_node("Room11Door").is_open())

	print("Room 12: two hands")
	var l12_door = lessons.get_node("Room12Door")
	var l12_bar = lessons.get_node("Room12Bar")
	var l12_stand := room(12) + Vector3(0.0, 1.0, -2.0)
	var l12_door_at: Vector3 = l12_door.magic_center() + Vector3(0.0, 0.6, 0.0)  # above the bar
	free_hands()
	await teleport(l12_stand)
	await look_at_point(l12_door_at)
	check("the door can be pointed at over its bar", player.indicated() == l12_door)
	await look_at_point(l12_bar.global_position)
	check("and so can the bar: a thing of another kind",
			player.indicated() == l12_bar and Things.kind_of(l12_bar) != Things.kind_of(l12_door))
	var l12_bar_rest: float = l12_bar.global_position.y
	spell("shu beh")
	await say_at(l12_bar.global_position)
	var l12_bar_peak := 0.0
	for i in 40:
		await physics_frame
		l12_bar_peak = maxf(l12_bar_peak, l12_bar.global_position.y - l12_bar_rest)
	check("a shove at the bar makes it jump and drop back, and the door stays shut",
			l12_bar_peak > 0.2 and absf(l12_bar.global_position.y - l12_bar_rest) < 0.01
			and not l12_door.is_open() and not l12_bar.released)
	await say_at(l12_door_at)
	await frames(90)
	check("a shove at the door only rattles it", not l12_door.is_open() and not l12_bar.released)
	spell("shu beh shu beh")
	await say_at(l12_door_at)
	await frames(90)
	check("one hand shoving twice does no better", not l12_door.is_open())
	spell("shu all beh")
	await say_at(l12_door_at)
	await frames(90)
	check("nor does all: a bar is not a door", not l12_door.is_open())
	spell("shu beh shu leh")
	await say_at(l12_bar.global_position, 2, l12_door_at)
	await frames(90)
	check("and looking from one to the other while it is said: both hands end on the door",
			not l12_door.is_open())
	await look_at_point(l12_bar.global_position)
	await press(KEY_Q)
	check("Q fixes the other hand on the bar", player.locks[player.THAT_HAND] == l12_bar)
	await look_at_point(l12_door_at)
	check("so this is the door and that is the bar",
			player.indicated() == l12_door and player.indicated_other() == l12_bar)
	await rested()
	await say_at(l12_door_at)
	await frames(120)
	check("shoved in the same moment with one finger, the two share its one mana: the bar falls away, the door swings half open",
			player.last_cast.ok() and about(shares(player.last_cast), [0.5, 0.5]) and l12_bar.released
			and l12_bar.global_position.y < 0.2 and l12_door.rotation.y != 0.0 and not l12_door.is_open())
	check("the hand lets go of what is no longer there to point at", player.locks[player.THAT_HAND] == null)
	spell("shu beh")
	await say_at(l12_door_at)
	await frames(120)
	check("with the bar gone, one more shove opens it the rest of the way", l12_door.is_open())
	spell("shu beh shu leh")
	await teleport(l12_stand)
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	hold_forward(true)
	for i in 150:
		await physics_frame
		if player.global_position.z < room(12).z - 6.6:
			break  # through the doorway, and no further: the next room has a statue watching its entrance
	hold_forward(false)
	await frames(5)
	check("and you can walk through, over the fallen bar", player.global_position.z < room(12).z - 6.5)
	free_hands()

	print("Room 13: unquote")
	var l13_marker = lessons.get_node("Room13Marker")
	var l13_catch = lessons.get_node("Room13Catch")
	var l13_upper = lessons.get_node("Room13Statue")
	var l13_slot = l13_catch.get_node("Inscription")
	var l13_cube = lessons.find_children("*", "RigidBody3D", true, false).filter(
			func(c): return c.global_position.distance_to(room(13)) < 8.5)[0]
	var l13_lane := room(13) + Vector3(-3.0, 1.0, 1.3)
	var l13_plate := room(13) + Vector3(-3.0, 1.0, 3.9)
	var l13_write := room(13) + Vector3(-1.5, 1.0, 3.6)  # beside the rails, in reach of the blank statue
	check("the statue by the entrance carries push and a mark for the red cube, drawn as one ring",
			l13_marker.get_node("Inscription").runes.size() == 2
			and Runes.marked(l13_marker.get_node("Inscription").runes[1]) == l13_cube
			and Runes.strokes(l13_marker.get_node("Inscription").runes[1]) == Runes.MARK_STROKES)
	var l13_cube_was: Vector3 = l13_cube.global_position
	await teleport(room(13) + Vector3(0.0, 1.0, 5.6))
	await walk_north(45)
	await frames(60)
	check("crossing its gaze, it is the red cube that is shoved, not you",
			l13_cube.global_position.distance_to(l13_cube_was) > 0.5
			and absf(player.global_position.x - room(13).x) < 0.3)
	check("the statue on the ledge has no trigger line, and the two look at each other",
			l13_upper.get_node_or_null("Trigger") == null and l13_catch.indicated() == l13_upper
			and l13_upper.indicated() == l13_catch)
	await walk_onto(l13_lane, l13_plate)
	check("as it stands the launch is not caught", not on_ledge(4.5))
	# What the room must not allow: the blank statue throwing you up itself.
	for shortcut in ["shu em", "shu beh", "nu shu em"]:
		await teleport(l13_write)
		await look_at_point(writing(l13_catch))
		r = Spell.cast(runes("rit beh ku " + shortcut), player, player)
		await walk_onto(l13_lane, l13_plate)
		var let_go: bool = on_ledge(4.5)
		# And again, steering toward the ledge once launched.
		await teleport(l13_lane)
		await frames(30)
		player.rotation.y = PI
		player.camera.rotation.x = 0.0
		hold_forward(true)
		for i in 240:
			await physics_frame
			if player.global_position.y > 1.3:
				break
		player.rotation.y = 0.0
		await frames(300)
		hold_forward(false)
		await frames(40)
		check("with %s written on the blank statue it cannot throw you up, however you steer" % shortcut,
				r.ok() and Array(l13_slot.runes) == Array(runes(shortcut)) and not let_go
				and not (player.is_on_floor() and player.global_position.y > 5.2))
	# Nor may a copy of anything in view: the ledge statue's own spell on the blank one.
	await teleport(l13_write)
	await look_at_point(writing(l13_catch))
	await press(KEY_E)
	spell("rit beh leh")
	await say_at(writing(l13_upper))
	free_hands()
	await walk_onto(l13_lane, l13_plate)
	check("a copy of the ledge statue's spell on the blank statue does not throw you up either",
			player.last_cast.ok() and Array(l13_slot.runes) == draw_this and not on_ledge(4.5))
	await teleport(l13_write)
	await look_at_point(writing(l13_catch))
	check("from beside the rails the blank statue's inscription can be pointed at",
			player.indicated() == l13_slot)
	await look_at_point(writing(l13_upper))
	check("and so can the inscription on the ledge statue",
			player.indicated() == l13_upper.get_node("Inscription"))
	await teleport(l13_write)
	spell("rit beh ku zu unk beh")
	await say_at(writing(l13_catch), 2, writing(l13_upper))
	check("turning from one to the other while the spell is said does not do it: both are what you look at at the end",
			player.last_cast.fizzled and l13_slot.runes.size() != 2)
	await look_at_point(writing(l13_catch))
	await press(KEY_E)
	check("the dominant hand is fixed on the blank statue's inscription",
			player.locks[player.THIS_HAND] == l13_slot)
	spell("rit beh ku zu unk leh")
	await say_at(writing(l13_upper))
	free_hands()
	check("write on this one, cast that one: the blank statue now holds cast and a mark for that inscription",
			player.last_cast.ok() and l13_slot.runes.size() == 2 and l13_slot.runes[0] == &"cast"
			and Runes.marked(l13_slot.runes[1]) == l13_upper.get_node("Inscription"))
	await walk_onto(l13_lane, l13_plate)
	print("    ends at %s" % (player.global_position - room(13)))
	check("and the launch is caught", on_ledge(4.5))
	await teleport(room(13) + Vector3(0.0, 5.5, -4.0))
	await look_at_point(lessons.get_node("Room13Door").magic_center())
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("door thirteen opens", lessons.get_node("Room13Door").is_open())

	print("Room 14: the two orders")
	var l14_kept = lessons.get_node("Room14Kept")
	var l14_looked = lessons.get_node("Room14Looked")
	var l14_catch = lessons.get_node("Room14Catch")
	var l14_upper = lessons.get_node("Room14Statue")
	var l14_slot = l14_catch.get_node("Inscription")
	var l14_cubes: Array = lessons.find_children("*", "RigidBody3D", true, false).filter(
			func(c): return c.global_position.distance_to(room(14)) < 8.5)
	var l14_kept_mark: StringName = l14_kept.get_node("Inscription").runes[1]
	var l14_old: Array = Runes.marked_all(l14_kept_mark)
	var l14_new: Array = l14_cubes.filter(func(c): return not c in l14_old)
	var l14_lane := room(14) + Vector3(-3.0, 1.0, 1.3)
	var l14_plate := room(14) + Vector3(-3.0, 1.0, 3.9)
	var l14_write := room(14) + Vector3(-1.5, 1.0, 3.6)
	check("three cubes: two the first statue's mark stands for, and one that came since",
			l14_cubes.size() == 3 and l14_old.size() == 2 and l14_new.size() == 1)
	check("the first statue's spell is push and one mark for both, drawn as two rings",
			l14_kept.get_node("Inscription").runes.size() == 2
			and Runes.strokes(l14_kept_mark) == Runes.SET_MARK_STROKES)
	check("the second statue's spell is push all and a mark for one of them",
			Array(l14_looked.get_node("Inscription").runes.slice(0, 2)) == [&"push", &"every"]
			and Runes.marked(l14_looked.get_node("Inscription").runes[2]) == l14_old[0])
	# Casts a statue's inscription by voice, as a player would, and returns
	# the cubes that moved because of it. How many it shoved, moved far or
	# not, is the number of pulses in the cast. (Everything it needs is
	# worked out inside: a lambda keeps its own copy of any outer variable
	# it assigns.)
	var l14_cast := func(statue: Node3D, from: Vector3) -> Array:
		await teleport(from)
		await frames(40)
		var were: Array = l14_cubes.map(func(c): return c.global_position)
		spell("zu beh")
		strength(6)
		await say_at(writing(statue))
		rest()
		await frames(120)
		var which: Array = []
		for i in l14_cubes.size():
			if l14_cubes[i].global_position.distance_to(were[i]) > 0.3:
				which.append(l14_cubes[i])
		return which
	var l14_by_kept := room(14) + Vector3(0.6, 1.0, 1.0)
	var l14_by_looked := room(14) + Vector3(3.0, 1.0, 1.2)
	var l14_seen: Array[Node3D] = [l14_old[0]]
	check("the third cube is by the entrance behind a screen: neither statue can see it",
			l14_new[0].global_position.z > room(14).z + 4.4
			and not l14_new[0] in Things.all_like(l14_seen, l14_looked)
			and not l14_new[0] in Things.all_like(l14_seen, l14_kept))
	await teleport(room(14) + Vector3(2.5, 1.0, 5.3))
	await look_at_point(l14_new[0].global_position)
	check("you can see it as you come in, and carry it", player.indicated() == l14_new[0]
			and l14_new[0] is RigidBody3D)
	await teleport(l14_by_kept)
	await look_at_point(writing(l14_kept))
	check("the first statue's inscription can be pointed at", player.indicated() == l14_kept.get_node("Inscription"))
	var l14_first: Array = await l14_cast.call(l14_kept, l14_by_kept)
	check("cast as the room stands, the first statue shoves its two cubes",
			pulses(player.last_cast) == 2 and l14_first.size() == 2
			and l14_old[0] in l14_first and l14_old[1] in l14_first)
	await teleport(l14_by_looked)
	await look_at_point(writing(l14_looked))
	check("the second statue's inscription can be pointed at", player.indicated() == l14_looked.get_node("Inscription"))
	var l14_second: Array = await l14_cast.call(l14_looked, l14_by_looked)
	print("    the second statue shoved %d and moved %d: the first left them against the wall"
			% [pulses(player.last_cast), l14_second.size()])
	check("and so does the second: as the room stands they reach the same two",
			pulses(player.last_cast) == 2 and not l14_new[0] in l14_second)
	# The player carries the third cube out into the open.
	l14_new[0].global_position = room(14) + Vector3(4.6, 0.4, 2.4)
	l14_new[0].linear_velocity = Vector3.ZERO
	await frames(30)
	l14_first = await l14_cast.call(l14_kept, l14_by_kept)
	check("with the third cube brought out, the first statue still reaches only its two and leaves the third be",
			pulses(player.last_cast) == 2 and not l14_new[0] in l14_first)
	l14_second = await l14_cast.call(l14_looked, l14_by_looked)
	check("and the second reaches all three and sends the third flying: it looks for cubes when it is cast",
			pulses(player.last_cast) == 3 and l14_new[0] in l14_second)
	await walk_onto(l14_lane, l14_plate)
	check("as it stands the launch is not caught", not on_ledge(4.5))
	var l14_hidden := true
	for spot in [l14_lane, room(14) + Vector3(2.0, 1.0, 2.0), room(14) + Vector3(4.5, 1.0, 5.0)]:
		await teleport(spot)
		await look_at_point(l14_upper.magic_center())
		l14_hidden = l14_hidden and player.indicated() == l14_upper
		await look_at_point(writing(l14_upper))
		l14_hidden = l14_hidden and player.indicated() != l14_upper.get_node("Inscription")
	check("the statue on the ledge can be pointed at, the inscription on its back cannot", l14_hidden)
	await teleport(l14_write)
	# Unquote first: what you see as you write, the blank statue's own inscription among it.
	spell("rit beh ku zu unk all beh")
	await say_at(writing(l14_catch))
	check("with unquote first the blank statue holds cast and one mark for a set",
			player.last_cast.ok() and l14_slot.runes.size() == 2
			and Runes.strokes(l14_slot.runes[1]) == Runes.SET_MARK_STROKES
			and l14_slot in Runes.marked_all(l14_slot.runes[1]))
	await walk_onto(l14_lane, l14_plate)
	check("that set holds its own inscription, so it casts itself without end: the launch is not caught",
			not on_ledge(4.5))
	await frames(420)  # let that run itself out
	# All first: all inscriptions like this one, looked for when it casts.
	await teleport(l14_write)
	spell("rit beh ku zu all unk beh")
	await say_at(writing(l14_catch))
	check("with all first it holds cast, all, and a mark for one inscription",
			player.last_cast.ok() and l14_slot.runes.size() == 3 and l14_slot.runes[1] == &"every"
			and Runes.marked(l14_slot.runes[2]) == l14_slot)
	await walk_onto(l14_lane, l14_plate)
	print("    ends at %s" % (player.global_position - room(14)))
	check("and the launch is caught", on_ledge(4.5))
	await teleport(room(14) + Vector3(0.0, 5.5, -4.0))
	await look_at_point(lessons.get_node("Room14Door").magic_center())
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("door fourteen opens", lessons.get_node("Room14Door").is_open())

	print("Two hands")
	var h_this: int = player.THIS_HAND
	var h_that: int = player.THAT_HAND
	# Two cubes from the lessons, wherever earlier checks left them: this comes last.
	var h_cubes: Array = main.get_node("Lessons").find_children("*", "RigidBody3D", true, false).slice(0, 2)
	var h_left = h_cubes[0]
	var h_right = h_cubes[1]
	var h_door = main.get_node("Lessons/Room2Door")
	var h_stand := room(2) + Vector3(0.0, 1.0, 3.0)
	var h_lay := func() -> void:
		h_left.global_position = room(2) + Vector3(-2.0, 0.5, 0.0)
		h_right.global_position = room(2) + Vector3(2.0, 0.5, 0.0)
		for cube in h_cubes:
			cube.linear_velocity = Vector3.ZERO
			cube.angular_velocity = Vector3.ZERO
		await frames(30)
	await teleport(h_stand)
	await h_lay.call()
	check("you start with both hands free", player.locks[h_this] == null and player.locks[h_that] == null)
	await look_at_point(h_left.global_position)
	check("a free hand follows your look: this and that are both what you look at",
			player.indicated() == h_left and player.indicated_other() == h_left)
	rest()
	await hold(KEY_Q, true)
	await press(KEY_V)
	await hold(KEY_Q, false)
	await frames(15)  # a finger takes a moment to curl
	check("held while a finger key is pressed, Q makes that key the left hand's: its index finger curls, and no hand is fixed",
			rings.out.slice(4) == [false, true, true, true] and rings.counted() == 1 and player.locks[h_that] == null
			and player._fingers[h_that][0].rotation.x == player.CURL)
	await hold(KEY_Q, true)
	await press(KEY_F)
	await press(KEY_F)
	await hold(KEY_Q, false)
	check("F with Q held opens that hand and then clenches it, and the rings are not touched",
			rings.out.slice(4) == [false, false, false, false] and rings.counted() == 1 and player.locks[h_that] == null)
	await hold(KEY_Q, true)
	await press(KEY_F)
	await hold(KEY_Q, false)
	await hold(KEY_E, true)
	await press(KEY_X)
	await hold(KEY_E, false)
	check("E held makes the keys the right hand's, as they are with neither held",
			rings.out.slice(4) == [true, true, true, true] and rings.counted() == 3 and player.locks[h_this] == null)
	rest()
	await press(KEY_Q)
	check("Q fixes the left hand, the other hand, on what you look at", player.locks[h_that] == h_left
			and player.locks[h_this] == null)
	await look_at_point(h_right.global_position)
	check("looking elsewhere, that stays where the hand was fixed and this follows your look",
			player.indicated_other() == h_left and player.indicated() == h_right)
	await look_at_point(h_door.magic_center())
	check("and so on to a third thing", player.indicated_other() == h_left and player.indicated() == h_door)
	strength(5)
	r = Spell.cast(runes("shu leh"), player, player)
	await frames(60)
	check("push that shoves what the other hand points at, whatever you are looking at",
			r.ok() and pulses(r) == 1
			and h_left.global_position.distance_to(room(2) + Vector3(-2.0, 0.5, 0.0)) > 0.5
			and h_right.global_position.distance_to(room(2) + Vector3(2.0, 0.5, 0.0)) < 0.3)
	check("the hand is still on it after it moved", player.locks[h_that] == h_left)
	await h_lay.call()
	check("put back where it was, it is still what the other hand is fixed on", player.locks[h_that] == h_left)
	await look_at_point(h_right.global_position)
	spell("shu leh shu beh")
	strength(10)
	await say_at(h_right.global_position)
	await frames(60)
	rest()
	check("said aloud, one spell acts on what each hand points at, with no turning between",
			player.last_cast.ok() and pulses(player.last_cast) == 2
			and h_left.global_position.distance_to(room(2) + Vector3(-2.0, 0.5, 0.0)) > 0.5
			and h_right.global_position.distance_to(room(2) + Vector3(2.0, 0.5, 0.0)) > 0.5)
	await h_lay.call()
	await look_at_point(Vector3(4.0, 3.0, 5.9) + room(2))  # bare wall
	await press(KEY_Q)
	check("Q with nothing in view frees the hand", player.locks[h_that] == null)
	await look_at_point(h_right.global_position)
	await press(KEY_E)
	check("E fixes the right hand, the dominant one", player.locks[h_this] == h_right)
	await look_at_point(h_left.global_position)
	check("then this stays put and that follows your look",
			player.indicated() == h_right and player.indicated_other() == h_left)
	await look_at_point(h_right.global_position)
	await press(KEY_E)
	check("E again on the same thing frees it", player.locks[h_this] == null)
	await press(KEY_E)
	# Something comes between the hand and what it points at: here, a wall.
	check("fixed once more", player.locks[h_this] == h_right)
	player.rotation.y += PI / 2.0
	await frames(5)
	check("turning your back on it does not free the hand: the hand has to see it, not you",
			player.locks[h_this] == h_right and player.indicated() == h_right)
	await teleport(room(1) + Vector3(4.0, 1.0, -4.5))  # the room before, the wall between
	check("with a wall between the hand and the thing, the hand lets go", player.locks[h_this] == null)
	# The other hand carries.
	await teleport(h_stand)
	await look_at_point(h_right.global_position)
	await press(KEY_Q)
	await look_at_point(h_left.global_position)
	player.grab(h_left)
	await frames(30)
	check("picking something up takes the other hand off what it was fixed on, and what it carries is its that",
			player.locks[h_that] == null and player.indicated_other() == h_left)
	check("it is carried on that hand's side", player.camera.to_local(h_left.global_position).x < -0.2)
	await look_at_point(h_door.magic_center())
	check("the dominant hand still points, past what you carry", player.indicated() == h_door)
	await press(KEY_Q)
	check("a hand that carries cannot be fixed on anything", player.locks[h_that] == null
			and player.indicated_other() == h_left)
	r = Spell.cast(runes("shu leh"), player, player)
	await frames(30)
	check("push that on what you carry sends it out of your hand", r.ok() and player.held == null)
	var h_statue = main.get_node("Lessons/Room2Statue")
	r = Spell.cast(runes("shu leh"), h_statue, h_statue)
	check("a statue has one way to point: its that is nothing, and the spell does nothing",
			r.ok() and not r.acted)

	print("  The pen room with two hands")
	await teleport(w_by_pen)
	w_pen_insc.runes.clear()
	w_pen_insc._redraw()
	await look_at_point(writing(w_pen))
	await press(KEY_E)
	check("the dominant hand is fixed on the pen's inscription", player.locks[h_this] == w_pen_insc)
	await look_at_point(w_upper.magic_center())
	check("and the other follows your look to the upper statue",
			player.indicated() == w_pen_insc and Things.host_of(player.indicated_other()) == w_upper)
	# this is the pen, that is the upper statue; nothing moves while it is said
	spell("rit beh ku rit unk leh ku nu shu beh")
	check("the spell with this and that is ten runes", not slate.misspelled() and slate.spell().size() == 10)
	await say_at(w_upper.magic_center())
	check("said without turning, it names the upper statue on the pen",
			player.last_cast.ok() and w_pen_insc.runes.size() == 6 and w_pen_insc.runes[0] == &"inscribe"
			and Things.host_of(Runes.marked(w_pen_insc.runes[1])) == w_upper
			and Array(w_pen_insc.runes.slice(2)) == [&"quote", &"negate", &"push", &"this"])
	await look_at_point(writing(w_pen))
	await press(KEY_E)
	await press(KEY_E)

	print("Workshop, third room: keep hold")
	var k_at := func(local: Vector3) -> Vector3:
		return shop.to_global(Vector3(0.0, 0.0, -2.0 * ROOM) + local)
	var k_keeper = shop.get_node("Room3Keeper")
	var k_catch = shop.get_node("Room3Catch")
	var k_upper = shop.get_node("Room3Statue")
	var k_slot = k_catch.get_node("Inscription")
	var k_keeper_slot = k_keeper.get_node("Inscription")
	var k_behind: Vector3 = k_at.call(Vector3(4.6, 1.0, -1.5))   # in the strip between the keeper and the ledge
	var k_write: Vector3 = k_at.call(Vector3(-1.5, 1.0, 3.6))    # beside the rails, in reach of the blank statue
	var k_lane: Vector3 = k_at.call(Vector3(-3.0, 1.0, 1.3))
	var k_plate: Vector3 = k_at.call(Vector3(-3.0, 1.0, 3.9))
	# Walks to each point in turn, as a player would, looking where they go.
	var k_walk := func(points: Array) -> void:
		for to: Vector3 in points:
			hold_forward(true)
			for i in 400:
				var dir: Vector3 = to - player.global_position
				if Vector2(dir.x, dir.z).length() < 0.25:
					break
				player.rotation.y = atan2(-dir.x, -dir.z)
				player.camera.rotation.x = 0.0
				await physics_frame
			hold_forward(false)
			await frames(3)
	check("the blank statue has two sockets, and the keeper is carved to cast the ledge statue's hidden inscription",
			k_slot.sockets == 2 and k_slot.runes.is_empty()
			and k_keeper.get_node_or_null("Trigger") == null and k_keeper_slot.runes.size() == 2
			and k_keeper_slot.runes[0] == &"cast"
			and Runes.marked(k_keeper_slot.runes[1]) == k_upper.get_node("Inscription"))
	await teleport(k_write)
	await look_at_point(writing(k_keeper))
	check("from beside the blank statue the keeper is in view but its inscription cannot be pointed at",
			player.indicated() == k_keeper)
	await look_at_point(writing(k_catch))
	check("the blank statue's inscription can be, from there", player.indicated() == k_slot)
	await teleport(k_behind)
	await look_at_point(writing(k_keeper))
	check("from behind the keeper its inscription can be pointed at", player.indicated() == k_keeper_slot)
	r = Spell.cast(runes("rit leh ku zu unk beh"), player, player)
	await look_at_point(writing(k_catch))
	check("but the blank statue is far out of reach of inscribe from there",
			player.global_position.distance_to(k_catch.magic_center()) > Spell.INSCRIBE_RANGE + 2.0)
	# The longer way: along under the ledge, then down the room.
	await look_at_point(writing(k_keeper))
	await press(KEY_Q)
	check("the other hand is fixed on the keeper's inscription", player.locks[h_that] == k_keeper_slot)
	await k_walk.call([k_at.call(Vector3(-0.5, 1.0, -1.5))])
	check("along under the ledge the hand keeps its hold", player.locks[h_that] == k_keeper_slot)
	await k_walk.call([k_at.call(Vector3(-0.5, 1.0, 2.0)), k_write])
	check("but going down the room from there puts the pillar in between, and the hand lets go",
			player.locks[h_that] == null)
	await look_at_point(writing(k_catch))
	spell("rit beh ku zu unk leh")
	await say_at(writing(k_catch))
	await walk_onto(k_lane, k_plate)
	check("said then, the spell names only the blank statue's own inscription: the launch is not caught",
			Runes.marked(k_slot.runes[1]) == k_slot and not on_ledge(4.5))
	await frames(420)
	# Round the pillar on its far side: shorter, but the pillar is still between.
	await teleport(k_behind)
	await look_at_point(writing(k_keeper))
	await press(KEY_Q)
	await k_walk.call([k_at.call(Vector3(2.6, 1.0, -1.5)), k_at.call(Vector3(2.6, 1.0, 0.8)), k_write])
	check("round the far side of the pillar the hand lets go as well", player.locks[h_that] == null)
	# What the blank statue must not be able to do by itself, with two sockets.
	for shortcut in ["shu em", "shu beh"]:
		await teleport(k_write)
		await look_at_point(writing(k_catch))
		r = Spell.cast(runes("rit beh ku " + shortcut), player, player)
		await walk_onto(k_lane, k_plate)
		check("with %s on the blank statue the launch is not caught" % shortcut,
				r.ok() and Array(k_slot.runes) == Array(runes(shortcut)) and not on_ledge(4.5))
	await teleport(k_write)
	await look_at_point(writing(k_catch))
	r = Spell.cast(runes("rit beh ku zu unk all beh"), player, player)
	await walk_onto(k_lane, k_plate)
	check("one mark for every inscription in sight fits, but holds the blank statue's own: it casts itself, and the launch is not caught",
			r.ok() and k_slot.runes.size() == 2 and k_slot in Runes.marked_all(k_slot.runes[1])
			and not on_ledge(4.5))
	await frames(420)
	r = Spell.cast(runes("rit beh ku zu all unk beh"), player, player)
	check("cast all like this one does not fit its two sockets", r.fizzled)
	r = Spell.cast(runes("rit beh ku nu shu em"), player, player)
	check("nor does any spell of three runes, a pull among them", r.fizzled)
	# The way that works: round the keeper through the gap beside it, then straight out.
	await teleport(k_behind)
	await look_at_point(writing(k_keeper))
	await press(KEY_Q)
	check("fixed again from behind the keeper", player.locks[h_that] == k_keeper_slot)
	await k_walk.call([k_at.call(Vector3(4.2, 1.0, -1.4)), k_at.call(Vector3(4.2, 1.0, -0.6))])
	check("through the gap between the keeper and the pillar the hand keeps its hold",
			player.locks[h_that] == k_keeper_slot)
	await k_walk.call([k_at.call(Vector3(4.2, 1.0, 0.4)), k_write])
	check("and all the way to the blank statue: the keeper's own body is not in the way",
			player.locks[h_that] == k_keeper_slot
			and player.global_position.distance_to(k_write) < 0.4)
	await look_at_point(writing(k_catch))
	check("there this is the blank statue's inscription and that is still the keeper's",
			player.indicated() == k_slot and player.indicated_other() == k_keeper_slot)
	spell("rit beh ku zu unk leh")
	await say_at(writing(k_catch))
	check("write on this, cast that: the blank statue holds cast and a mark for the keeper's inscription",
			player.last_cast.ok() and k_slot.runes.size() == 2 and k_slot.runes[0] == &"cast"
			and Runes.marked(k_slot.runes[1]) == k_keeper_slot)
	await walk_onto(k_lane, k_plate)
	print("    ends at %s" % (shop.to_local(player.global_position) + Vector3(0.0, 0.0, 2.0 * ROOM)))
	check("the launch is caught: the blank statue casts the keeper, the keeper casts the hidden inscription",
			on_ledge(4.5))
	# The same with a copy: write on this what is written on that.
	await teleport(k_write)
	await look_at_point(writing(k_catch))
	r = Spell.cast(runes("rit beh ku em"), player, player)
	check("the blank statue is given something else to hold first", r.ok() and k_slot.runes.size() == 1)
	free_hands()
	await teleport(k_behind)
	await look_at_point(k_keeper.magic_center() + Vector3(0.0, 0.25, 0.0))
	check("from behind the keeper its body can be pointed at too, above its inscription",
			player.indicated() == k_keeper)
	await press(KEY_Q)
	await k_walk.call([k_at.call(Vector3(4.2, 1.0, -1.4)), k_at.call(Vector3(4.2, 1.0, -0.6)),
			k_at.call(Vector3(4.2, 1.0, 0.4)), k_write])
	await look_at_point(writing(k_catch))
	spell("rit beh leh")
	await say_at(writing(k_catch))
	check("inscribe this with that fizzles when that is the keeper itself: a statue is not a spell",
			player.locks[h_that] == k_keeper and player.last_cast.fizzled and k_slot.runes.size() == 1)
	free_hands()
	await teleport(k_behind)
	await look_at_point(writing(k_keeper))
	await press(KEY_Q)
	await k_walk.call([k_at.call(Vector3(4.2, 1.0, -1.4)), k_at.call(Vector3(4.2, 1.0, -0.6)),
			k_at.call(Vector3(4.2, 1.0, 0.4)), k_write])
	await look_at_point(writing(k_catch))
	check("the hand is on the keeper's inscription again, all the way back",
			player.locks[h_that] == k_keeper_slot)
	await say_at(writing(k_catch))
	check("with that on the inscription it copies it: the blank statue holds what the keeper holds, mark and all",
			player.last_cast.ok() and Array(k_slot.runes) == Array(k_keeper_slot.runes)
			and Runes.marked(k_slot.runes[1]) == k_upper.get_node("Inscription"))
	await walk_onto(k_lane, k_plate)
	check("and the launch is caught, the blank statue casting the hidden inscription itself", on_ledge(4.5))
	free_hands()
	# A blank inscription has nothing to copy, and a longer one does not fit.
	await teleport(k_write)
	await look_at_point(writing(k_catch))
	var k_holds: Array = Array(k_slot.runes)
	var k_blank: Array[StringName] = [Runes.INSCRIBE, Runes.mark(k_catch), Runes.mark(shop.get_node("Room1Upper/Inscription"))]
	var k_blank_slot = shop.get_node("Room1Upper/Inscription")
	var k_blank_had: Array = Array(k_blank_slot.runes)
	k_blank_slot.runes.clear()
	r = Spell.cast(k_blank, player, player)
	check("copying a blank inscription writes nothing, and is no fizzle",
			r.ok() and not r.acted and Array(k_slot.runes) == k_holds)
	for rune: StringName in k_blank_had:
		k_blank_slot.runes.append(rune)
	var k_long: Array[StringName] = [Runes.INSCRIBE, Runes.mark(k_catch), Runes.mark(shop.get_node("Room3Plate/Inscription"))]
	r = Spell.cast(k_long, player, player)
	check("an inscription of two runes fits its two sockets", r.ok()
			and Array(k_slot.runes) == Array(shop.get_node("Room3Plate/Inscription").runes))
	var k_longer: Array[StringName] = [Runes.INSCRIBE, Runes.mark(k_catch), Runes.mark(k_upper.get_node("Inscription"))]
	r = Spell.cast(k_longer, player, player)
	check("one of three does not, and that is a fizzle as with any spell too long",
			r.fizzled and k_slot.runes.size() == 2)
	await teleport(k_at.call(Vector3(0.0, 5.5, -4.0)))
	await look_at_point(shop.get_node("Room3Door").magic_center())
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("the door of the third workshop room opens", shop.get_node("Room3Door").is_open())

	print("Workshop, fourth room: lob")
	var lob_at := func(local: Vector3) -> Vector3:
		return shop.to_global(Vector3(0.0, 0.0, -3.0 * ROOM) + local)
	var lob_statue = shop.get_node("Room4Statue")
	var lob_slot = lob_statue.get_node("Inscription")
	var lob_plate = shop.get_node("Room4Plate")
	var lob_catches: Array = [1, 2, 3, 4].map(func(n): return shop.get_node("Room4Catch%d" % n))
	var lob_cubes: Array = shop.find_children("*", "RigidBody3D", true, false).filter(
			func(c): return c.global_position.distance_to(lob_at.call(Vector3.ZERO)) < 9.0)
	var lob_cube = lob_cubes[0]
	check("the cube to be thrown weighs thirty kilograms", Things.mass_of(lob_cube) == 30.0)
	var lob_wanted: Array = [&"inscribe", Runes.mark(lob_statue), &"quote", &"negate", &"push", &"this"]
	free_hands()
	check("the statue on the ledge is blank and armed, and looks out over the launch plate at nothing",
			lob_slot.runes.is_empty() and lob_statue.get_meta(Spell.WATCHING, 0) == 1
			and lob_statue.indicated() == null)
	var lob_carved := true
	for catch_plate in lob_catches:
		lob_carved = lob_carved and Array(catch_plate.get_node("Inscription").runes) == lob_wanted
		lob_carved = lob_carved and (catch_plate.magic_point_toward(lob_statue.magic_center())
				.distance_to(lob_statue.magic_center()) < Spell.INSCRIBE_RANGE)
	check("four plates beside it are each carved to write on it the spell that draws in what it sees, and within reach of it",
			lob_carved)
	check("there are two cubes on the floor", lob_cubes.size() == 2)
	# The one plate that shows from the floor: at the edge of the ledge, with no parapet before it.
	var lob_shown = lob_catches[2]
	var lob_edge: Vector3 = lob_shown.to_global(Vector3(0.5, 0.05, 0.8))
	await teleport(lob_at.call(Vector3(1.5, 1.0, 3.5)))
	await look_at_point(lob_edge)
	check("one of the plates can be seen from the floor, by its edge", player.target == lob_shown)
	check("its top cannot: what is pointed at is the plate, not its inscription",
			player.indicated() == lob_shown)
	r = Spell.cast(runes("zu beh"), player, player)
	check("so it cannot be cast from below", r.fizzled and lob_slot.runes.is_empty())
	player.read()
	check("but it can be read: its trigger line, and the spell that writes on the statue",
			slate._reading.size() == 3 + 1 + 6)
	slate._reading.clear()
	slate.queue_redraw()
	await teleport(lob_at.call(Vector3(-3.0, 1.0, 0.5)))
	await look_at_point(lob_statue.magic_center())
	r = Spell.cast(runes("rit beh ku nu shu beh"), player, player)
	check("from as near as it can be seen, the statue can be pointed at but is out of reach of inscribe",
			player.target == lob_statue and r.fizzled and lob_slot.runes.is_empty())
	check("and nowhere on the floor is near enough, with a jump or without",
			lob_statue.magic_center().y - (player.global_position.y + 1.1) > Spell.INSCRIBE_RANGE)
	var lob_example: Array[Node3D] = [lob_plate.get_node("Inscription")]
	var lob_seen := false
	for spot in [Vector3(-0.5, 1.0, 1.0), Vector3(3.0, 1.0, 4.0), Vector3(-4.5, 1.0, -1.0), Vector3(-3.0, 4.3, 4.9)]:
		player.global_position = lob_at.call(spot)  # the last is the top of a launch
		for found: Node3D in Things.all_like(lob_example, player):
			lob_seen = lob_seen or Things.host_of(found) in lob_catches
	check("the plates on the ledge are hidden from the floor and from the top of a launch: all like the plate below does not hold them",
			not lob_seen)
	await teleport(lob_at.call(Vector3(-0.5, 1.0, 1.0)))
	await walk_onto(lob_at.call(Vector3(-3.0, 1.0, 2.6)), lob_at.call(Vector3(-3.0, 1.0, 4.9)))
	check("as it stands the launch is not caught", not on_ledge(4.5))
	# A shove at a cube on the floor.
	lob_cube.global_position = lob_at.call(Vector3(-0.5, 0.4, 0.0))
	lob_cube.linear_velocity = Vector3.ZERO
	await teleport(lob_at.call(Vector3(-0.5, 1.0, 3.0)))
	await look_at_point(lob_cube.global_position)
	r = Spell.cast(runes("shu beh"), player, player)
	var lob_top := 0.0
	for i in 150:
		await physics_frame
		lob_top = maxf(lob_top, lob_cube.global_position.y)
	check("a shove at a cube on the floor sends it along the floor, not up", r.ok() and lob_top < 1.5
			and lob_slot.runes.is_empty())
	# The lob, as a player does it: pick the cube up, step back, look up, push that.
	var lob_stand: Vector3 = lob_at.call(Vector3(-0.5, 1.0, 1.0))
	lob_cube.global_position = lob_stand - shop.global_basis.z * 1.5 + Vector3(0.0, -0.6, 0.0)
	lob_cube.linear_velocity = Vector3.ZERO
	await teleport(lob_stand)
	await look_at_point(lob_cube.global_position)
	check("the cube is at your feet, within reach", player.target == lob_cube)
	player.grab(lob_cube)
	await frames(30)
	check("the other hand carries it, and it is that", player.held == lob_cube and player.indicated_other() == lob_cube)
	var lob_up: Vector3 = (-shop.global_basis.z).rotated(shop.global_basis.x, deg_to_rad(62.0))
	var lob_look: Vector3 = player.camera.global_position + lob_up * 10.0
	await look_at_point(lob_look)
	await frames(40)
	spell("shu beh")
	await say_at(lob_look)
	await frames(60)
	check("push this does nothing to it: this hand points at the sky",
			player.held == lob_cube and lob_slot.runes.is_empty())
	spell("shu leh")
	rest()
	await say_at(lob_look)
	lob_top = 0.0
	for i in 150:
		await physics_frame
		lob_top = maxf(lob_top, lob_cube.global_position.y)
	print("    thrown with one finger, the cube rose to %.1f m" % lob_top)
	check("with one finger it leaves your hand and drops to the floor, short of the ledge",
			player.held == null and lob_cube.global_position.y < 1.0 and lob_slot.runes.is_empty())
	lob_cube.global_position = lob_stand - shop.global_basis.z * 1.5 + Vector3(0.0, -0.6, 0.0)
	lob_cube.linear_velocity = Vector3.ZERO
	await teleport(lob_stand)
	await look_at_point(lob_cube.global_position)
	player.grab(lob_cube)
	await frames(30)
	await look_at_point(lob_look)
	await frames(40)
	strength(3)  # two fingers: a mana for every ten kilograms of it
	await say_at(lob_look)
	lob_top = 0.0
	for i in 240:
		await physics_frame
		lob_top = maxf(lob_top, lob_cube.global_position.y)
	rest()
	print("    the cube rose to %.1f m and came down at %s" % [lob_top,
			shop.to_local(lob_cube.global_position) + Vector3(0.0, 0.0, 3.0 * ROOM)])
	check("push that with three, looking up, sends it out of your hand the way you look, over the parapet onto the plates",
			player.last_cast.ok() and player.held == null and lob_cube.global_position.y > 4.6
			and shop.to_local(lob_cube.global_position).z + 3.0 * ROOM < -2.2)
	check("and the plate it lands on writes the spell on the statue", Array(lob_slot.runes) == draw_this)
	await walk_onto(lob_at.call(Vector3(-3.0, 1.0, 2.6)), lob_at.call(Vector3(-3.0, 1.0, 4.9)))
	print("    ends at %s" % (shop.to_local(player.global_position) + Vector3(0.0, 0.0, 3.0 * ROOM)))
	check("now the launch is caught and you are brought up", on_ledge(4.5))
	await teleport(lob_at.call(Vector3(0.0, 5.5, -5.0)))
	await look_at_point(shop.get_node("Room4Door").magic_center())
	r = Spell.cast(runes("shu beh"), player, player)
	await frames(90)
	check("the door of the fourth workshop room opens", shop.get_node("Room4Door").is_open())

	print("Workshop, fifth room: braziers")
	var br_at := func(local: Vector3) -> Vector3:
		return shop.to_global(Vector3(0.0, 0.0, -4.0 * ROOM) + local)
	var braziers: Array = [1, 2, 3, 4, 5, 6].map(func(n): return shop.get_node("Room5Brazier%d" % n))
	var br_gems: Array = braziers.map(func(b): return b.get_node("Reserve"))
	var br_door = shop.get_node("Room5Door")
	var br_spot: Vector3 = br_at.call(Vector3(1.36, 1.0, 1.18))  # the one patch of floor with every brazier in view
	var br_example: Array[Node3D] = [braziers[0]]
	var br_lit := func() -> float:  # the dimmest of the six
		var dimmest := 1.0
		for b in braziers:
			dimmest = minf(dimmest, b.brightness)
		return dimmest
	var br_full := func() -> float:  # the emptiest gem
		var emptiest := INF
		for g in br_gems:
			emptiest = minf(emptiest, g.level)
		return emptiest
	free_hands()
	rest()
	var br_spell: Array = Array(braziers[0].get_node("Inscription").runes)
	check("six braziers, each carved with a spell that gives its own flame light round after round",
			br_spell.size() == 9 and br_spell[0] == &"cast" and br_spell[1] == &"let" and Array(br_spell.slice(4, 6)) == [&"glow", &"origin"]
			and braziers[0].get_node("Inscription").sealed)
	print("    dimmest flame %.2f, emptiest gem %.2f of %.0f" % [br_lit.call(), br_full.call(), br_gems[0].limit])
	check("all six burn bright, each kept going by its gem, and the gems are nearly full all the while",
			br_lit.call() > 0.9 and br_full.call() > 7.5 and br_gems.all(func(g): return g.feeding() == 1))
	check("the door is iron and weighs half a tonne", br_door.mass == 500.0)
	await teleport(br_at.call(Vector3(0.0, 1.0, 5.0)))
	var br_seen: int = Things.all_like(br_example, player).size()
	print("    braziers in view from the entrance: %d" % br_seen)
	check("from the entrance the pillars hide most of them", br_seen < 4)
	var br_most := 0
	for spot in [Vector3(-3.0, 1.0, 0.2), Vector3(3.0, 1.0, -3.0), Vector3(0.0, 1.0, -4.0), Vector3(0.5, 1.0, 3.5),
			Vector3(-2.5, 1.0, -2.0), Vector3(2.5, 1.0, 3.5)]:
		player.global_position = br_at.call(spot)
		br_most = maxi(br_most, Things.all_like(br_example, player).size())
	check("from six other places about the room at most five are in view", br_most < 6)
	await teleport(br_spot)
	check("from one patch of floor all six are", Things.all_like(br_example, player).size() == 6)
	await look_at_point(braziers[4].magic_center())
	check("a brazier can be pointed at from there", player.indicated() == braziers[4])
	player.read()
	check("and its spell read", slate._reading.size() == 9)
	slate._reading.clear()
	slate.queue_redraw()
	strength(4)
	r = Spell.cast(runes("glow beh"), player, player)
	print("    glow with four at a brazier used %.2f; your rings then held %.2f" % [r.spent, rings.levels[2]])
	check("glow offers a thing mana to burn: it uses a little, and the rest comes back to your rings",
			r.ok() and absf(r.spent - 0.2) < 0.001 and absf(rings.levels[2] - 3.8) < 0.001)
	r = Spell.cast(runes("nu glow beh"), player, player)
	check("a light has no direction to reverse: negated, it fizzles", r.fizzled)
	await look_at_point(br_door.magic_center())
	check("the door is in view from that patch too", player.indicated() == br_door)
	strength(4)
	r = Spell.cast(runes("glow beh"), player, player)
	check("glow at a thing that cannot burn uses nothing, and all of it comes back",
			r.ok() and r.spent == 0.0 and not r.did and rings.levels[2] == 4.0)
	strength(15)
	spell("shu beh")
	await say_at(br_door.magic_center())
	await frames(60)
	check("every ringed finger, fifteen, only rattles it",
			absf(player.last_cast.spent - 15.0) < 0.001 and not br_door.is_open() and br_door.rotation.y == 0.0)
	rest()
	# From the wrong place: the door in view, but not every brazier.
	var br_wrong: Vector3 = br_at.call(Vector3(0.0, 1.0, -3.6))
	await teleport(br_wrong)
	var br_some: Array = Things.all_like(br_example, player)
	await look_at_point(br_door.magic_center())
	await press(KEY_Q)
	check("the other hand is fixed on the door", player.locks[player.THAT_HAND] == br_door)
	await look_at_point(br_some[0].magic_center())
	check("and this is a brazier", Things.host_of(player.indicated()) == br_some[0])
	spell("tap all beh shu leh")
	check("tap all this, shove that: five runes", not slate.misspelled() and slate.spell().size() == 5)
	await say_at(br_some[0].magic_center())
	var br_taps: Array = player.last_cast.shown.filter(func(what): return what.has("tap"))
	print("    from near the door %d braziers are in view; tapping them gave the shove %.1f" % [br_some.size(), player.last_cast.spent])
	check("from a place with only some of them in view, only those are tapped",
			br_some.size() < 6 and br_taps.size() == br_some.size() and player.last_cast.ok())
	await frames(60)
	check("and the door only rattles", not br_door.is_open() and br_door.rotation.y == 0.0)
	check("the tapped braziers have gone out, the others burn on",
			br_some.all(func(b): return b.brightness < 0.3)
			and braziers.filter(func(b): return not b in br_some).all(func(b): return b.brightness > 0.9))
	await frames(300)
	print("    five seconds on, the dimmest is at %.2f and its gem at %.2f" % [br_lit.call(), br_full.call()])
	check("five seconds on they are coming back, and not yet bright", br_lit.call() > 0.3 and br_lit.call() < 0.9)
	await frames(900)
	check("twenty seconds on they burn as before, gems full", br_lit.call() > 0.9 and br_full.call() > 7.5)
	free_hands()
	# From the patch where all six are in view.
	await teleport(br_spot)
	await look_at_point(br_door.magic_center())
	await press(KEY_Q)
	await look_at_point(braziers[4].magic_center())
	check("from the patch: that is the door, this a brazier",
			player.indicated_other() == br_door and player.indicated() == braziers[4])
	rest()
	await say_at(braziers[4].magic_center())
	br_taps = player.last_cast.shown.filter(func(what): return what.has("tap"))
	print("    six braziers and one finger gave the shove %.1f" % player.last_cast.spent)
	check("with one finger out, all six gems are tapped for the one shove",
			player.last_cast.ok() and br_taps.size() == 6 and player.last_cast.spent > 45.0
			and shares(player.last_cast).size() == 1)
	await frames(40)
	check("every light in the room goes out", braziers.all(func(b): return b.brightness < 0.3))
	await frames(60)
	check("and the iron door swings open", br_door.is_open())
	check("tapping ended nothing: each brazier's spell is still going", br_gems.all(func(g): return g.feeding() == 1))
	await frames(1200)
	check("in time the lights are back", br_lit.call() > 0.9)
	free_hands()

	print("Workshop, sixth room: the lift")
	var lift_at := func(local: Vector3) -> Vector3:
		return shop.to_global(Vector3(0.0, 0.0, -5.0 * ROOM) + local)
	var lift_chamber = shop.get_node("Room6Chamber")
	var lift_plate = shop.get_node("Room6Plate")
	var lift_slot = lift_plate.get_node("Inscription")
	var lift_braziers: Array = [1, 2, 3, 4].map(func(n): return shop.get_node("Room6Brazier%d" % n))
	var lift_on_plate: Vector3 = lift_at.call(Vector3(0.0, 1.0, 0.6))
	var lift_up: float = lift_chamber.GALLERY
	# Says the ready spell looking straight down at the plate's inscription,
	# then lets the launch play out, steering for the gallery once above it.
	# Returns how high your feet got.
	var lift_cast := func() -> float:
		player.cast()
		while player.saying >= 0:
			face(writing(lift_plate))
			await physics_frame
		var reached := 0.0
		var steering := false
		for i in 260:
			await physics_frame
			var feet: float = player.global_position.y - 0.9
			reached = maxf(reached, feet)
			if feet > lift_up + 0.4 and not steering:
				steering = true
				player.rotation.y = shop.rotation.y  # toward the gallery
				player.camera.rotation.x = 0.0
				hold_forward(true)
			if steering and shop.to_local(player.global_position).z + 5.0 * ROOM < -3.2:
				hold_forward(false)
		hold_forward(false)
		await frames(5)
		return reached
	var lift_cells: int = (lift_chamber.get_node("Floors").get_used_cells().size()
			+ lift_chamber.get_node("Walls").get_used_cells().size()
			+ lift_chamber.get_node("Fittings").get_used_cells().size())
	print("    the chamber is %d cells of %d kinds of piece" % [lift_cells,
			lift_chamber.get_node("Walls").mesh_library.get_item_list().size()])
	check("the chamber is built on three grid maps from one library of pieces",
			lift_chamber.get_node("Walls") is GridMap and lift_cells > 250
			and lift_chamber.get_node("Walls").mesh_library == lift_chamber.get_node("Fittings").mesh_library
			and lift_chamber.get_node("Walls").mesh_library.find_item_by_name("arcade_0") >= 0)
	check("the plate is carved to shove what is on it and has no trigger line",
			Array(lift_slot.runes) == [&"push", &"this"] and lift_plate.get_node_or_null("Trigger") == null
			and lift_plate.get_meta(Spell.WATCHING, 0) == 0)
	check("the plate has no gem, and four braziers burn round it, each with a gem of five",
			lift_braziers.all(func(b): return b.brightness > 0.9 and b.get_node("Reserve").limit == 5.0)
			and lift_plate.get_node_or_null("Reserve") == null)
	free_hands()
	rest()
	await teleport(lift_on_plate)
	await frames(60)
	check("standing on the plate does nothing by itself", absf(player.global_position.y - 1.0) < 0.1)
	await look_at_point(writing(lift_plate))
	check("looking down, the plate's inscription is at your feet to be pointed at", player.indicated() == lift_slot)
	spell("zu beh")
	var lift_top: float = await lift_cast.call()
	print("    the plate cast with one finger out: feet reach %.2f m (the gallery is at %.1f)" % [lift_top, lift_up])
	check("cast with one finger out, the plate lifts you a hand's breadth", lift_top > 0.3 and lift_top < 1.0)
	await teleport(lift_on_plate)
	await look_at_point(writing(lift_plate))
	strength(15)
	lift_top = await lift_cast.call()
	print("    with every ring you start with: feet reach %.2f m" % lift_top)
	check("with every ring you start with it lifts you six metres: not as far as the gallery",
			lift_top > 5.6 and lift_top < lift_up - 0.6 and player.global_position.y < 2.0)
	rest()
	await teleport(lift_on_plate)
	await look_at_point(lift_braziers[0].magic_center())
	check("a brazier can be pointed at from the plate", Things.host_of(player.indicated()) == lift_braziers[0])
	await press(KEY_E)
	check("the ringed hand is fixed on it", Things.host_of(player.locks[player.THIS_HAND]) == lift_braziers[0])
	await look_at_point(writing(lift_plate))
	check("and the other hand follows your look to the plate's inscription",
			player.indicated_other() == lift_slot and Things.host_of(player.indicated()) == lift_braziers[0])
	check("all four braziers are in view from the plate", Things.all_like([lift_braziers[0]] as Array[Node3D], player).size() == 4)
	spell("tap beh zu leh")
	lift_top = await lift_cast.call()
	print("    with one brazier tapped for it: feet reach %.2f m" % lift_top)
	check("the plate's spell cast with one brazier's gem tapped for it has six, and lifts you a third of the way",
			player.last_cast.ok() and lift_top > 2.0 and lift_top < lift_up - 0.5)
	await teleport(lift_on_plate)
	await frames(900)  # until that brazier burns again
	await look_at_point(writing(lift_plate))
	check("the hand is still on the brazier", Things.host_of(player.locks[player.THIS_HAND]) == lift_braziers[0])
	spell("tap all beh zu leh")
	check("tap all this, cast that: five runes", not slate.misspelled() and slate.spell().size() == 5)
	lift_top = await lift_cast.call()
	var lift_taps: Array = player.last_cast.shown.filter(func(what): return what.has("tap"))
	print("    with all four tapped: the shove had %.1f, feet reach %.2f m; you end at %s" % [player.last_cast.spent,
			lift_top, shop.to_local(player.global_position) + Vector3(0.0, 0.0, 5.0 * ROOM)])
	check("with all four tapped the plate has their twenty on top of your one", player.last_cast.ok()
			and lift_taps.size() == 4 and player.last_cast.spent > 19.5)
	check("it lifts you past the gallery, and you come down on it",
			lift_top > lift_up + 0.5 and on_ledge(lift_up)
			and shop.to_local(player.global_position).z + 5.0 * ROOM < -2.2)
	check("the braziers went out as you rose, and are still coming back as you land",
			lift_braziers.all(func(b): return b.brightness < 0.9 and b.get_node("Reserve").level < 4.5))
	free_hands()
	player.rotation.y = shop.rotation.y
	player.camera.rotation.x = 0.0
	hold_forward(true)
	for i in 200:
		await physics_frame
		if player.global_position.distance_to(main.get_node("Hub").global_position) < 6.0:
			break
	hold_forward(false)
	await frames(5)
	check("the gate on the gallery lets you out in the hub",
			player.global_position.distance_to(main.get_node("Hub").global_position) < 6.0)
	# Measured, not checked: one brazier and every ring you start with.
	await teleport(lift_on_plate)
	await frames(900)
	await look_at_point(lift_braziers[0].magic_center())
	await press(KEY_E)
	await look_at_point(writing(lift_plate))
	strength(15)
	spell("tap beh zu leh")
	lift_top = await lift_cast.call()
	print("    another way, one brazier and every finger out: feet reach %.2f m, ending %s the gallery"
			% [lift_top, "on" if on_ledge(lift_up) else "below"])
	free_hands()
	rest()

	print("The small tower")
	var tower: Node3D = main.get_node("Tower")
	var pad = tower.get_node("Pad")
	var on_pad: Vector3 = tower.to_global(Vector3(0.0, 1.0, 0.0))
	# Stands on the pad with the fingers that count [param amount] held out,
	# says cast this looking down at it, and holds toward
	# [param yaw] while the lift plays out. Returns where you end, in the tower.
	var ride := func(amount: int, yaw: float) -> Vector3:
		free_hands()
		await teleport(on_pad)
		strength(amount)
		spell("zu beh")
		await look_at_point(writing(pad))
		player.cast()
		while player.saying >= 0:
			face(writing(pad))
			await physics_frame
		player.rotation.y = yaw
		player.camera.rotation.x = 0.0
		hold_forward(true)
		await frames(200)
		hold_forward(false)
		await frames(20)
		return tower.to_local(player.global_position)
	await teleport(main.get_node("Hub").global_position + Vector3(-3.9, 1.0, -3.5))
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	hold_forward(true)
	for i in 120:
		await physics_frame
		if player.global_position.distance_to(tower.global_position) < 8.0:
			break
	hold_forward(false)
	await frames(10)
	check("a gate in the hub leads to the ground floor of the small tower, facing the shaft",
			main.get_node("Hub/TowerGate").title == "Tower"
			and tower.to_local(player.global_position).distance_to(Vector3(0.0, 1.0, 3.2)) < 1.0)
	check("the pad in the shaft is carved to shove what is on it, and has no trigger line and no gem",
			Array(pad.get_node("Inscription").runes) == [&"push", &"this"] and pad.get_node_or_null("Trigger") == null
			and pad.get_node_or_null("Reserve") == null)
	check("the tower is built of the same pieces, and four doorways open out of the shaft, each on a side of its own",
			tower.get_node("Dressing/Fittings") is GridMap and tower.get_node("Dressing").DOORS.size() == 5
			and tower.get_node("Dressing/Fittings").get_used_cells().size() == 40)
	rest()
	await teleport(on_pad)
	await look_at_point(writing(pad))
	check("standing on the pad, its inscription is at your feet", player.indicated() == pad.get_node("Inscription"))
	strength(0)
	r = Spell.cast(runes("zu beh"), player, player)
	await frames(60)
	check("cast with your hand a fist, its shove comes to nothing: it has nothing of its own to shove with",
			r.ok() and r.ran_dry and absf(player.global_position.y - on_pad.y) < 0.1)
	rest()
	var ended: Vector3 = await ride.call(6, 0.0)
	print("    six fingers, holding north: ends at %s" % ended)
	check("with six held out, cast this lifts you, short of the first doorway", ended.y < 2.0 and ended.z > -1.0)
	ended = await ride.call(7, 0.0)
	print("    seven, a hand's breadth short by the reckoning: ends at %s" % ended)
	ended = await ride.call(8, 0.0)
	print("    eight, holding north: ends at %s" % ended)
	check("with eight, the green ring alone, you come out of the north doorway onto the first floor up",
			absf(ended.y - 3.9) < 0.1 and ended.z < -1.2)
	ended = await ride.call(13, -PI / 2.0)
	print("    thirteen, holding east: ends at %s" % ended)
	check("thirteen does not reach the second floor up", ended.y < 5.0)
	ended = await ride.call(15, -PI / 2.0)
	print("    fifteen, every ring you start with, holding east: ends at %s" % ended)
	check("all four rings, fifteen, do: out of the east doorway",
			absf(ended.y - 6.9) < 0.1 and ended.x > 1.2)
	check("a ring turns in the air on that floor, round the far side of the shaft", tower.get_node_or_null("Ring16") != null
			and not rings.owned[4] and rings.out[4])
	check("it is a quick one: it fills in a beat, where the rings you start with take twelve seconds",
			tower.get_node("Ring16").fill_time == rings.QUICK and rings.fill_times[3] == rings.FILL_TIME)
	await k_walk.call([tower.to_global(Vector3(3.0, 6.9, -3.0)), tower.to_global(Vector3(-3.0, 6.9, -3.0)),
			tower.to_global(Vector3(-3.3, 6.9, -0.3))])
	check("walking into the ring puts it on: a fifth ring, of sixteen, on the other hand's index finger",
			rings.owned[4] and rings.SIZES[4] == 16.0 and tower.get_node_or_null("Ring16") == null)
	check("it shows on screen beside the others, and on the hand", slate._shown_rings() == [4, 0, 1, 2, 3]
			and player._gem_meshes.filter(func(g): return g.visible).size() == 5)
	check("that finger was out, so the ring gives at once: fifteen and sixteen", rings.gives(4) and rings.strength() == 31.0)
	ended = await ride.call(20, PI / 2.0)
	print("    twenty, holding west: ends at %s" % ended)
	check("twenty does not reach above the second", ended.y < 8.0)
	ended = await ride.call(24, PI)
	print("    twenty-four, holding south: ends at %s" % ended)
	check("the new ring and the green one, twenty-four, onto the third by the south doorway",
			absf(ended.y - 9.9) < 0.1 and ended.z > 1.2)
	ended = await ride.call(28, PI / 2.0)
	print("    twenty-eight, holding west: ends at %s" % ended)
	check("twenty-eight does not reach the fourth", ended.y < 11.0)
	ended = await ride.call(31, PI / 2.0)
	print("    thirty-one, holding west: ends at %s" % ended)
	check("all five rings, thirty-one, onto the fourth and highest, by the west doorway",
			absf(ended.y - 12.9) < 0.1 and ended.x < -1.2)
	ended = await ride.call(31, 0.0)
	print("    thirty-one, holding north: ends at %s" % ended)
	check("with more than a floor needs, holding toward its doorway still takes you out there", absf(ended.y - 3.9) < 0.1
			and ended.z < -1.2)
	# Down again: step into the shaft from the top.
	await teleport(tower.to_global(Vector3(-3.0, 13.0, 0.0)))
	player.rotation.y = -PI / 2.0
	hold_forward(true)
	await frames(38)  # as far as the middle of the shaft, and no further: holding on would take you out a doorway below
	hold_forward(false)
	await frames(150)
	check("stepping into the shaft from the top floor brings you down onto the pad",
			tower.to_local(player.global_position).distance_to(Vector3(0.0, 1.0, 0.0)) < 1.0)
	await teleport(tower.to_global(Vector3(0.0, 13.0, -3.0)))
	player.rotation.y = 0.0
	hold_forward(true)
	for i in 120:
		await physics_frame
		if player.global_position.distance_to(main.get_node("Hub").global_position) < 6.0:
			break
	hold_forward(false)
	await frames(5)
	check("and a gate on the top floor lets you out in the hub",
			player.global_position.distance_to(main.get_node("Hub").global_position) < 6.0)
	rest()

	print("FAILURES: %d" % failures)
	quit(failures)


## Casting by saying a spell into the microphone. What the recogniser makes
## of a voice is only tried where it has been built, and with a voice of the
## machine's own standing in for yours where there is one (a Mac).
func said_yourself() -> void:
	print("Saying a spell yourself")
	var hearing: Node = player.hearing
	spell("ku shu em")
	var before: Spell.Result = player.last_cast
	var whole: Array[Dictionary] = []
	for rune: StringName in [Runes.QUOTE, Runes.PUSH, Runes.CASTER]:
		whole.append({"word": slate.names[rune].to_lower(), "item": rune, "conf": 1.0, "start": 0.0, "end": 0.0})
	var spoiled := whole.duplicate()
	spoiled.insert(1, {"word": "[unk]", "item": &"", "conf": 1.0, "start": 0.0, "end": 0.0})
	player._on_heard(spoiled)
	check("a spell with a sound in it that was no rune is not cast",
			player.last_cast == before and slate._heard == [Runes.QUOTE, &"", Runes.PUSH, Runes.CASTER]
			and player.heard_in_all == 1 and player.heard_right == 0)
	player._on_heard(whole)
	check("a spell heard whole is cast as it was heard, and shown over the words it was heard as",
			player.last_cast != before and player.last_cast.ok() and not player.last_cast.acted
			and slate._heard == [Runes.QUOTE, Runes.PUSH, Runes.CASTER]
			and Array(slate._heard_as) == ["ku 100", "shu 100", "em 100"])
	check("and counted as heard the way the ready spell is written", player.heard_in_all == 2 and player.heard_right == 1)
	var none: Array[Dictionary] = []
	player._on_heard(none)
	check("nothing heard is nothing cast, and not counted", slate._heard_note == "nothing heard" and player.heard_in_all == 2)
	if not hearing.can_hear():
		await hold(player.TALK_KEY, true)
		check("where nothing can be heard the talk key says why",
				not hearing.listening and slate._heard_note.begins_with("cannot hear"))
		await hold(player.TALK_KEY, false)
		print("  (the recogniser is not here, so hearing a voice was not tried: %s)" % hearing.why_not)
		return
	var words: Dictionary = slate.vocabulary()
	check("the names of the runes in the book are what is listened for, or words that sound like them",
			words.get("shu") == Runes.PUSH and words.get("ku") == Runes.QUOTE and words.get("bay") == Runes.THIS
			and words.get("lay") == Runes.THAT and not words.has("beh") and Array(hearing.heard_as("beh")) == ["bay"])
	check("a name that is no word the recogniser knows cannot be said", hearing.heard_as("zzyzx").is_empty())
	await hold(player.TALK_KEY, true)
	check("holding the talk key listens", hearing.listening and slate._heard_note == "listening")
	var recorded := OS.get_cache_dir().path_join("rune_said.wav")
	if OS.get_name() == "macOS":
		OS.execute("say", ["-v", "Samantha", "-o", recorded, "--data-format=LEI16@16000", "ku shu em"])
		var bytes := FileAccess.get_file_as_bytes(recorded)
		var at := 12
		while at + 8 <= bytes.size():  # find the sound in the file
			var size := bytes.decode_u32(at + 4)
			if bytes.slice(at, at + 4).get_string_from_ascii() == "data":
				hearing.hear_pcm(bytes.slice(at + 8, at + 8 + size))
				break
			at += 8 + size + (size & 1)
		DirAccess.remove_absolute(recorded)
	before = player.last_cast
	await hold(player.TALK_KEY, false)
	check("letting it go stops listening", not hearing.listening and hearing.busy())
	var waited := 0
	while hearing.busy() and waited < 600:
		await physics_frame
		waited += 1
	check("and what was said is made out soon after", not hearing.busy())
	if OS.get_name() == "macOS":
		var said_runes: Array[StringName] = []
		for word in player.heard:
			said_runes.append(word["item"])
		print("    heard: ", said_runes, " as ", Array(slate._heard_as))
		check("a voice saying ku shu em is heard as that, and it is cast",
				said_runes == [Runes.QUOTE, Runes.PUSH, Runes.CASTER] and player.last_cast != before
				and player.last_cast.ok())
	else:
		check("with nothing said, nothing is cast", player.last_cast == before)
