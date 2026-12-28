extends StaticBody3D
## An orrery in the form of an armillary sphere: a sun high over a pedestal
## with planets riding rings around it, each ring tilted its own way, kept
## turning by the spell on the pedestal's tablet.
##
## The spell gives a name to one round of the orrery, which shoves each
## planet on its way and then casts itself by that name, and so goes on for
## ever, as many runes to a beat as any spell may evaluate. The planets are
## named in it by marks, fixed when it was written, since the orrery has no
## way of pointing at four things;
## and each has its own way after it, captured as that planet went round
## its ring: across, about that ring's axis, at that planet's speed.
## One planet is cast as well as shoved: it carries a spell of its own that
## turns its moon, and since a planet has no mana the orrery's own gem is
## tapped for that cast. Spells are measured from the sun.
##
## The mana comes from a gemstone on the pedestal. A round is five shoves,
## and the gem holds five. A round and a beat do not keep step, so what the
## gem gives each beat is shared over the shoves that fall in it; over time
## every ball gets its fifth.
##
## The tablet has no sockets and cannot be rewritten, but it can be read,
## and set off again like any other written spell.

const Things := preload("res://magic/things.gd")
const Runes := preload("res://magic/runes.gd")
const Inscription := preload("res://magic/inscription.gd")
const Orb := preload("res://things/orb.gd")
const Reserve := preload("res://magic/reserve.gd")

const PEDESTAL := Vector3(0.9, 1.0, 0.9)
const SUN_HEIGHT := 4.6  ## Above the floor: the tilted rings clear a head, and the ceiling.
## How fast a ball on a ring goes round (rad/s, times its distance in m)
## when it is given an ordinary shove every beat. Measured, not derived.
const SPEED_OF_A_SHOVE := 0.94
const SUN_RADIUS := 0.3
const TABLET := Vector2(0.84, 0.5)
const TABLET_TILT := deg_to_rad(-55.0)

var _sun := Node3D.new()
var _inscription: Inscription


func _ready() -> void:
	add_to_group(Things.GROUP)

	var box := BoxMesh.new()
	box.size = PEDESTAL
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.3, 0.3, 0.34)
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = stone
	mesh.position.y = PEDESTAL.y / 2.0
	add_child(mesh)

	var shape := BoxShape3D.new()
	shape.size = PEDESTAL
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = PEDESTAL.y / 2.0
	add_child(collider)

	_sun.name = "Sun"
	_sun.position.y = SUN_HEIGHT
	add_child(_sun)
	var ball := SphereMesh.new()
	ball.radius = SUN_RADIUS
	ball.height = SUN_RADIUS * 2.0
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.85, 0.35)
	var sun_mesh := MeshInstance3D.new()
	sun_mesh.mesh = ball
	sun_mesh.material_override = glow
	_sun.add_child(sun_mesh)

	# An armillary sphere: each planet rides a ring of its own round the
	# sun, tilted its own way, and goes round at a speed of its own.
	var inner := _orb("Inner", 1.0, 0.13, Color(0.62, 0.6, 0.58), 0.4)
	var second := _orb("Second", 1.6, 0.19, Color(0.92, 0.72, 0.38), 2.3)
	var third := _orb("Third", 2.3, 0.21, Color(0.25, 0.5, 0.9), 4.0)
	var outer := _orb("Outer", 3.1, 0.16, Color(0.82, 0.3, 0.22), 5.4)
	var moon := _orb("Moon", 0.5, 0.07, Color(0.85, 0.85, 0.88), 1.0)
	var planets: Array[Orb] = [inner, second, third, outer]
	# Degrees each ring is tipped out of the level, about X and about Z, kept
	# small enough further out that nothing sweeps through head height.
	var tilts: Array[Vector3] = [Vector3(70.0, 0.0, 0.0), Vector3(0.0, 0.0, -55.0),
			Vector3(-35.0, 0.0, 20.0), Vector3(15.0, 0.0, 40.0)]
	# Seconds each takes to go round.
	var years: Array[float] = [4.0, 7.0, 12.0, 20.0]

	# Whoever wrote the spell captured each planet's way as it went round
	# its ring, and kept it: a quarter turn from straight away, about that
	# ring's own axis, at that planet's speed. Here the ways are worked out
	# instead of captured.
	var ways: Array[StringName] = []
	var rings: Array[Node3D] = []
	for i in planets.size():
		var tilted := Node3D.new()
		tilted.name = planets[i].name + "Ring"
		tilted.rotation_degrees = tilts[i]
		_sun.add_child(tilted)
		rings.append(tilted)
		var speed := TAU / years[i] * planets[i].reach / SPEED_OF_A_SHOVE
		ways.append(Runes.way_item(Quaternion(tilted.global_basis.y.normalized(), PI / 2.0), speed))
	# The moon goes round its planet in the plane of that planet's ring,
	# cast from the planet by the spell the planet carries.
	third.spell = [Runes.PUSH, Runes.mark(moon),
			Runes.way_item(Quaternion(rings[2].global_basis.y.normalized(), PI / 2.0), 0.7)]
	for i in planets.size():
		rings[i].add_child(planets[i])
	third.ball().add_child(moon)

	# (let round (quote (begin <shove each planet its way> (tap origin (cast third)) (cast round)))
	#   (cast round))
	var round := Runes.name_item("round")
	var spell: Array[StringName] = [Runes.LET, round, Runes.QUOTE, Runes.BEGIN]
	for i in planets.size():
		spell.append_array([Runes.PUSH, Runes.mark(planets[i]), ways[i]])
	spell.append_array([Runes.TAP, Runes.ORIGIN, Runes.CAST, Runes.mark(Things.inscription_of(third)),
			Runes.CAST, round, Runes.END, Runes.CAST, round])

	# The tablet leans back on top of the pedestal, facing local +Z.
	var lean := Transform3D(Basis(Vector3.RIGHT, TABLET_TILT),
			Vector3(0.0, PEDESTAL.y + 0.16, 0.12))
	var slab := BoxMesh.new()
	slab.size = Vector3(TABLET.x, TABLET.y, 0.04)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.12, 0.15)
	var slab_mesh := MeshInstance3D.new()
	slab_mesh.mesh = slab
	slab_mesh.material_override = dark
	slab_mesh.transform = lean
	add_child(slab_mesh)
	# Solid, so that an aim can land on what is written there.
	var slab_shape := BoxShape3D.new()
	slab_shape.size = slab.size
	var slab_collider := CollisionShape3D.new()
	slab_collider.shape = slab_shape
	slab_collider.transform = lean
	add_child(slab_collider)

	_inscription = Inscription.new()
	_inscription.name = "Inscription"
	_inscription.sealed = true
	_inscription.runes = spell
	_inscription.sockets = spell.size()
	_inscription.columns = 8
	_inscription.glyph_size = 0.08
	_inscription.transform = lean.translated_local(Vector3(0.0, 0.0, 0.021))
	add_child(_inscription)

	var reserve := Reserve.new()
	reserve.name = "Reserve"
	reserve.gem = true
	reserve.limit = 5.0  # four planets and a moon: on average one mana each, every beat
	reserve.gem_size = 0.14
	reserve.position = Vector3(0.32, PEDESTAL.y + 0.16, -0.3)
	add_child(reserve)

	# Set off once; the spell never comes to an end.
	await get_tree().physics_frame
	_inscription.fire(self)


func magic_center() -> Vector3:
	return _sun.global_position


func _orb(orb_name: String, reach: float, size: float, color: Color, angle: float) -> Orb:
	var orb := Orb.new()
	orb.name = orb_name
	orb.reach = reach
	orb.size = size
	orb.color = color
	orb.ring = true
	orb.rotation.y = angle
	return orb
