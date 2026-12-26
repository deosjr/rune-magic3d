extends RefCounted
## Evaluator for the Lisp magic system.
##
## A spell is a flat row of runes in prefix order. Every rune has a fixed
## arity, so no parentheses are needed: `push this` is (push this). A row may
## hold several expressions.
##
## Evaluating never changes the world. A noun evaluates to a thing, quote to
## the expression after it, and a verb to an effect: the verb with its
## arguments, ready to happen. Casting is what makes things happen. It
## evaluates a spell one expression at a time, left to right, and carries out
## each effect that comes back. Every trigger in the world (a click, a
## statue's gaze, a plate's touch) is a cast of the spell written there, and
## the cast rune is the same thing from inside a spell.
##
## Quote leaves its expression untouched except for what is unquoted in it.
## That is evaluated at once: a thing is left in the spell as a mark, which
## stands for that one thing from then on, and a spell is spliced in. An
## unquote belongs to the innermost quote around it.
##
## Begin groups clauses up to the end rune and carries them out in order, as
## a cast does. Let gives a name a value while its body runs. The name stays
## bound for as long as the body is running, however deep, so a quoted spell
## can cast itself by the name it was given: that is the loop.
##
## Time comes from mana. Every rune evaluated takes some from a reserve: by
## default the reserve of the thing the spell is cast from, so a thing with
## none cannot cast. When the reserve has too little the spell stops where
## it is and looks again each beat, so a spell that loops for ever is a
## steady process, as fast as its reserve fills and as cheap as each round
## is. Quoted runes cost nothing until they are cast. A cast in the last
## place of a spell replaces that spell instead of nesting in it, so a loop
## can run for ever; nesting that never ends fizzles.
##
## Two runes can take one more argument or leave it out. Cast can be told
## what to draw on: if what comes right after its spell names a thing (this,
## caster, origin, a mark), that thing's reserve pays for the spell being
## cast. A shove can be told which way to go: if what comes right after its
## thing is a way (the way rune, or a captured way), it goes that way
## instead of straight away. It is decided by that next rune alone, and a
## name there is always taken as the argument.
##
## A way is how something is moving, measured against "straight away from
## the origin": a turn and a speed. Given to a shove it turns and scales the
## shove the same amount, so a way captured from something going round the
## origin sends a thing round the origin wherever it is. Unquoted into a
## spell it is kept as it was at that moment.
##
## One thing runs one spell at a time: a new cast from it takes over from
## the one still going. Casting a thing's spell from another spell runs it
## inside the caster's.
##
## A fizzle stops everything, but what was already carried out stays done.
## An effect that cannot be carried out, such as writing a spell where it
## does not fit or beyond the reach of inscribe, is a fizzle too.
##
## The world supplies the context: who caused the cast (caster) and what it
## comes out of (origin). `this` is whatever the origin is indicating.
##
## The cost model lives here, not in the world, so another magic system can
## count work differently.

const Runes := preload("res://magic/runes.gd")
const Things := preload("res://magic/things.gd")
const Effects := preload("res://magic/effects.gd")

const BEAT := 0.25             ## How often a spell short of mana looks again (s).
const MAX_DEPTH := 32          ## Casts nested inside one another before it fizzles.
const INSCRIBE_RANGE := 4.0    ## How far from its origin a spell can be written (m).
const PUSH_SPEED := 8.0        ## m/s a shove gives a thing.
const TOUCHING := 0.05         ## Closer than this, there is no direction to move in.
const RUNNING := &"spell_running"  ## On a thing: which cast from it is the one going.
const SHOWN_KEPT := 256        ## How much of what a cast did is kept in its result.
const STILL := 0.2             ## Slower than this (m/s), a thing has no way to capture.

enum { A_THING, A_WAY }  ## The kinds of argument a rune can take or leave out.


## A spell held back from being evaluated.
class Quoted:
	var runes: Array[StringName] = []


## How something was moving, against straight away from the origin.
class Way:
	var spin := Quaternion.IDENTITY  ## Turns "straight away" into the way it goes.
	var speed := 1.0  ## Against the speed of an ordinary shove.


## A verb with its arguments, ready to affect the world.
class Effect:
	var verb: StringName
	var thing: Node3D
	var origin: Node3D
	var spell: Array[StringName] = []  ## What inscribe will write.
	var way: Way    ## The way a shove was told to go, if it was told.
	var negated := false  ## Whether the shove is reversed: toward the origin.


class Result:
	## What the cast did that can be seen, in the order it happened:
	## {"flash": thing} for a noun, {"pulse": [from, to]} for an effect. A
	## mark shows nothing: what it stands for is no secret.
	var shown: Array[Dictionary] = []
	var stage: Node  ## Where effects are drawn.
	var fizzled := false
	var running := false  ## Still going: waiting for mana, or looping.
	var spent := 0

	func ok() -> bool:
		return not fizzled


## One cast from start to finish, however many spells it runs through.
class Process:
	var id := 0
	var owner: Node3D  ## The thing it was cast from.
	var reserve: Node3D  ## What it is drawing mana from at the moment.
	var names := {}    ## What let has bound, for as long as its body runs.
	var depth := 0
	var halted := false  ## Fizzled, or taken over by a newer cast.
	var waited := false  ## Whether it ever had to wait for a beat.
	var result: Result


static var _last_id := 0

var _proc: Process
var _runes: Array[StringName]
var _caster: Node3D
var _origin: Node3D
var _pos := 0
var _quiet := false  ## While a noun is evaluated that should not flash.


## Casts [param runes] with the given context, on the origin's reserve. What
## that reserve pays for at once has happened when this returns; the result
## goes on changing for as long as it says it is running.
static func cast(runes: Array[StringName], caster: Node3D, origin: Node3D) -> Result:
	_last_id += 1
	var proc := Process.new()
	proc.id = _last_id
	proc.owner = origin
	proc.reserve = Things.reserve_of(origin)
	proc.result = Result.new()
	proc.result.stage = origin.get_parent()
	proc.result.running = true
	origin.set_meta(RUNNING, proc.id)  # takes over from any cast of its still going
	_main(proc, runes, caster, origin)
	return proc.result


static func _main(proc: Process, runes: Array[StringName], caster: Node3D,
		origin: Node3D) -> void:
	await _run(proc, runes, caster, origin)
	proc.result.running = false
	if _alive(proc):
		proc.owner.remove_meta(RUNNING)
		if proc.waited:
			Things.show_cast(proc.owner, proc.result.ok())


static func _alive(proc: Process) -> bool:
	return (is_instance_valid(proc.owner) and proc.owner.is_inside_tree()
			and proc.owner.get_meta(RUNNING, 0) == proc.id)


## Runs a spell as part of a cast. Returns what its last expression came to,
## if that was not an effect.
static func _run(proc: Process, runes: Array[StringName], caster: Node3D,
		origin: Node3D) -> Variant:
	var frame := new()
	frame._proc = proc
	frame._runes = runes
	frame._caster = caster
	frame._origin = origin
	return await frame._statements()


## Evaluates each expression of the row in turn and carries out the effects.
## The last expression is not nested: a begin there is opened up, a let binds
## and goes on to its body, and a cast replaces the row with its spell.
func _statements() -> Variant:
	var value: Variant = null
	var end := _runes.size()
	while _pos < end and not _proc.halted:
		var rune := _runes[_pos]
		var last := _end_of(_pos) == end

		if last and rune == Runes.BEGIN:
			if not await _pay(rune):
				break
			_pos += 1
			end -= 1  # its end rune
			continue

		if last and rune == Runes.LET:
			var called := _runes[_pos + 1]
			_pos += 2
			var bound: Variant = await _eval()
			if _proc.halted or not await _pay(rune):
				break
			_proc.names[called] = bound
			continue

		if last and rune == Runes.CAST:
			_pos += 1
			var spell: Variant = await _eval()
			var source: Variant = await _source()
			if _proc.halted or not await _pay(rune):
				break
			var reserve := _reserve_for(spell, source)
			if spell is Quoted and reserve != null:
				_runes = spell.runes
			elif spell is Node3D and not Things.spell_of(spell).is_empty() and reserve != null:
				Things.show_cast(spell, true)
				_runes = Things.spell_of(spell)
				_caster = _origin
				_origin = spell
			else:
				_fizzle()  # not a spell, or nothing to pay for it
				break
			_proc.reserve = reserve
			_pos = 0
			end = _runes.size()
			value = null
			continue

		value = await _eval()
		if value is Effect:
			_perform(value)
			value = null
	return null if _proc.halted else value


## Evaluates the expression starting at _pos: its arguments first, then itself.
func _eval() -> Variant:
	if _pos >= _runes.size():
		return _fizzle()
	var rune := _runes[_pos]
	_pos += 1

	if Runes.is_mark(rune):
		if not await _pay(rune):
			return null
		var marked := Runes.marked(rune)
		return marked if marked != null else _fizzle()  # what it stood for is gone

	if Runes.is_name(rune):
		if not await _pay(rune):
			return null
		return _proc.names[rune] if _proc.names.has(rune) else _fizzle()  # nothing by that name

	if Runes.is_way(rune):
		if not await _pay(rune):
			return null
		var kept := Way.new()
		kept.spin = Runes.way_of(rune)[0]
		kept.speed = Runes.way_of(rune)[1]
		return kept

	match rune:
		Runes.QUOTE:
			var quoted := Quoted.new()
			if not await _quote_into(quoted.runes):
				return _fizzle()  # nothing whole to hold back, or an unquote failed
			if not await _pay(rune):
				return null
			return quoted

		Runes.BEGIN:
			if not await _pay(rune):
				return null
			var value: Variant = null
			while true:
				if _pos >= _runes.size():
					return _fizzle()  # no end
				if _runes[_pos] == Runes.END:
					_pos += 1
					return value
				value = await _eval()
				if _proc.halted:
					return null
				if value is Effect:
					_perform(value)
					value = null

		Runes.END:
			return _fizzle()  # nothing to end

		Runes.LET:
			if _pos >= _runes.size() or not Runes.is_name(_runes[_pos]):
				return _fizzle()  # let wants a name first
			var called := _runes[_pos]
			_pos += 1
			var bound: Variant = await _eval()
			if _proc.halted or not await _pay(rune):
				return null
			var had: bool = _proc.names.has(called)
			var before: Variant = _proc.names.get(called)
			_proc.names[called] = bound
			var value: Variant = await _eval()
			if had:
				_proc.names[called] = before
			else:
				_proc.names.erase(called)
			return value

	var args: Array = []
	for i in Runes.arity(rune):
		if _pos >= _runes.size():
			return _fizzle()  # an argument is missing
		args.append(await _eval())
		if _proc.halted:
			return null
	if not await _pay(rune):
		return null

	match rune:
		Runes.THIS:
			return _noun(Things.indicated_by(_origin))
		Runes.CASTER:
			return _noun(_caster if is_instance_valid(_caster) else null)
		Runes.ORIGIN:
			return _noun(_origin)
		Runes.PUSH:
			if not args[0] is Node3D:
				return _fizzle()  # only a thing can be moved
			var effect := Effect.new()
			effect.verb = rune
			effect.thing = args[0]
			effect.origin = _origin
			if _starts(_pos, A_WAY):
				var way: Variant = await _eval()
				if _proc.halted:
					return null
				if not way is Way:
					return _fizzle()  # only a way tells a shove where to go
				effect.way = way
			return effect
		Runes.WAY:
			if not args[0] is Node3D:
				return _fizzle()  # only a thing moves
			var to := Things.center(args[0])
			var from := Things.point_toward(_origin, to)
			var velocity := Things.velocity_of(args[0])
			if from.distance_to(to) < TOUCHING or velocity.length() < STILL:
				return _fizzle()  # nothing to measure it against, or it is not moving
			var way := Way.new()
			way.spin = Quaternion((to - from).normalized(), velocity.normalized())
			way.speed = velocity.length() / PUSH_SPEED
			return way
		Runes.INSCRIBE:
			if not (args[0] is Node3D and args[1] is Quoted):
				return _fizzle()  # it writes a spell on a thing
			var effect := Effect.new()
			effect.verb = rune
			effect.thing = args[0]
			effect.origin = _origin
			effect.spell = args[1].runes
			return effect
		Runes.UNQUOTE:
			return args[0]  # outside a quote there is nothing to escape from
		Runes.NEGATE:
			if not (args[0] is Effect and args[0].verb == Runes.PUSH):
				return _fizzle()  # only a shove has a direction to reverse
			args[0].negated = not args[0].negated
			return args[0]
		Runes.CAST:
			var source: Variant = await _source()
			return null if _proc.halted else await _cast(args[0], source)
	return null


## Whether what starts at [param pos] is, by the look of its first rune, an
## argument of [param kind] that the rune before may take or leave out. An
## unquote is looked through, and a name always counts.
func _starts(pos: int, kind: int) -> bool:
	if pos >= _runes.size():
		return false
	var item := _runes[pos]
	if item == Runes.UNQUOTE:
		return _starts(pos + 1, kind)
	if Runes.is_name(item):
		return true
	if kind == A_THING:
		return item in [Runes.THIS, Runes.CASTER, Runes.ORIGIN] or Runes.is_mark(item)
	return item == Runes.WAY or Runes.is_way(item)


## Evaluates what a cast is told to draw on, if what comes next says so.
## Returns null if it does not.
func _source() -> Variant:
	if _proc.halted or not _starts(_pos, A_THING):
		return null
	_quiet = true  # it is drawn on, not acted on: nothing to show
	var source: Variant = await _eval()
	_quiet = false
	if not _proc.halted and not source is Node3D:
		_fizzle()  # only a thing has a reserve
	return source


## The reserve that pays for [param spell] when it is cast: the one it was
## told to draw on, or else a thing's own, or else the one already in use.
## Null if there is none.
func _reserve_for(spell: Variant, source: Variant) -> Node3D:
	if source != null:
		return Things.reserve_of(source) if source is Node3D else null
	if spell is Node3D:
		return Things.reserve_of(spell)
	return _proc.reserve


## The index just past the expression that starts at [param pos], or -1 if
## the row ends before the expression does.
func _end_of(pos: int) -> int:
	if pos >= _runes.size():
		return -1
	var rune := _runes[pos]
	pos += 1
	if rune == Runes.END:
		return -1
	if rune == Runes.BEGIN:
		while pos >= 0 and pos < _runes.size() and _runes[pos] != Runes.END:
			pos = _end_of(pos)
		return pos + 1 if pos >= 0 and pos < _runes.size() else -1
	var parts := Runes.arity(rune)
	if rune == Runes.LET:
		if pos >= _runes.size() or not Runes.is_name(_runes[pos]):
			return -1
		pos += 1
		parts = 2  # after the name: the value and the body
	for i in parts:
		pos = _end_of(pos)
		if pos < 0:
			return -1
	if (rune == Runes.CAST and _starts(pos, A_THING)) or (rune == Runes.PUSH and _starts(pos, A_WAY)):
		pos = _end_of(pos)  # what it draws on, or the way it goes
	return pos


## Copies the expression starting at _pos into [param out] without
## evaluating it, except for what is unquoted. A quote inside is copied
## whole: its unquotes are its own. Returns false if the row ends before the
## expression does or an unquote comes to nothing a spell can hold.
func _quote_into(out: Array[StringName]) -> bool:
	if _pos >= _runes.size():
		return false
	var rune := _runes[_pos]

	if rune == Runes.UNQUOTE:
		_pos += 1
		if _pos >= _runes.size():
			return false
		var value: Variant = await _eval()
		if _proc.halted or not await _pay(rune):
			return false
		if value is Node3D:
			out.append(Runes.mark(value))
		elif value is Way:
			out.append(Runes.way_item(value.spin, value.speed))
		elif value is Quoted:
			for inner: StringName in value.runes:
				out.append(inner)
		else:
			return false
		return true

	if rune == Runes.QUOTE:
		var end := _end_of(_pos)
		if end < 0:
			return false
		for i in range(_pos, end):
			out.append(_runes[i])
		_pos = end
		return true

	_pos += 1
	out.append(rune)
	if rune == Runes.END:
		return false
	if rune == Runes.BEGIN:
		while _pos < _runes.size() and _runes[_pos] != Runes.END:
			if not await _quote_into(out):
				return false
		if _pos >= _runes.size():
			return false
		out.append(Runes.END)
		_pos += 1
		return true
	var parts := Runes.arity(rune)
	if rune == Runes.LET:
		if _pos >= _runes.size() or not Runes.is_name(_runes[_pos]):
			return false
		out.append(_runes[_pos])
		_pos += 1
		parts = 2
	for i in parts:
		if not await _quote_into(out):
			return false
	if ((rune == Runes.CAST and _starts(_pos, A_THING))
			or (rune == Runes.PUSH and _starts(_pos, A_WAY))):
		return await _quote_into(out)  # what it draws on, or the way it goes, goes with it
	return true


## Takes the mana a rune costs from the reserve in use, waiting for it to
## fill if it holds too little. Returns false if the cast came to an end
## first, or has nothing to draw on.
func _pay(rune: StringName) -> bool:
	var cost := Runes.cost(rune)
	var reserve := _proc.reserve
	if cost > 0 and (not is_instance_valid(reserve) or cost > reserve.limit):
		_fizzle()  # no reserve, or one too small ever to pay
	while not _proc.halted and cost > 0 and not reserve.take(cost):
		if not _alive(_proc):
			_proc.halted = true
			break
		_proc.waited = true
		await _proc.owner.get_tree().create_timer(BEAT, false, true).timeout
		if not _alive(_proc):
			_proc.halted = true  # the thing is gone, or has cast something newer
		elif not is_instance_valid(reserve):
			_fizzle()
		else:
			Things.show_cast(_proc.owner, true)  # a spell still running keeps its runes lit
	if _proc.halted:
		return false
	_proc.result.spent += cost
	return true


func _fizzle() -> Variant:
	if not _proc.halted:
		_proc.result.fizzled = true
		_proc.halted = true
	return null


func _noun(thing: Node3D) -> Variant:
	if thing == null:
		return _fizzle()  # nothing to stand for
	if not _quiet:
		_record({"flash": thing})
		Things.flash(thing)
	return thing


## Runs a spell from the middle of another: a quoted one right here, or the
## one written on a thing from that thing, with whatever this cast comes out
## of as its cause. It draws on [param source] if that is given.
func _cast(spell: Variant, source: Variant) -> Variant:
	if _proc.depth >= MAX_DEPTH:
		return _fizzle()  # nested too deep
	var reserve := _reserve_for(spell, source)
	if reserve == null:
		return _fizzle()  # nothing to pay for it
	var value: Variant = null
	var before := _proc.reserve
	_proc.reserve = reserve
	_proc.depth += 1
	if spell is Quoted:
		value = await _run(_proc, spell.runes, _caster, _origin)
	elif spell is Node3D and not Things.spell_of(spell).is_empty():
		value = await _run(_proc, Things.spell_of(spell), _origin, spell)
		Things.show_cast(spell, _proc.result.ok())
	else:
		_fizzle()  # an effect or nothing at all is not a spell
	_proc.depth -= 1
	_proc.reserve = before
	return value


func _perform(effect: Effect) -> void:
	if not is_instance_valid(effect.thing) or not is_instance_valid(effect.origin):
		return
	var path: Array[Vector3]
	match effect.verb:
		Runes.PUSH:
			path = _push(effect)
		Runes.INSCRIBE:
			var to := Things.center(effect.thing)
			var from := Things.point_toward(effect.origin, to)
			if from.distance_to(to) > INSCRIBE_RANGE:
				to = from + (to - from).normalized() * INSCRIBE_RANGE
				_fizzle()  # it falls short
			elif not Things.inscribe(effect.thing, effect.spell):
				_fizzle()  # nowhere to write it, or no room
			path = [from, to]
	_record({"pulse": path})
	Effects.pulse(_proc.result.stage, path[0], path[1])


## Notes something the cast did, up to a point: a spell that never ends
## would otherwise keep notes for ever.
func _record(what: Dictionary) -> void:
	if _proc.result.shown.size() < SHOWN_KEPT:
		_proc.result.shown.append(what)


## Shoves a thing: straight away from the origin, or the way it was told to
## go, and the reverse of that if the shove is negated. Returns the path of
## the shove, the way it pushes.
static func _push(effect: Effect) -> Array[Vector3]:
	var to := Things.center(effect.thing)
	var from := Things.point_toward(effect.origin, to)
	if from.distance_to(to) >= TOUCHING:
		var velocity := (to - from).normalized() * PUSH_SPEED
		if effect.way != null:
			velocity = effect.way.spin * velocity * effect.way.speed
		if effect.negated:
			velocity = -velocity
		Things.impulse(effect.thing, velocity)
	var path: Array[Vector3] = [from, to]
	if effect.negated:
		path.reverse()
	return path
