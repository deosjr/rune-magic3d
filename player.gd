extends CharacterBody3D
## First-person controller: walk, look, point at things, carry them, and cast
## the spell on the slate, either from yourself or through an inscribed thing.

const Pickable := preload("res://pickable.gd")
const Slate := preload("res://ui/slate.gd")
const Spell := preload("res://magic/spell.gd")
const Things := preload("res://magic/things.gd")

const SPEED := 5.0
const JUMP_VELOCITY := 4.5
const MOUSE_SENSITIVITY := 0.002
const SIGHT := 20.0         ## How far away you can indicate a thing (m).
const REACH := 4.0          ## How far away you can grab one (m).
const HOLD_DISTANCE := 2.0  ## How far in front of the camera a held object floats (m).
const HOLD_STIFFNESS := 12.0
const MANA := 4             ## Rune evaluations a spell cast by hand can pay for.
const KNOCK_FRICTION := 30.0

var slate: Slate
var prompt: Label     ## Shows the keys that work on what we point at.
var camera: Camera3D
var target: Node3D    ## The thing the crosshair is on right now, or null.
var held: Pickable    ## What we are carrying, or null.
var knock := Vector3.ZERO  ## Sideways velocity from spells, on top of walking.


func _ready() -> void:
	add_to_group(Things.GROUP)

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
		return  # the keyboard is busy naming runes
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
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			cast()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_E:
				inscribe()
			KEY_F:
				set_off()


func _physics_process(delta: float) -> void:
	_move(delta)
	_update_target()
	_update_prompt()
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
	if held == null and not hit.is_empty():
		new_target = Things.resolve(hit.collider)

	if new_target != target:
		if is_instance_valid(target):
			Things.highlight(target, false)
		if new_target:
			Things.highlight(new_target, true)
		target = new_target


## Names the keys for writing on the thing we point at, if it can be written on.
func _update_prompt() -> void:
	var inscription := Things.inscription_of(target)
	if inscription == null or slate.is_open():
		prompt.text = ""
	elif inscription.runes.is_empty():
		prompt.text = "E write"
	else:
		prompt.text = "E write · F set off"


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


## Casts the slate's spell from yourself: you are both caster and origin.
func cast() -> void:
	slate.play(Spell.cast(slate.runes, self, self, MANA))


## Writes the slate's spell onto the thing we are pointing at.
func inscribe() -> void:
	var inscription := Things.inscription_of(target)
	if inscription != null:
		inscription.inscribe(slate.runes)


## Sets off the inscription on the thing we are pointing at. We caused it, so
## we are its caster; the thing is its origin.
func set_off() -> void:
	var inscription := Things.inscription_of(target)
	if inscription != null:
		inscription.fire(self)


## What the player is indicating: what they hold, or else what they look at.
func indicated() -> Node3D:
	return held if held != null else target


func magic_flash() -> void:
	slate.flash_edge()


func magic_impulse(shove: Vector3) -> void:
	knock += Vector3(shove.x, 0.0, shove.z)
	velocity.y += shove.y


func _distance_to(thing: Node3D) -> float:
	return camera.global_position.distance_to(Things.center(thing))
