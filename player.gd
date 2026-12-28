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
## Your mana is in the rings on your fingers, and a ring gives only while
## its finger is held out. Keys 1 to 8 are the eight fingers as they lie on
## the keys, 1 to 4 the left hand and 5 to 8 the right, the index fingers on
## 4 and 5: each key holds its finger out or curls it. A spell shoves with
## all that the fingers held out have, so they are how hard it shoves. The
## dominant hand counts: its rings hold 1, 2, 4 and 8. The other hand's
## rings keep a lasting spell going for as long as they stay out. You start
## with one finger out: the index finger of the dominant hand.

const Pickable := preload("res://pickable.gd")
const Slate := preload("res://ui/slate.gd")
const Spell := preload("res://magic/spell.gd")
const Things := preload("res://magic/things.gd")
const Voice := preload("res://magic/voice.gd")
const Runes := preload("res://magic/runes.gd")
const Reserve := preload("res://magic/reserve.gd")
const Rings := preload("res://magic/rings.gd")

const SPEED := 5.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.002
const SIGHT := 20.0         ## How far away you can indicate a thing (m).
const REACH := 4.0          ## How far away you can grab one (m).
const HOLD_DISTANCE := 2.0  ## How far in front of the camera a held object floats (m).
const HOLD_STIFFNESS := 12.0
const KNOCK_FRICTION := 30.0
const WEIGHT := Reserve.PERSON  ## How much mana a shove needs to move you as one mana moves a door.

const THIS_HAND := 0  ## The dominant hand: what `this` goes by.
const THAT_HAND := 1  ## The other hand: `that`, and the one that carries.
const HAND_COLORS: Array[Color] = [Color(1.0, 0.8, 0.35), Color(0.5, 0.85, 1.0)]
const HAND_AT := Vector3(0.34, -0.3, -0.35)  ## Where the right hand is, from the eye, for what it can see; the left is its mirror image.
const SHOULDER := Vector3(0.38, -0.42, -0.05)  ## Where the right arm swings from, from the eye.
const ARM_LENGTH := 0.85  ## From the shoulder to the fingertips (m).
const ARM_SWING := deg_to_rad(38.0)  ## How far from straight ahead an arm swings: the hand stays in view.
const HOLD_ASIDE := 0.55  ## How far to the carrying hand's side a held object floats (m).
const SKIN := Color(0.78, 0.72, 0.64)
const KNUCKLES := 0.76    ## From the shoulder to where the fingers begin (m).
const FINGER_PITCH := 0.03  ## From one finger to the next (m).
const CURL := -2.0        ## How far a curled finger is folded under (rad).
const FLOW_COLOR := Color(0.5, 1.0, 0.65)   ## The gems of the rings that keep a spell going.
const BOUND_COLOR := Color(1.0, 0.9, 0.55)  ## One of those while a spell has it.

var slate: Slate
var rings: Rings      ## Your mana: a ring on every finger.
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
var said := PackedStringArray()  ## The names said so far in the spell being spoken, or the last one.

var _speech := 0  ## Counts spells begun, so one broken off knows it was.
var _look_point := Vector3.ZERO  ## Where the crosshair lands, if it lands on a thing.
var _lock_points: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]  ## Where on its thing each fixed hand points, in that thing's own space.
var _arms: Array[Node3D] = []    ## The two hands as drawn, by hand.
var _beams: Array[MeshInstance3D] = []
var _fingers: Array[Node3D] = []  ## Each finger where it bends, by ring.
var _gems: Array[StandardMaterial3D] = []  ## The gem on each ring, by ring.


func _ready() -> void:
	add_to_group(Things.GROUP)

	rings = Rings.new()
	rings.name = "Reserve"
	add_child(rings)
	slate.reserve = rings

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
			elif target is Pickable and _distance_to(target) <= REACH:
				grab(target)
			else:
				read()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cast()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8:
				rings.toggle(ring_on_key(event.physical_keycode - KEY_1))
			KEY_Z:
				select(0)
			KEY_X:
				select(1)
			KEY_C:
				select(2)
			KEY_V:
				select(3)
			KEY_Q:
				point(THAT_HAND if right_handed else THIS_HAND)  # the left hand
			KEY_E:
				point(THIS_HAND if right_handed else THAT_HAND)  # the right hand


func _physics_process(delta: float) -> void:
	if saying >= 0 and slate.is_open():
		break_off()  # the book is open: there is no pointing to note
	_move(delta)
	_update_target()
	_keep_locks()
	_carry()
	_draw_hands()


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


## Readies another of the four spells, breaking off one being said.
func select(slot: int) -> void:
	break_off()
	slate.select(slot)


## Casts the ready spell at once and unspoken, with what your hands point at
## right now. No key does this: it is for trying a spell out
## without the time it takes to say.
func cast_now() -> void:
	if slate.misspelled():
		slate.show_cast(false)
		return
	var result := Spell.cast(slate.spell(), self, self)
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


## The ring on the finger that the [param key]th of the eight finger keys
## moves, counted from the left: four for the left hand, little finger
## first, then four for the right, index finger first.
func ring_on_key(key: int) -> int:
	var left := key < Rings.HAND
	var finger := Rings.HAND - 1 - key if left else key - Rings.HAND
	var dominant := left != right_handed
	return finger if dominant else Rings.HAND + finger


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


## Builds the two hands: a forearm each, a palm with four fingers and a ring
## on every one, and a beam for when the hand is fixed.
func _add_hands() -> void:
	_fingers.resize(Rings.COUNT)
	_gems.resize(Rings.COUNT)
	for hand: int in [THIS_HAND, THAT_HAND]:
		var right: bool = (hand == THIS_HAND) == right_handed
		# The arm swings from the shoulder, so the hand moves across your
		# view toward what it points at.
		var arm := Node3D.new()
		arm.position = Vector3(SHOULDER.x if right else -SHOULDER.x, SHOULDER.y, SHOULDER.z)
		camera.add_child(arm)
		var skin := StandardMaterial3D.new()
		skin.albedo_color = SKIN
		var wrist := KNUCKLES - 0.1
		_add_box(arm, Vector3(0.07, 0.07, wrist - 0.28), Vector3(0.0, 0.0, -(0.28 + wrist) / 2.0), skin)
		_add_box(arm, Vector3(FINGER_PITCH * 4.0 + 0.01, 0.035, 0.1),
				Vector3(0.0, 0.0, -(KNUCKLES - 0.05)), skin)  # the palm
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glow.albedo_color = Color(HAND_COLORS[hand], 0.55)
		# A band at the wrist, in the hand's colour.
		_add_box(arm, Vector3(0.078, 0.078, 0.04), Vector3(0.0, 0.0, -(wrist - 0.02)), glow)
		for finger in Rings.HAND:
			var ring := finger if hand == THIS_HAND else Rings.HAND + finger
			# The index finger is the one nearest the other hand.
			var across := (finger - 1.5) * FINGER_PITCH * (1.0 if right else -1.0)
			var knuckle := Node3D.new()
			knuckle.position = Vector3(across, 0.0, -KNUCKLES)
			arm.add_child(knuckle)
			var length := ARM_LENGTH - KNUCKLES
			_add_box(knuckle, Vector3(0.022, 0.024, length), Vector3(0.0, 0.0, -length / 2.0), skin)
			_fingers[ring] = knuckle
			# Its ring: a gem on the knuckle, the bigger the more it holds.
			var stone := StandardMaterial3D.new()
			stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			var cut := SphereMesh.new()
			cut.radius = 0.011 * pow(Rings.SIZES[ring], 1.0 / 3.0)
			cut.height = cut.radius * 2.0
			cut.radial_segments = 4
			cut.rings = 1
			var gem := MeshInstance3D.new()
			gem.mesh = cut
			gem.material_override = stone
			gem.position = Vector3(across, 0.018 + cut.radius, -(KNUCKLES - 0.012))
			arm.add_child(gem)
			_gems[ring] = stone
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


## Swings each arm toward what its hand points at, so the hand follows that
## thing across your view as you look about. It swings no further than the
## edge of your view, so that the hand stays in sight. A fixed hand shows a
## beam from its fingertips to the thing. Each finger is out or curled, and
## the gem on its ring glows as full as it is: dark on a curled finger.
func _draw_hands() -> void:
	for ring in Rings.COUNT:
		_fingers[ring].rotation.x = 0.0 if rings.out[ring] else CURL
		var color := Reserve.GEM_COLOR
		if Rings.flows(ring):
			color = BOUND_COLOR if rings.busy(ring) else FLOW_COLOR
		_gems[ring].albedo_color = color.darkened(
				0.6 * (1.0 - rings.ring_fullness(ring)) if rings.out[ring] else 0.85)
	var ahead := camera.global_position - camera.global_basis.z * SIGHT
	for hand: int in [THIS_HAND, THAT_HAND]:
		var arm := _arms[hand]
		var fixed := is_instance_valid(locks[hand])
		var at := ahead
		if hand == THAT_HAND and held != null:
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
		var beam := _beams[hand]
		beam.visible = fixed and not (hand == THAT_HAND and held != null)
		if beam.visible:
			var tip := arm.global_position - arm.global_basis.z * ARM_LENGTH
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


func magic_weight() -> float:
	return WEIGHT


## How you are moving right now, what spells have given you since you last
## moved counted in: a second shove in the same moment goes by this.
func magic_velocity() -> Vector3:
	return velocity + Vector3(knock.x - _knock_moved.x, 0.0, knock.z - _knock_moved.z)


func _add_box(to: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var box := BoxMesh.new()
	box.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	to.add_child(mesh)


func _distance_to(thing: Node3D) -> float:
	return camera.global_position.distance_to(Things.center(thing))
