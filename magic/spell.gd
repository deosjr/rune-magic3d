extends RefCounted
## Evaluator for the Lisp magic system.
##
## A spell is a flat row of runes in prefix order. Every rune has a fixed
## arity, so no parentheses are needed: `pull this` is (pull this). A row may
## hold several expressions; they run left to right.
##
## The world supplies the context: who caused the cast (caster) and what it
## comes out of (origin). `this` is whatever the origin is indicating.
##
## Mana is charged per rune evaluated. The cost model lives here, not in the
## world, so another magic system can count work differently.

const Runes := preload("res://magic/runes.gd")
const Things := preload("res://magic/things.gd")
const Effects := preload("res://magic/effects.gd")

const PUSH_SPEED := 8.0        ## m/s given to a pushed thing.
const PULL_SPEED := 10.0       ## Roughly how fast a pulled thing travels (m/s).
const PULL_MIN_TIME := 0.45    ## Shortest flight of a pulled thing (s).
const PULL_MAX_TIME := 2.0
const TOUCHING := 0.05         ## Closer than this, there is no direction to move in.


class Result:
	## Socket indices of the runes that were evaluated, in evaluation order.
	var trace: Array[int] = []
	## What each of those runes did, for showing it: {"flash": thing} for a
	## noun, {"pulse": [from, to]} for a verb that moved something, or {}.
	var shown: Array[Dictionary] = []
	var stage: Node  ## Where effects are drawn.
	## Socket index of the rune the spell fizzled on, or -1 if it ran to the end.
	var failed_at := -1
	var spent := 0

	func ok() -> bool:
		return failed_at < 0


var _runes: Array[StringName]
var _caster: Node3D
var _origin: Node3D
var _mana: int
var _pos := 0
var _result := Result.new()


## Evaluates [param runes] with the given context and at most [param mana]
## rune evaluations. Effects happen immediately; the result says how far it got.
static func cast(runes: Array[StringName], caster: Node3D, origin: Node3D, mana: int) -> Result:
	var run := new()
	run._runes = runes
	run._caster = caster
	run._origin = origin
	run._mana = mana
	run._result.stage = origin.get_parent()
	while run._pos < runes.size() and run._result.ok():
		run._eval()
	return run._result


## Shows in the world what the rune at [param step] of the trace did: the
## thing a noun stood for flashes, a verb sends a pulse along its path.
static func show(result: Result, step: int) -> void:
	var what := result.shown[step]
	if what.has("flash"):
		Things.flash(what["flash"])
	if what.has("pulse"):
		Effects.pulse(result.stage, what["pulse"][0], what["pulse"][1])


## How many more runes the row needs before every verb has its arguments.
static func hunger(runes: Array[StringName]) -> int:
	var missing := 0
	for rune in runes:
		missing = maxi(missing - 1, 0) + Runes.arity(rune)
	return missing


## Evaluates the expression starting at _pos: its arguments first, then itself.
func _eval() -> Node3D:
	var index := _pos
	var rune := _runes[index]
	_pos += 1

	var args: Array[Node3D] = []
	for i in Runes.arity(rune):
		if _pos >= _runes.size():
			return _fizzle(index)  # hungry: an argument is missing
		args.append(_eval())
		if not _result.ok():
			return null

	if _result.spent + Runes.cost(rune) > _mana:
		return _fizzle(index)  # out of mana
	_result.spent += Runes.cost(rune)
	_result.trace.append(index)
	var shown := {}
	_result.shown.append(shown)

	var value: Node3D = null
	match rune:
		Runes.THIS:
			value = Things.indicated_by(_origin)
		Runes.CASTER:
			value = _caster if is_instance_valid(_caster) else null
		Runes.ORIGIN:
			value = _origin
		Runes.PUSH:
			shown["pulse"] = _push(args[0])
			return args[0]
		Runes.PULL:
			shown["pulse"] = _pull(args[0])
			return args[0]
	if value == null:
		return _fizzle(index)  # a noun with nothing to stand for
	shown["flash"] = value
	return value


func _fizzle(index: int) -> Node3D:
	_result.failed_at = index
	return null


## Shoves a thing straight away from the origin. Returns the path of the
## shove, from where it starts to the thing.
func _push(thing: Node3D) -> Array[Vector3]:
	var to := Things.center(thing)
	var from := Things.point_toward(_origin, to)
	if from.distance_to(to) >= TOUCHING:
		Things.impulse(thing, (to - from).normalized() * PUSH_SPEED)
	return [from, to]


## Launches a thing so that it arrives at the origin. Returns its path.
func _pull(thing: Node3D) -> Array[Vector3]:
	var from := Things.center(thing)
	var to := Things.point_toward(_origin, from)
	var offset := to - from
	if offset.length() >= TOUCHING:
		var time := clampf(offset.length() / PULL_SPEED, PULL_MIN_TIME, PULL_MAX_TIME)
		var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
		Things.impulse(thing, offset / time + Vector3.UP * gravity * time / 2.0)
	return [from, to]
