extends StaticBody3D
## A brazier: a bowl on a stand with a flame in it, kept alight by a spell
## carved on the stand and paid for by the gemstone set above that spell.
##
## The spell holds one round with let, which gives the brazier light and
## casts itself by that let, and so goes on for ever. Every beat it offers
## the flame all its gem has. The flame is as bright as what it is offered,
## keeps a little of it, and the rest goes back into the gem, which fills
## again by as much as the flame keeps of a full one. So the gem is nearly
## full all the time, and there to be tapped.
##
## Tapped, the gem is empty and the flame goes out. Its spell waits for the
## gem to fill again, as any spell does that finds its reserve empty, and
## then the flame is back at once: thirty-six seconds on. In the rooms
## built before the castle a spell does not wait. There it goes on with
## nothing to offer while the gem fills slowly, since most of what comes in
## is offered to the flame and only what the flame hands back stays, and
## the flame comes back as the gem does: fast at first and ever more
## slowly, two thirds of the way in five seconds.
##
## Its front is local +Z: the gem and the spell are on that side.

const Things := preload("res://magic/things.gd")
const Inscription := preload("res://magic/inscription.gd")
const Reserve := preload("res://magic/reserve.gd")
const Spell := preload("res://magic/spell.gd")
const Runes := preload("res://magic/runes.gd")
const Flat := preload("res://tower/flat.gd")

const STAND := Vector3(0.5, 0.9, 0.5)
const BOWL := Vector3(0.8, 0.12, 0.8)
const FLAME_HEIGHT := 1.2  ## Where the flame is, above the floor: what a spell takes for where the brazier is.
const FULL := 8.0     ## What its gemstone holds unless told otherwise.
const KEEPS_QUICK := 0.05  ## The part of what it is offered that the flame uses up, where gems are quick ones.
const LASTS := 24     ## Physics frames a flame goes on after it was last offered anything.
const QUICKNESS := 2.5  ## How fast the flame follows what it is offered (per second).
const GLOW_COLOR := Color(1.0, 0.72, 0.38)
const STONE := Color(0.22, 0.22, 0.25)
const IRON := Color(0.14, 0.14, 0.16)

var power := FULL  ## How much its gemstone holds: offered that much in a beat, the flame is as bright as it gets.
var shadows := false  ## Whether its light throws shadows.

var brightness := 0.0  ## How bright the flame is now, 0 to 1.
## The part of what it is offered that the flame uses up: what its gem gains
## in a beat. A gem fills as slowly here as any other, so the flame burns
## little, and a brazier that was tapped is a good while coming back.
var keeps := Spell.beat() / Reserve.FILL_TIME

var _offered := 0.0     ## What it was offered in the frame it was last offered anything.
var _offered_in := -100  ## That frame.
var _flame: MeshInstance3D
var _lamp: OmniLight3D
var _inscription: Inscription


func _ready() -> void:
	add_to_group(Things.GROUP)
	_add_box(STAND, Vector3(0.0, STAND.y / 2.0, 0.0), STONE)
	_add_box(BOWL, Vector3(0.0, STAND.y + BOWL.y / 2.0, 0.0), IRON)
	# Solid up past the flame, so that the flame can be pointed at.
	var shape := BoxShape3D.new()
	shape.size = Vector3(BOWL.x, FLAME_HEIGHT + 0.3, BOWL.z)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = shape.size.y / 2.0
	add_child(collider)

	var fire := StandardMaterial3D.new()
	fire.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire.albedo_color = GLOW_COLOR
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.5
	_flame = MeshInstance3D.new()
	_flame.mesh = ball
	_flame.material_override = fire
	_flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF  # it is light
	_flame.position.y = FLAME_HEIGHT
	add_child(_flame)
	_lamp = OmniLight3D.new()
	_lamp.light_color = GLOW_COLOR
	_lamp.omni_range = 9.0
	_lamp.position.y = FLAME_HEIGHT + 0.25
	_lamp.shadow_enabled = shadows
	add_child(_lamp)

	var reserve := Reserve.new()
	reserve.name = "Reserve"
	reserve.gem = true
	reserve.limit = power
	if Reserve.quick_by_default:
		keeps = KEEPS_QUICK
	reserve.refill = power * keeps / Spell.beat()  # what the flame keeps of a full gem, each beat
	reserve.gem_size = 0.09
	reserve.position = Vector3(0.0, 0.68, STAND.z / 2.0 + 0.03)
	add_child(reserve)

	# (cast (let (quote (begin (glow origin) (cast let)))))
	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.sealed = true
	_inscription.runes = [Runes.CAST, Runes.LET, Runes.QUOTE, Runes.BEGIN, Runes.GLOW, Runes.ORIGIN,
			Runes.CAST, Runes.LET, Runes.END]
	_inscription.sockets = _inscription.runes.size()
	_inscription.columns = 6
	_inscription.glyph_size = 0.062
	_inscription.position = Vector3(0.0, 0.3, STAND.z / 2.0 + 0.005)
	add_child(_inscription)

	_show()
	# Lit when the world begins; the spell never comes to an end.
	await get_tree().physics_frame
	await get_tree().physics_frame
	Spell.cast(_inscription.runes, self, self)


func _physics_process(delta: float) -> void:
	var lit := Engine.get_physics_frames() - _offered_in <= LASTS
	var wanted := clampf(_offered / power, 0.0, 1.0) if lit else 0.0
	brightness = move_toward(brightness, wanted, QUICKNESS * delta)
	_show()


## Is offered [param mana] to burn. It burns as bright as all it is offered
## in one moment, and uses up a little of that.
func magic_light(mana: float) -> float:
	var now := Engine.get_physics_frames()
	if now != _offered_in:
		_offered = 0.0
		_offered_in = now
	_offered += mana
	return mana * keeps


func magic_lit() -> bool:
	return brightness > 0.02


## What it would take to put the flame out: what it kept of what lit it.
func magic_lit_by() -> float:
	return brightness * power * keeps


## Has light taken out of it, as much as [param mana] takes. The flame
## sinks by that much, until its own spell next feeds it.
func magic_dim(mana: float) -> void:
	var had := magic_lit_by()
	if had <= 0.0:
		return
	brightness *= clampf(1.0 - mana / had, 0.0, 1.0)
	_offered *= clampf(1.0 - mana / had, 0.0, 1.0)
	_show()


func magic_center() -> Vector3:
	return to_global(Vector3(0.0, FLAME_HEIGHT, 0.0))


func _show() -> void:
	_flame.visible = brightness > 0.02
	_flame.scale = Vector3.ONE * (0.35 + 0.65 * brightness)
	_lamp.light_energy = 2.6 * brightness


func _add_box(size: Vector3, at: Vector3, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var material := Flat.new()
	material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	add_child(mesh)
