extends RefCounted
## Evaluator for the Lisp magic system.
##
## A spell is a flat row of runes in prefix order. Every rune has a fixed
## arity, so no parentheses are needed: `pull this` is (pull this). A row may
## hold several expressions.
##
## Evaluating never changes the world. A noun evaluates to a thing, quote to
## the expression after it, untouched, and a verb to an effect: the verb with
## its arguments, ready to happen. Casting is what makes things happen. It
## evaluates a spell one expression at a time, left to right, and carries out
## each effect that comes back. Every trigger in the world (a click, a
## statue's gaze, a plate's touch) is a cast of the spell written there, and
## the cast rune is the same thing from inside a spell.
##
## A fizzle stops everything, but what was already carried out stays done.
## An effect that cannot be carried out, such as writing a spell where it
## does not fit or beyond the reach of inscribe, is a fizzle too.
##
## The world supplies the context: who caused the cast (caster) and what it
## comes out of (origin). `this` is whatever the origin is indicating.
##
## Mana is charged per rune evaluated, so quoted runes cost nothing until
## they are cast. The cost model lives here, not in the world, so another
## magic system can count work differently.

const Runes := preload("res://magic/runes.gd")
const Things := preload("res://magic/things.gd")
const Effects := preload("res://magic/effects.gd")

const BUDGET := 16             ## Rune evaluations one trigger can pay for.
const INSCRIBE_RANGE := 4.0    ## How far from its origin a spell can be written (m).
const PUSH_SPEED := 8.0        ## m/s given to a pushed thing.
const PULL_SPEED := 10.0       ## Roughly how fast a pulled thing travels (m/s).
const PULL_MIN_TIME := 0.45    ## Shortest flight of a pulled thing (s).
const PULL_MAX_TIME := 2.0
const TOUCHING := 0.05         ## Closer than this, there is no direction to move in.


## A spell held back from being evaluated.
class Quoted:
	var runes: Array[StringName] = []


## A verb with its arguments, ready to affect the world.
class Effect:
	var verb: StringName
	var thing: Node3D
	var origin: Node3D
	var spell: Array[StringName] = []  ## What inscribe will write.


class Result:
	## What the cast did that can be shown, in the order it happened:
	## {"flash": thing} for a noun, {"pulse": [from, to]} for an effect.
	var shown: Array[Dictionary] = []
	var stage: Node  ## Where effects are drawn.
	var fizzled := false
	var spent := 0

	func ok() -> bool:
		return not fizzled


var _runes: Array[StringName]
var _caster: Node3D
var _origin: Node3D
var _mana: int
var _pos := 0
var _result: Result


## Casts [param runes] with the given context and at most [param mana] rune
## evaluations. Effects happen immediately; the result says how it went.
static func cast(runes: Array[StringName], caster: Node3D, origin: Node3D,
		mana := BUDGET) -> Result:
	var result := Result.new()
	result.stage = origin.get_parent()
	_run(runes, caster, origin, mana, result)
	return result


## Shows in the world what a cast did: the thing each noun stood for flashes,
## each effect sends a pulse along its path.
static func show(result: Result) -> void:
	for what in result.shown:
		if what.has("flash"):
			Things.flash(what["flash"])
		if what.has("pulse"):
			Effects.pulse(result.stage, what["pulse"][0], what["pulse"][1])


## Evaluates each expression of a spell in turn and carries out the effects.
## Returns what the last expression came to, if that was not an effect.
static func _run(runes: Array[StringName], caster: Node3D, origin: Node3D,
		mana: int, result: Result) -> Variant:
	var run := new()
	run._runes = runes
	run._caster = caster
	run._origin = origin
	run._mana = mana
	run._result = result
	var value: Variant = null
	while run._pos < runes.size() and result.ok():
		value = run._eval()
		if value is Effect:
			run._perform(value)
			value = null
	return value if result.ok() else null


## Evaluates the expression starting at _pos: its arguments first, then itself.
func _eval() -> Variant:
	var rune := _runes[_pos]
	_pos += 1

	if rune == Runes.QUOTE:
		var start := _pos
		if not _skip():
			return _fizzle()  # nothing whole to hold back
		if not _pay(rune):
			return null
		var quoted := Quoted.new()
		quoted.runes.assign(_runes.slice(start, _pos))
		return quoted

	var args: Array = []
	for i in Runes.arity(rune):
		if _pos >= _runes.size():
			return _fizzle()  # an argument is missing
		args.append(_eval())
		if not _result.ok():
			return null
	if not _pay(rune):
		return null

	match rune:
		Runes.THIS:
			return _noun(Things.indicated_by(_origin))
		Runes.CASTER:
			return _noun(_caster if is_instance_valid(_caster) else null)
		Runes.ORIGIN:
			return _noun(_origin)
		Runes.PUSH, Runes.PULL:
			if not args[0] is Node3D:
				return _fizzle()  # only a thing can be moved
			var effect := Effect.new()
			effect.verb = rune
			effect.thing = args[0]
			effect.origin = _origin
			return effect
		Runes.INSCRIBE:
			if not (args[0] is Node3D and args[1] is Quoted):
				return _fizzle()  # it writes a spell on a thing
			var effect := Effect.new()
			effect.verb = rune
			effect.thing = args[0]
			effect.origin = _origin
			effect.spell = args[1].runes
			return effect
		Runes.CAST:
			return _cast(args[0])
	return null


## Steps over the expression starting at _pos without evaluating it. Returns
## false if the row ends before the expression does.
func _skip() -> bool:
	if _pos >= _runes.size():
		return false
	var rune := _runes[_pos]
	_pos += 1
	for i in Runes.arity(rune):
		if not _skip():
			return false
	return true


func _pay(rune: StringName) -> bool:
	if _result.spent + Runes.cost(rune) > _mana:
		_result.fizzled = true
		return false
	_result.spent += Runes.cost(rune)
	return true


func _fizzle() -> Variant:
	_result.fizzled = true
	return null


func _noun(thing: Node3D) -> Variant:
	if thing == null:
		return _fizzle()  # nothing to stand for
	_result.shown.append({"flash": thing})
	return thing


## Runs a spell: a quoted one right here, or the one written on a thing from
## that thing, with whatever this cast comes out of as its cause.
func _cast(spell: Variant) -> Variant:
	if spell is Quoted:
		return _run(spell.runes, _caster, _origin, _mana, _result)
	if spell is Node3D:
		var written := Things.spell_of(spell)
		if written.is_empty():
			return _fizzle()
		var value: Variant = _run(written, _origin, spell, _mana, _result)
		Things.show_cast(spell, _result.ok())
		return value
	return _fizzle()  # an effect or nothing at all is not a spell


func _perform(effect: Effect) -> void:
	if not is_instance_valid(effect.thing) or not is_instance_valid(effect.origin):
		return
	var path: Array[Vector3]
	match effect.verb:
		Runes.PUSH:
			path = _push(effect.thing, effect.origin)
		Runes.PULL:
			path = _pull(effect.thing, effect.origin)
		Runes.INSCRIBE:
			var to := Things.center(effect.thing)
			var from := Things.point_toward(effect.origin, to)
			if from.distance_to(to) > INSCRIBE_RANGE:
				to = from + (to - from).normalized() * INSCRIBE_RANGE
				_result.fizzled = true  # it falls short
			elif not Things.inscribe(effect.thing, effect.spell):
				_result.fizzled = true  # nowhere to write it, or no room
			path = [from, to]
	_result.shown.append({"pulse": path})


## Shoves a thing straight away from the origin. Returns the path of the
## shove, from where it starts to the thing.
static func _push(thing: Node3D, origin: Node3D) -> Array[Vector3]:
	var to := Things.center(thing)
	var from := Things.point_toward(origin, to)
	if from.distance_to(to) >= TOUCHING:
		Things.impulse(thing, (to - from).normalized() * PUSH_SPEED)
	return [from, to]


## Launches a thing so that it arrives at the origin. Returns its path.
static func _pull(thing: Node3D, origin: Node3D) -> Array[Vector3]:
	var from := Things.center(thing)
	var to := Things.point_toward(origin, from)
	var offset := to - from
	if offset.length() >= TOUCHING:
		var time := clampf(offset.length() / PULL_SPEED, PULL_MIN_TIME, PULL_MAX_TIME)
		var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
		Things.impulse(thing, offset / time + Vector3.UP * gravity * time / 2.0)
	return [from, to]
