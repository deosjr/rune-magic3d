extends CharacterBody3D
## First-person controller: walk, look, point at things, carry them, and cast
## the ready spell. Everything else magic does, it does through that spell.

const Pickable := preload("res://pickable.gd")
const Slate := preload("res://ui/slate.gd")
const Spell := preload("res://magic/spell.gd")
const Things := preload("res://magic/things.gd")
const Voice := preload("res://magic/voice.gd")
const Reserve := preload("res://magic/reserve.gd")

const SPEED := 5.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.002
const SIGHT := 20.0         ## How far away you can indicate a thing (m).
const REACH := 4.0          ## How far away you can grab one (m).
const HOLD_DISTANCE := 2.0  ## How far in front of the camera a held object floats (m).
const HOLD_STIFFNESS := 12.0
const KNOCK_FRICTION := 30.0
const CAST_DELAY := 1.0     ## After a cast, how long before the next can be made (s).

var slate: Slate
var camera: Camera3D
var target: Node3D    ## The thing the crosshair is on right now, or null.
var aim: Node3D       ## The inscription on it the crosshair is on, or null.
var held: Pickable    ## What we are carrying, or null.
var knock := Vector3.ZERO  ## Sideways velocity from spells, on top of walking.
var recovering := false    ## Whether a spell was just cast and the next has to wait.


func _ready() -> void:
	add_to_group(Things.GROUP)

	# Your own mana: enough for any one spell, slow for one that keeps going.
	var reserve := Reserve.new()
	reserve.name = "Reserve"
	reserve.limit = 60.0
	reserve.refill = 32.0
	add_child(reserve)
	slate.reserve = reserve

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
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
				slate.select(event.physical_keycode - KEY_1)


func _physics_process(delta: float) -> void:
	_move(delta)
	_update_target()
	_carry()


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
	move_and_slide()

	if is_on_floor():
		knock = knock.move_toward(Vector3.ZERO, KNOCK_FRICTION * delta)


## Casts a ray from the centre of the screen and remembers the thing it hits.
func _update_target() -> void:
	var from := camera.global_position
	var to := from - camera.global_basis.z * SIGHT
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	var new_target: Node3D = null
	var new_aim: Node3D = null
	if held == null and not hit.is_empty():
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


## Pulls the held object toward a point in front of the camera. It stays a
## normal rigid body, so it still collides with the room and other objects.
func _carry() -> void:
	if held == null:
		return
	var hold_point := camera.global_position - camera.global_basis.z * HOLD_DISTANCE
	held.linear_velocity = (hold_point - held.global_position) * HOLD_STIFFNESS
	held.angular_velocity *= 0.8


func grab(object: Pickable) -> void:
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


## Casts the ready spell, saying it aloud. It takes effect at once; after
## that no spell can be cast for a moment. A shove adds to the speed you
## already have, so without the wait one cast could be piled on another in
## mid-air.
func cast() -> void:
	if recovering:
		return
	if slate.misspelled():
		slate.show_cast(false)
		return
	recovering = true
	Voice.speak(slate.chant())
	cast_now()
	slate.show_recovering(CAST_DELAY)
	await get_tree().create_timer(CAST_DELAY, false, true).timeout
	recovering = false


## Casts the ready spell from yourself, wait or no wait: you are both caster
## and origin.
func cast_now() -> void:
	if slate.misspelled():
		slate.show_cast(false)
		return
	var result := Spell.cast(slate.spell(), self, self)
	slate.show_cast(result.ok())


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


## What the player is indicating: what they hold, or else the inscription
## they look at, or else the thing they look at.
func indicated() -> Node3D:
	if held != null:
		return held
	return aim if is_instance_valid(aim) else target


func magic_flash() -> void:
	slate.flash_edge()


func magic_impulse(shove: Vector3) -> void:
	knock += Vector3(shove.x, 0.0, shove.z)
	velocity.y += shove.y


func _distance_to(thing: Node3D) -> float:
	return camera.global_position.distance_to(Things.center(thing))
