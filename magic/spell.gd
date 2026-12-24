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

const PUSH_SPEED := 8.0        ## m/s given to a pushed thing.
const PULL_SPEED := 10.0       ## Roughly how fast a pulled thing travels (m/s).
const PULL_MIN_TIME := 0.45    ## Shortest flight of a pulled thing (s).
const PULL_MAX_TIME := 2.0
const TOUCHING := 0.05         ## Closer than this, there is no direction to move in.


class Result:
	## Socket indices of the runes that were evaluated, in evaluation order.
	var trace: Array[int] = []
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
	while run._pos < runes.size() and run._result.ok():
		run._eval()
	return run._result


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

	match rune:
		Runes.THIS:
			var found := Things.indicated_by(_origin)
			return found if found != null else _fizzle(index)
		Runes.CASTER:
			return _caster if is_instance_valid(_caster) else _fizzle(index)
		Runes.ORIGIN:
			return _origin
		Runes.PUSH:
			_push(args[0])
			return args[0]
		Runes.PULL:
			_pull(args[0])
			return args[0]
	return _fizzle(index)


func _fizzle(index: int) -> Node3D:
	_result.failed_at = index
	return null


## Shoves a thing straight away from the origin.
func _push(thing: Node3D) -> void:
	var to := Things.center(thing)
	var offset := to - Things.point_toward(_origin, to)
	if offset.length() < TOUCHING:
		return
	Things.impulse(thing, offset.normalized() * PUSH_SPEED)


## Launches a thing so that it arrives at the origin.
func _pull(thing: Node3D) -> void:
	var from := Things.center(thing)
	var offset := Things.point_toward(_origin, from) - from
	if offset.length() < TOUCHING:
		return
	var time := clampf(offset.length() / PULL_SPEED, PULL_MIN_TIME, PULL_MAX_TIME)
	var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	Things.impulse(thing, offset / time + Vector3.UP * gravity * time / 2.0)
