extends CharacterBody3D
## First-person controller: walk, look, point at things, carry them, and cast
## the ready spell. Everything else magic does, it does through that spell.
##
## You have two hands, and each indicates one thing: `this` is what the
## dominant hand points at, `that` what the other does. A hand follows your
## look until it is fixed on something: Q fixes the left hand and E the
## right on whatever the crosshair is on, and the hand stays on it while you
## look elsewhere. The same key again, on that thing or on nothing, frees
## it. A fixed hand lets go by itself when something comes between the hand
## and what it points at, or when that is too far off. The other hand also
## does the carrying, and while it carries it points at nothing else: what
## it holds is its `that`.
##
## A spell is cast by saying it, and saying it takes time: each rune takes
## as long as the name you give it takes to say. Nothing happens until the
## last rune is said; then the whole spell is carried out at once, and what
## each hand points at in that moment is its `this` and `that`. Where you
## looked while saying it does not matter: two things at once take two
## hands. Casting again, or readying another spell, before the end breaks
## it off with nothing done.
##
## Your mana is in the rings on the fingers of your dominant hand, and a
## ring gives only while its finger is held out. Z, X, C and V are that
## hand's four fingers as they lie in view, each key holding its finger out
## or curling it, and F opens the whole hand, or clenches it to a fist if it
## is open already. A spell shoves with all that the fingers held out have,
## so they are how hard it shoves: the rings hold 1, 2, 4 and 8. The other
## hand's fingers are bare until rings are found for them, each holding
## twice the one before; holding Q or E while pressing those keys moves the
## fingers of the left or the right hand. A tap of Q or E alone fixes that
## hand, as above.
##
## Keys 1 to 8 ready one of eight spells. Each spell has its own setting of
## the ringed fingers, kept in the book: readying a spell sets the fingers
## so, and pressing its key again sets them back after you have moved them.

const Pickable := preload("res://pickable.gd")
const Slate := preload("res://ui/slate.gd")
const Spell := preload("res://magic/spell.gd")
const Things := preload("res://magic/things.gd")
const Voice := preload("res://magic/voice.gd")
const Runes := preload("res://magic/runes.gd")
const Reserve := preload("res://magic/reserve.gd")
const Rings := preload("res://magic/rings.gd")
const Hearing := preload("res://magic/hearing.gd")
const Sculpt := preload("res://tower/sculpt.gd")

const SPEED := 5.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.002
const SIGHT := 20.0         ## How far away you can indicate a thing (m).
const REACH := 4.0          ## How far away you can grab one (m).
const HOLD_DISTANCE := 2.0  ## How far in front of the camera a held object floats (m).
const HOLD_STIFFNESS := 12.0
const KNOCK_FRICTION := 30.0
const MASS := 80.0  ## What you weigh (kg), whatever you carry: a shove moves you by that.

const THIS_HAND := 0  ## The dominant hand: what `this` goes by.
const THAT_HAND := 1  ## The other hand: `that`, and the one that carries.
const HAND_COLORS: Array[Color] = [Color(1.0, 0.8, 0.35), Color(0.5, 0.85, 1.0)]
const HAND_AT := Vector3(0.34, -0.3, -0.35)  ## Where the right hand is, from the eye, for what it can see; the left is its mirror image.
const SHOULDER := Vector3(0.38, -0.42, -0.05)  ## Where the right arm swings from, from the eye.
const ARM_SWING := deg_to_rad(38.0)  ## How far from straight ahead an arm swings: the hand stays in view.
const HOLD_ASIDE := 0.55  ## How far to the carrying hand's side a held object floats (m).
const SKIN := Color(0.78, 0.72, 0.64)
const SLEEVE := Color(0.14, 0.18, 0.4)  ## What you wear to the wrist.
const BRASS := Color(0.86, 0.64, 0.26)  ## The band of a ring.
const WRIST := 0.66       ## From the shoulder to the wrist (m).
const PALM := 0.095       ## From the wrist to where the fingers begin (m).
const FINGER_PITCH := 0.027  ## From one finger to the next (m).
const FINGER_BONES: Array[float] = [0.042, 0.03, 0.024]  ## How long the three bones of a finger are, from the knuckle out (m).
const FINGER_SIZES: Array[float] = [0.94, 1.06, 1.0, 0.8]  ## How long each finger is beside that, from the index finger to the little one.
const SPREAD := 0.07      ## How far each finger leans from the next, the hand open (rad).
const CURL := -1.5        ## How far a curled finger is folded under at the knuckle (rad).
const CURL_ON: Array[float] = [1.05, 0.75]  ## And at its two other joints, beside that.
const CURL_SPEED := 14.0  ## How fast a finger curls or straightens (rad/s).
const RAISED := 0.95      ## How far back a free hand is bent at the wrist: its back to you, the fingers up (rad).
const POINTING := 0.12    ## And a hand that is fixed on something: nearly straight, at the thing.
const CARRYING := 0.55    ## And the hand that carries: held out to what it holds up.
const FLICK := 0.75       ## How far forward the ringed hand snaps as a spell goes (rad),
const FLICK_TIME := 0.28  ## and how long that takes, there and back (s).
const HAND_SIZE := 1.25   ## How much larger than life a hand is drawn, so that its rings can be told apart.
const LOWERED := 0.5       ## How far a hand that is a fist drops, out of your view (m),
const LOWER_TIME := 0.22  ## and how long it takes to drop or to come up (s).
const FINGERS := 4  ## On a hand.
const FINGER_KEYS: Array[Key] = [KEY_Z, KEY_X, KEY_C, KEY_V]  ## One for each finger, as they lie in view from left to right.
const TALK_KEY := KEY_R  ## Held while a spell is said into the microphone.

var slate: Slate
var rings: Rings      ## Your mana: a ring on each finger of the dominant hand, and places for four more on the other.
var camera: Camera3D
var target: Node3D    ## The thing the crosshair is on right now, or null.
var aim: Node3D       ## The inscription on it the crosshair is on, or null.
var held: Pickable    ## What we are carrying, or null.
var right_handed := true  ## Which hand is the dominant one.
var locks: Array[Node3D] = [null, null]  ## What each hand is fixed on, or null while it follows your look.
var knock := Vector3.ZERO  ## Sideways velocity from spells, on top of walking.
var _knock_moved := Vector3.ZERO  ## What that was when you last moved: the part of it your velocity already shows.
var saying := -1           ## Which rune of the spell being spoken is being said; -1 when silent.
var last_cast: Spell.Result  ## What came of the last spell spoken to its end.
var _awaited: Spell.Result  ## A spell of yours that was still going when the book showed what came of it.
var said := PackedStringArray()  ## The names said so far in the spell being spoken, or the last one.
var hearing: Hearing  ## What hears a spell you say yourself.
var heard: Array[Dictionary] = []  ## The last spell you said, as it was heard: see Hearing.heard.
var heard_right := 0  ## How many spells you said were heard as the ready spell is written,
var heard_in_all := 0  ## and how many you said in all: for finding out how well names are told apart.

var _speech := 0  ## Counts spells begun, so one broken off knows it was.
var _look_point := Vector3.ZERO  ## Where the crosshair lands, if it lands on a thing.
var _lock_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## Where on its thing each fixed hand points, in that thing's own space.
var _arms: Array[Node3D] = []    ## The two hands as drawn, by hand.
var _beams: Array[MeshInstance3D] = []
var _fingers: Array[Array] = [[], []]  ## Each finger where it bends at the knuckle, by hand and finger.
var _joints: Array[Array] = [[], []]   ## Its two other joints, by hand and finger.
var _wrists: Array[Node3D] = []        ## Where each hand bends at the wrist.
var _thumbs: Array[Node3D] = []        ## Where each thumb bends.
var _flick := 0.0  ## How far through its snap forward the ringed hand is: 1 as a spell goes, down to 0.
var _lowered: Array[float] = [0.0, 0.0]  ## How far each hand has dropped out of view: 0 up, 1 gone.
var _folded: Array[float] = [0.0, 0.0]   ## How far each hand is closed: 0 open, 1 a fist.
var _gems: Array[StandardMaterial3D] = []  ## The gem on each ring, by ring.
var _gem_meshes: Array[MeshInstance3D] = []  ## And what shows it.
var _hand_keys := {}  ## Q or E while it is down -> whether a finger key was pressed meanwhile.


func _ready() -> void:
	add_to_group(Things.GROUP)

	rings = Rings.new()
	rings.name = "Reserve"
	add_child(rings)
	slate.reserve = rings

	hearing = Hearing.new()
	hearing.name = "Hearing"
	add_child(hearing)
	hearing.heard.connect(_on_heard)
	slate.hearing = hearing

	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var collider := CollisionShape3D.new()
	collider.shape = capsule
	add_child(collider)

	camera = Camera3D.new()
	camera.position.y = 0.7
	add_child(camera)
	camera.make_current()
	_add_hands()

	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == TALK_KEY and not event.pressed:
		stop_listening()  # even with the book open: the key must not stick
	if slate.is_open():
		return  # the keyboard is busy writing spells
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and captured:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		camera.rotation.x = clampf(
				camera.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed:
		if not captured:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if held:
				drop()
			elif target is Pickable and target.liftable and _distance_to(target) <= REACH:
				grab(target)
			else:
				read()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cast()
	elif event is InputEventKey and not event.echo:
		var key: Key = event.physical_keycode
		if key == KEY_Q or key == KEY_E:
			# Held with a finger key it chooses the hand; tapped alone it
			# fixes that hand, when it is let go.
			if event.pressed:
				_hand_keys[key] = false
			elif _hand_keys.has(key):
				if not _hand_keys[key]:
					point(_hand_on(key))
				_hand_keys.erase(key)
		elif not event.pressed:
			pass
		elif key == TALK_KEY:
			listen()
		elif key == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif key >= KEY_1 and key <= KEY_8:
			select(key - KEY_1)
		elif key in FINGER_KEYS:
			var hand := _chosen_hand()
			toggle_finger(hand, finger_on_key(hand, FINGER_KEYS.find(key)))
		elif key == KEY_F:
			open_or_clench(_chosen_hand())


func _physics_process(delta: float) -> void:
	if saying >= 0 and slate.is_open():
		break_off()  # the book is open: there is no pointing to note
	_move(delta)
	_update_target()
	_keep_locks()
	_carry()
	_draw_hands()
	_show_late()


## Shows in the book what came of a spell that was still going when it was
## first shown: a spell that casts another is, for a beat, and what it
## casts may fizzle or come to nothing. Only that is shown again: a spell
## that went well has been shown already.
func _show_late() -> void:
	if _awaited == null or _awaited.running:
		return
	var result := _awaited
	_awaited = null
	if not result.ok() or not _came_of(result):
		slate.show_cast(result.ok(), _came_of(result))


func _move(delta: float) -> void:
	var typing := slate.is_open()
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_physical_key_pressed(KEY_SPACE) and not typing:
		velocity.y = JUMP_VELOCITY

	var input := Vector2.ZERO
	if not typing:
		input = Vector2(
			float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var direction := (global_basis * Vector3(input.x, 0.0, input.y)).normalized()
	velocity.x = direction.x * SPEED + knock.x
	velocity.z = direction.z * SPEED + knock.z
	_knock_moved = knock
	move_and_slide()
	if is_on_ceiling() and velocity.y > 0.0:
		velocity.y = 0.0  # a head against the ceiling: you stop rising and fall

	if is_on_floor():
		knock = knock.move_toward(Vector3.ZERO, KNOCK_FRICTION * delta)


## Casts a ray from the centre of the screen and remembers the thing it hits.
func _update_target() -> void:
	var from := camera.global_position
	var to := from - camera.global_basis.z * SIGHT
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = _own_bodies()  # you look past what you carry
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	var new_target: Node3D = null
	var new_aim: Node3D = null
	if not hit.is_empty():
		_look_point = hit.position
		new_target = Things.resolve(hit.collider)
		var landed := Things.landed_on(hit.collider, from, hit.position)
		new_aim = landed if landed != new_target else null

	if new_aim != aim:
		if is_instance_valid(aim):
			aim.highlight(false)
		if new_aim:
			new_aim.highlight(true)
		aim = new_aim

	if new_target != target:
		if is_instance_valid(target):
			Things.highlight(target, false)
		if new_target:
			Things.highlight(new_target, true)
		target = new_target


## Fixes a hand on what the crosshair is on, or frees it if that is nothing
## or what it is fixed on already. The carrying hand cannot point.
func point(hand: int) -> void:
	if hand == THAT_HAND and held != null:
		return
	var seen := looked_at()
	if seen == null or seen == locks[hand]:
		locks[hand] = null
		return
	locks[hand] = seen
	_lock_points[hand] = Things.host_of(seen).to_local(_look_point)


## What the crosshair is on: an inscription if it is on one, else the thing.
func looked_at() -> Node3D:
	return aim if is_instance_valid(aim) else target


## Where a hand is, in the world.
func hand_position(hand: int) -> Vector3:
	var right: bool = (hand == THIS_HAND) == right_handed
	return camera.global_transform * Vector3(HAND_AT.x if right else -HAND_AT.x, HAND_AT.y, HAND_AT.z)


## The point in the world a fixed hand points at.
func lock_point(hand: int) -> Vector3:
	return Things.host_of(locks[hand]).to_global(_lock_points[hand])


## Frees a fixed hand whose thing is gone or too far off, or that has
## something between itself and what it points at. It is the hand that has
## to see it, not you.
func _keep_locks() -> void:
	for hand: int in [THIS_HAND, THAT_HAND]:
		var fixed := locks[hand]
		if fixed == null:
			continue
		if not is_instance_valid(fixed) or not fixed.is_inside_tree():
			locks[hand] = null
			continue
		var host := Things.host_of(fixed)
		if not host.is_in_group(Things.GROUP):
			locks[hand] = null  # it is no longer a thing to point at
			continue
		var from := hand_position(hand)
		var to := lock_point(hand)
		if from.distance_to(to) > SIGHT:
			locks[hand] = null
			continue
		var query := PhysicsRayQueryParameters3D.create(from, to)
		query.exclude = _own_bodies()
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty() or hit.position.distance_to(to) < 0.05:
			continue
		var struck := Things.resolve(hit.collider)
		if struck == null or not (struck == host or host.is_ancestor_of(struck)):
			locks[hand] = null  # something has come in between


## Your own body and what you carry: what a look or a pointing hand passes.
func _own_bodies() -> Array[RID]:
	var own: Array[RID] = [get_rid()]
	if held != null:
		own.append(held.get_rid())
	return own


## Pulls the held object toward a point in front of the camera, on the side
## of the hand that carries. It stays a normal rigid body, so it still
## collides with the room and other objects.
func _carry() -> void:
	if held == null:
		return
	var side := -1.0 if right_handed else 1.0
	var hold_point := (camera.global_position - camera.global_basis.z * HOLD_DISTANCE
			+ camera.global_basis.x * side * HOLD_ASIDE)
	held.linear_velocity = (hold_point - held.global_position) * HOLD_STIFFNESS
	held.angular_velocity *= 0.8


func grab(object: Pickable) -> void:
	locks[THAT_HAND] = null  # the hand that carries points at nothing else
	held = object
	held.holder = self
	held.gravity_scale = 0.0
	add_collision_exception_with(held)  # so you can't surf on what you carry


func drop() -> void:
	held.gravity_scale = 1.0
	held.holder = null
	remove_collision_exception_with(held)
	held = null


## Puts you somewhere else at once, standing still and looking along
## [param yaw]. What you were carrying stays behind.
func arrive(pos: Vector3, yaw: float) -> void:
	if held != null:
		drop()
	global_position = pos
	velocity = Vector3.ZERO
	knock = Vector3.ZERO
	rotation.y = yaw
	camera.rotation.x = 0.0


## Says the ready spell aloud, a rune at a time, and casts it when the last
## rune has been said, with what each hand points at then. While a spell is
## being said this breaks it off instead.
func cast() -> void:
	if not slate.has_book:
		return  # nothing to cast from
	if saying >= 0:
		break_off()
		return
	if slate.misspelled():
		slate.show_cast(false)
		return
	var runes := slate.spell().duplicate()
	var words := slate.chant_words()  # a name for each rune, as the player calls it
	_speech += 1
	var ticket := _speech
	said = PackedStringArray()
	for i in runes.size():
		saying = i
		slate.show_saying(i)
		if i < words.size():
			said.append(words[i])
			Voice.say(words[i])
		await get_tree().create_timer(rune_time(i), false, true).timeout
		if ticket != _speech:
			return  # broken off
	saying = -1
	slate.show_saying(-1)
	last_cast = Spell.cast(runes, self, self)
	_awaited = last_cast
	_flick = 1.0
	slate.show_cast(last_cast.ok(), _came_of(last_cast))


## How long the rune at [param index] of the ready spell takes to say (s).
func rune_time(index: int) -> float:
	var words := slate.chant_words()
	return Voice.time_of(words[index] if index < words.size() else "")


## Stops the spell being said. Nothing of it has happened.
func break_off() -> void:
	if saying < 0:
		return
	_speech += 1
	saying = -1
	slate.show_saying(-1)
	Voice.stop()


## Starts listening for a spell you say yourself, for as long as the talk
## key is held. What you say is the spell: the book's ready spell has no
## part in it. Only the names of runes in the book are listened for, and the
## names its spells give things with let.
func listen() -> void:
	if not slate.has_book:
		return
	break_off()
	if not hearing.can_hear():
		slate.show_deaf()
		return
	hearing.begin(slate.vocabulary())
	slate.show_listening()


## Stops listening. The spell is cast once the last of it has been made out.
func stop_listening() -> void:
	hearing.end()


## Casts what was heard, with what your hands point at now. A sound that
## was no rune's name spoils the spell, and nothing is cast.
func _on_heard(words: Array[Dictionary]) -> void:
	heard = words
	var runes: Array[StringName] = []
	for word in words:
		runes.append(word["item"])
	var outcome := ""
	if runes.is_empty():
		slate.show_heard(words, false, false)
	elif &"" in runes:
		outcome = "not cast, part of it was no rune"
		slate.show_heard(words, false, false)
	else:
		last_cast = Spell.cast(runes, self, self)
		_awaited = last_cast
		_flick = 1.0
		outcome = "cast" if last_cast.ok() else "fizzled"
		slate.show_heard(words, last_cast.ok(), _came_of(last_cast))
	# For finding out how well names are told apart: say the ready spell
	# and this keeps count of how often it was heard as written.
	var line := PackedStringArray()
	for word in words:
		var item: StringName = word["item"]
		var given: String = "?" if item == &"" else (slate.names[item] if slate.names.has(item) else Runes.name_of(item))
		var as_word: String = "" if given.to_lower() == word["word"] else " (as %s)" % word["word"]
		line.append("%s%s %d%%" % [given, as_word, roundi(word["conf"] * 100.0)])
	if runes.is_empty():
		print("Heard nothing.")
		return
	heard_in_all += 1
	heard_right += int(runes == slate.spell())
	print("Heard: %s. It was %s. As the ready spell is written: %s (%d of %d so far)" % [", ".join(line), outcome,
			"yes" if runes == slate.spell() else "no", heard_right, heard_in_all])


## Readies another of the eight spells, breaking off one being said, and
## sets the ringed fingers as that spell has them in the book. Readying the
## spell that is ready already sets them back so.
func select(slot: int) -> void:
	break_off()
	slate.select(slot)
	slate.apply_preset()


## Casts the ready spell at once and unspoken, with what your hands point at
## right now. No key does this: it is for trying a spell out
## without the time it takes to say.
func cast_now() -> void:
	if not slate.has_book:
		return
	if slate.misspelled():
		slate.show_cast(false)
		return
	var result := Spell.cast(slate.spell(), self, self)
	_awaited = result
	_flick = 1.0
	slate.show_cast(result.ok(), _came_of(result))


## Whether anything came of a spell, for the book to show. One whose shoves
## found nothing to draw on, and that did nothing else, came to nothing.
func _came_of(result: Spell.Result) -> bool:
	if result.ran_dry and not result.did:
		return false
	return result.acted or result.running


## Brings up the spell written on the thing we are pointing at, to look at
## closely. Reading reaches as far as pointing does.
func read() -> void:
	if target == null:
		return
	if target.has_method("read_by"):
		target.read_by(self)  # a book, not an inscription
		return
	# Every inscription on it, its carved trigger first, one to a line.
	var lines: Array[StringName] = []
	for slot_name in ["Trigger", "Inscription"]:
		var slot := target.get_node_or_null(slot_name)
		if slot != null and not slot.runes.is_empty():
			if not lines.is_empty():
				lines.append(slate.LINE_BREAK)
			lines.append_array(slot.runes)
	if not lines.is_empty():
		slate.read(lines)


## Takes up a spellbook that was lying somewhere.
func find_book() -> void:
	slate.find_book()


## The hand Q or E stands for: the left or the right.
func _hand_on(key: Key) -> int:
	return (THIS_HAND if right_handed else THAT_HAND) if key == KEY_E else (THAT_HAND if right_handed else THIS_HAND)


## The hand the finger keys move just now: the one whose key is held, or
## else the dominant one, the one with the rings.
func _chosen_hand() -> int:
	var chosen := THIS_HAND
	for key: Key in _hand_keys:
		_hand_keys[key] = true  # it was held for this, not tapped
		chosen = _hand_on(key)
	return chosen


## The finger of [param hand] that the [param key]th finger key moves,
## counted from the left: the fingers as they lie in view, so the index
## finger is the key nearest the other hand's.
func finger_on_key(hand: int, key: int) -> int:
	var right: bool = (hand == THIS_HAND) == right_handed
	return key if right else FINGERS - 1 - key


## The place for a ring on a finger: 0 is the index finger.
func ring_on(hand: int, finger: int) -> int:
	return finger if hand == THIS_HAND else Rings.HAND + finger


## Whether a finger is held out.
func finger_out(hand: int, finger: int) -> bool:
	return rings.out[ring_on(hand, finger)]


## Holds a finger out if it is curled, or curls it.
func toggle_finger(hand: int, finger: int) -> void:
	rings.toggle(ring_on(hand, finger))


## Stretches out every finger of a hand, or clenches it into a fist if they
## are all out already.
func open_or_clench(hand: int) -> void:
	var open := true
	for finger in FINGERS:
		open = open and finger_out(hand, finger)
	for finger in FINGERS:
		rings.hold_out(ring_on(hand, finger), not open)


## Which way a shove sends what you are carrying: the way you look.
func held_way() -> Vector3:
	return -camera.global_basis.z


## What the dominant hand indicates: what it is fixed on, or else what you
## look at.
func indicated() -> Node3D:
	return locks[THIS_HAND] if is_instance_valid(locks[THIS_HAND]) else looked_at()


## What the other hand indicates: what it carries, or else what it is fixed
## on, or else what you look at.
func indicated_other() -> Node3D:
	if held != null:
		return held
	return locks[THAT_HAND] if is_instance_valid(locks[THAT_HAND]) else looked_at()


## Builds the two hands: a sleeve to the wrist with a cuff in the hand's
## colour, a palm, a thumb, and four fingers of three bones each, with a
## ring on every finger that has one. They are bent back at the wrist, so
## that you see the back of each hand and the rings on it. A beam is made
## for when a hand is fixed.
func _add_hands() -> void:
	_gems.resize(Rings.COUNT)
	for hand: int in [THIS_HAND, THAT_HAND]:
		var right: bool = (hand == THIS_HAND) == right_handed
		var side := 1.0 if right else -1.0
		# The arm swings from the shoulder, so the hand moves across your
		# view toward what it points at.
		var arm := Node3D.new()
		arm.position = Vector3(SHOULDER.x if right else -SHOULDER.x, SHOULDER.y, SHOULDER.z)
		camera.add_child(arm)
		var sleeve := Sculpt.new(90 + hand)
		sleeve.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3.ZERO))  # what is built upright lies along the arm
		sleeve.prism(Vector2.ZERO, 0.04, 0.25, WRIST - 0.05, SLEEVE, 6, 0.058)
		sleeve.prism(Vector2.ZERO, 0.064, WRIST - 0.05, WRIST - 0.02, HAND_COLORS[hand], 6, -1.0, "glow")
		sleeve.prism(Vector2.ZERO, 0.027, WRIST - 0.06, WRIST + 0.004, SKIN, 6)  # the wrist, in the cuff
		sleeve.pop()
		_add_part(arm, sleeve)

		var wrist := Node3D.new()
		wrist.position = Vector3(0.0, 0.0, -WRIST)
		wrist.rotation.x = RAISED
		wrist.scale = Vector3.ONE * HAND_SIZE
		arm.add_child(wrist)
		_wrists.append(wrist)
		var palm := Sculpt.new(92 + hand)
		palm.slab_xz(PackedVector2Array([Vector2(-0.03, 0.01), Vector2(0.03, 0.01), Vector2(0.052, -0.03),
				Vector2(0.058, -PALM), Vector2(-0.058, -PALM), Vector2(-0.052, -0.03)]), -0.014, 0.014, SKIN)
		palm.box(Vector3(-side * 0.043, -0.007, -0.036), Vector3(0.036, 0.03, 0.052), SKIN)  # the ball of the thumb
		for finger in FINGERS:
			palm.box(Vector3((finger - 1.5) * FINGER_PITCH, 0.016, -PALM + 0.007), Vector3(0.02, 0.008, 0.018), SKIN)
		_add_part(wrist, palm)

		# The thumb, on the side of the index finger, out and a little under the palm.
		var thumb := Node3D.new()
		thumb.position = Vector3(-side * 0.052, -0.006, -0.03)
		thumb.basis = Basis(Vector3.UP, side * 0.75) * Basis(Vector3.RIGHT, -0.3)
		wrist.add_child(thumb)
		var ball := Sculpt.new(94)
		ball.bar(Vector3.ZERO, Vector3(0.0, 0.0, -0.046), Vector2(0.027, 0.025), SKIN, "stone", Vector3.UP)
		_add_part(thumb, ball)
		var thumb_joint := Node3D.new()
		thumb_joint.position = Vector3(0.0, 0.0, -0.046)
		thumb.add_child(thumb_joint)
		var thumb_tip := Sculpt.new(95)
		thumb_tip.bar(Vector3.ZERO, Vector3(0.0, 0.0, -0.033), Vector2(0.024, 0.022), SKIN, "stone", Vector3.UP)
		_add_part(thumb_joint, thumb_tip)
		_thumbs.append(thumb_joint)

		for finger in FINGERS:
			# The index finger is the one nearest the other hand.
			var knuckle := Node3D.new()
			knuckle.position = Vector3((finger - 1.5) * FINGER_PITCH * side, 0.0, -PALM)
			knuckle.rotation.y = -(finger - 1.5) * side * SPREAD
			wrist.add_child(knuckle)
			var joints: Array[Node3D] = []
			var at := knuckle
			for bone in FINGER_BONES.size():
				var length := FINGER_BONES[bone] * FINGER_SIZES[finger]
				var part := Sculpt.new(100 + bone)
				part.bar(Vector3.ZERO, Vector3(0.0, 0.0, -length), Vector2(0.024 - bone * 0.002, 0.022 - bone * 0.002), SKIN,
						"stone", Vector3.UP)
				_add_part(at, part)
				if bone < FINGER_BONES.size() - 1:
					var joint := Node3D.new()
					joint.position = Vector3(0.0, 0.0, -length)
					at.add_child(joint)
					joints.append(joint)
					at = joint
			_fingers[hand].append(knuckle)
			_joints[hand].append(joints)
			# Its ring: a band round the first bone with a gem on the back of it,
			# told from the others by its colour. It shows once you have the ring.
			var stone := StandardMaterial3D.new()
			stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var cut := SphereMesh.new()
			cut.radius = 0.014
			cut.height = cut.radius * 2.0
			cut.radial_segments = 4
			cut.rings = 1
			var gem := MeshInstance3D.new()
			gem.mesh = cut
			gem.material_override = stone
			gem.position = Vector3(0.0, 0.011 + cut.radius * 0.8, -0.017)
			knuckle.add_child(gem)
			gem.name = "Gem%d" % ring_on(hand, finger)
			var band := Sculpt.new(96)
			band.box(Vector3(0.0, -gem.position.y, 0.0), Vector3(0.03, 0.027, 0.011), BRASS, "metal")
			_add_part(gem, band)
			_gems[ring_on(hand, finger)] = stone
			_gem_meshes.append(gem)

		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = Color(HAND_COLORS[hand], 0.55)
		var line := BoxMesh.new()
		line.size = Vector3(0.012, 0.012, 1.0)
		var beam := MeshInstance3D.new()
		beam.mesh = line
		beam.material_override = glow
		beam.visible = false
		beam.top_level = true  # it runs from the fingertips to the thing, whichever way the arm is turned
		camera.add_child(beam)
		_arms.append(arm)
		_beams.append(beam)


## Adds what has been sculpted to a part of a hand.
func _add_part(to: Node3D, sculpt: Sculpt) -> void:
	var part := MeshInstance3D.new()
	part.mesh = sculpt.mesh()
	to.add_child(part)


## Swings each arm toward what its hand points at, so the hand follows that
## thing across your view as you look about. It swings no further than the
## edge of your view, so that the hand stays in sight. A free hand is bent
## back at the wrist, its back to you; a fixed one points, and shows a beam
## from its fingertips to the thing. Each finger is out or curled, and the
## gem on its ring glows as full as it is: dark on a curled finger. As a
## spell goes, the ringed hand snaps forward and back.
##
## A hand balled into a fist has nothing to show, and drops out of view: it
## comes up again as soon as a finger is held out. A hand that is fixed on
## something, or that carries, stays up even as a fist.
func _draw_hands() -> void:
	var delta := get_physics_process_delta_time()
	_flick = move_toward(_flick, 0.0, delta / FLICK_TIME)
	for hand: int in [THIS_HAND, THAT_HAND]:
		var folded := 0.0
		var fist := true
		for finger in FINGERS:
			fist = fist and not finger_out(hand, finger)
			var knuckle: Node3D = _fingers[hand][finger]
			knuckle.rotation.x = move_toward(knuckle.rotation.x, 0.0 if finger_out(hand, finger) else CURL, CURL_SPEED * delta)
			for joint in CURL_ON.size():
				_joints[hand][finger][joint].rotation.x = knuckle.rotation.x * CURL_ON[joint]
			folded += knuckle.rotation.x / CURL / FINGERS
		_folded[hand] = folded
		_thumbs[hand].rotation.x = -1.1 * folded  # the thumb closes over a fist
		# It drops once the fingers are nearly closed, and not while it points or carries.
		var busy := is_instance_valid(locks[hand]) or (hand == THAT_HAND and held != null)
		var drop := fist and folded > 0.8 and not busy
		_lowered[hand] = move_toward(_lowered[hand], 1.0 if drop else 0.0, delta / LOWER_TIME)
		_arms[hand].position.y = SHOULDER.y - LOWERED * smoothstep(0.0, 1.0, _lowered[hand])
		_arms[hand].visible = _lowered[hand] < 1.0
	for gem in _gem_meshes:
		var ring := int(str(gem.name).trim_prefix("Gem"))
		gem.visible = rings.owned[ring]
		_gems[ring].albedo_color = Rings.COLORS[ring].darkened(
				0.6 * (1.0 - rings.ring_fullness(ring)) if rings.out[ring] else 0.8)
	var ahead := camera.global_position - camera.global_basis.z * SIGHT
	for hand: int in [THIS_HAND, THAT_HAND]:
		var arm := _arms[hand]
		var wrist := _wrists[hand]
		var fixed := is_instance_valid(locks[hand])
		var carrying := hand == THAT_HAND and held != null
		var at := ahead
		if carrying:
			at = held.global_position
		elif fixed:
			at = lock_point(hand)
		elif looked_at() != null:
			at = _look_point
		var away := at - arm.global_position
		if away.length() > 0.2:
			# In your own view: -Z is straight ahead.
			var toward := (camera.global_basis.inverse() * away).normalized()
			var off := toward.angle_to(Vector3.FORWARD)
			if off > ARM_SWING:
				var axis := Vector3.FORWARD.cross(toward)
				axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
				toward = Vector3.FORWARD.rotated(axis, ARM_SWING)
			arm.basis = Basis.looking_at(toward, Vector3.UP)
		var bent := CARRYING if carrying else (POINTING if fixed else RAISED)
		if hand == THIS_HAND:
			bent -= FLICK * sin(_flick * PI)
		wrist.rotation.x = lerpf(wrist.rotation.x, bent, minf(1.0, 16.0 * delta))
		var beam := _beams[hand]
		beam.visible = fixed and not carrying
		if beam.visible:
			# From the fingertips, or from the knuckles of a fist.
			var tip := wrist.to_global(Vector3(0.0, 0.0, -(PALM + 0.09 * (1.0 - _folded[hand]))))
			var reach := at - tip
			if reach.length() < 0.05 or absf(reach.normalized().dot(Vector3.UP)) > 0.999:
				beam.visible = false
			else:
				beam.global_transform = Transform3D(Basis.looking_at(reach, Vector3.UP), tip + reach / 2.0)
				beam.scale = Vector3(1.0, 1.0, reach.length())


func magic_flash() -> void:
	slate.flash_edge()


func magic_impulse(shove: Vector3) -> void:
	knock += Vector3(shove.x, 0.0, shove.z)
	velocity.y += shove.y


func magic_mass() -> float:
	return MASS


## How you are moving right now, what spells have given you since you last
## moved counted in: a second shove in the same moment goes by this.
func magic_velocity() -> Vector3:
	return velocity + Vector3(knock.x - _knock_moved.x, 0.0, knock.z - _knock_moved.z)


func _distance_to(thing: Node3D) -> float:
	return camera.global_position.distance_to(Things.center(thing))
