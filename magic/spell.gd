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
## a cast does. Let holds one value for a cast. It is settled when a let is
## carried out, and not before: the first let a cast carries out takes what
## follows it, and is that; every let it carries out after that is that same
## value and takes nothing. A let in a quote is only a rune until the quote
## is cast: then it is what the cast holds by then, or, with nothing held
## yet, the one that takes. So a quoted spell can cast itself:
## `cast let quote begin ... cast let end` is the loop. Unquoted in a quote,
## a let is carried out there and then, and what it holds is kept in the
## quote. There are no other names. What a cast holds is its own: a spell
## written on a thing, cast from another spell or by a trigger, starts with
## nothing held, and whoever cast it still holds what they held.
##
## Where one expression ends is read off the runes, and for a let that
## depends on whether it takes anything. Reading ahead goes by what will be
## the case when the runes are carried out in their order: a let takes if
## nothing is held and no let comes before it in what is being read.
##
## Mana pays for acts, and the acts that cost are a shove, a light and a
## taking. A spell
## draws on one reserve at a time: by default the gem, or the rings, of the
## thing it is cast from. It does not ask for an amount. It takes all the
## reserve has and shares that evenly over everything it shoves, so the
## reserve says how hard a spell shoves, and the same spell is stronger from
## a bigger gem or with more fingers held out. Mana is energy: a shove turns
## what it gets into the motion of a thing, so the same mana moves a light
## thing faster than a heavy one, and four times the mana twice as fast. With nothing to
## draw on a shove does nothing at all. That is no fizzle, and the rest of
## the spell goes on: evaluating, casting, writing and stopping are free.
##
## An act takes what it can use. A shove can use anything it gets. A light
## cannot: glow offers a thing its share to give light with, the thing is
## as bright as what it was offered and keeps only a little of it, and the
## rest goes back to the reserves it came from. So a gem that keeps a light
## going stays nearly full, the light is as bright as that gem is full, and
## emptying the gem puts the light out until it has filled again.
##
## Take is a shove's other half: it draws out of a thing the motion it
## has, and after that its light, and costs as much mana as what it draws
## out is worth. A thing going at some speed has the energy a shove would
## have needed to get it there, and that is what stopping it costs; with
## less than that the thing goes on, slower by what the mana paid for. Like
## a light it takes only what it can use and hands the rest back, so a thing
## at rest and dark costs nothing. None of what is taken comes to the
## caster.
##
## Time comes from casting, and it comes in beats: the world has one, and
## it is a single frame long. A spell is read through in one go, however
## long it is and however many things it names: a shove at three hundred
## things is one shove of the spell's, made three hundred times in the same
## beat. Only a cast takes time. The spell it casts comes about a beat
## later, and whoever cast it waits there until it has come to its end, and
## then goes on with what it came to. So a spell makes one cast a beat: two
## casts in a row take two beats, a cast at several inscriptions or an each
## takes a beat for every one of them, nearest first, and a spell that casts
## spells that cast spells takes a beat for every cast there is in all of
## it. Nothing else paces a spell, so a loop needs no rule of its own: a
## spell that casts itself for ever goes round once a beat. A cast in the
## last place of a spell replaces that spell instead of nesting in it, so
## such a loop does not pile up; a spell that casts itself anywhere else
## nests, and nesting too deep fizzles.
##
## What spells shove, light and take is not paid for as they come to it,
## but on the beat, all of it together: see magic/clock.gd. Every reserve
## then gives all it has, shared evenly over everything that draws on it in
## that beat, whichever spells those acts belong to. So two spells that
## shove out of one gem in the same beat have half of it each, and it makes
## no difference which of them came first.
##
## A spell that has waited a beat is a lasting one, and has to be kept
## going by its reserve: a thing with none cannot cast from inside a spell,
## a charge that is spent ends it, and rings keep it going only while a
## ringed finger is held out. And a lasting spell does not go on with
## nothing: when the beat leaves its reserve empty, it waits until the
## reserve has filled again, and only then goes on. So a spell that shoves
## every time round goes round as often as its reserve fills, each time with
## all of it: four times a second out of a quick gem, every twelve seconds
## out of your rings. One that leaves its reserve something, a light, goes
## round every beat.
##
## The rooms built before the castle were made for another pace, and keep
## it: see [member paced_by_runes]. There a spell pays for its acts on its
## own, when it ends or waits, and never waits for a reserve to fill.
##
## Tap adds reserves to draw on. It takes things and then an expression,
## and while that expression is evaluated the reserves of those things pay
## for its acts as well, on top of the reserve already in use: a statue's
## gem, a set of gems, the caster's rings. Every reserve an act draws on
## shares what it has over the acts that draw on it, and an act gets the sum
## of its shares. Tapping takes mana and ends nothing: what the tapped
## reserve was keeping going goes on, with nothing to shove with until the
## reserve has filled again. A thing with no reserve adds nothing.
##
## One rune can take one more argument or leave it out. A shove can be told
## where to go: if what comes right after its thing is a direction (from,
## to, rot or along, or a kept one) or a way (the way rune, or a captured way),
## it goes there instead of straight away. It is decided by that next rune
## alone, and a let there, if it is not the spell's first, is always taken
## as the argument.
##
## A direction is made by naming things, never by a number. From a thing is
## away from it: each thing shoved goes along its own line from that thing,
## so a shove with no direction is a shove from the origin. To a thing is
## toward it. From one thing to another, which is a from with a to right
## after it, is the line from the one to the other, the same for everything
## shoved. Rot is round. Rot a thing is round the line of sight from the
## origin to that thing, endless both ways: each thing shoved goes at right
## angles to that line and to its own shortest way out from it, clockwise as
## seen along the line from the origin. Rot one thing to another, which is
## a rot with a to right after it, is the arc from the one to the other as
## seen from the origin, the shorter way: each thing shoved goes round the
## origin in that sense, in a plane level with the one the origin and the
## two things lie in. Two things in one line with the origin make no arc,
## and a thing on the line it would go round has nowhere to go. A direction
## follows the things it names for as long as it is kept: it is measured
## when the shove is made. Unquoted into a spell it is kept with the places
## of those things as they were at that moment. A thing can be shoved by a
## spell that comes out of it, when the direction gives it somewhere to go.
## An end that stands for nothing leaves the shove with nowhere to go, and
## it does nothing; one that stands for several things is the middle of
## them. Along a thing is the way that thing is going, and along several is
## the way they are going between them; along what is standing still is
## nowhere.
##
## The earth is a thing with a name of its own, as the caster and the origin
## have: the ground under everything, whose middle is a long way straight
## down. So from the earth is straight up, to the earth is straight down,
## and rot the earth is level. It can be shoved, and takes the mana, and is
## too heavy for anything to come of it; nothing pushes back on whoever
## shoved. It cannot be seen, so all of its kind is nothing.
##
## Place is where a thing is, as a spot and no thing: the middle of
## several, nowhere for none. It can be an end of a direction, and what
## near measures to, and nothing else: it cannot be shoved. It is measured
## when it is evaluated, so on its own it says no more than the thing
## would. Unquoted into a spell it is kept as it was at that moment, and
## stays put whatever becomes of the thing.
##
## A way is how something is moving, measured against "straight away from
## the origin": a turn and a speed. Given to a shove it turns and scales the
## shove the same amount, so a way captured from something going round the
## origin sends a thing round the origin wherever it is. Unquoted into a
## spell it is kept as it was at that moment.
##
## When leaves a trigger on the origin. It holds the expression after it,
## as quote does, and carries it out each time something new comes to be
## what the origin indicates: a statue's gaze, a plate's top, the player's
## aim. The caster is then whatever came. A trigger costs nothing while it
## waits, each firing is paid for like any cast, and it is one of the spells
## its reserve is feeding, so snuffing the reserve removes it. This is how a
## statue or a plate comes to cast what is written on it: each has a second,
## carved inscription, `when cast <its slot>`, and casts that when the world
## begins.
##
## What cast takes is a spell, or a slot a spell is written in: the
## inscription the origin is indicating, or one named by a mark. A thing is
## not a spell, so casting one fizzles, the caster and the origin included.
## A slot's spell runs from the thing the slot is on, and is paid for by
## whoever casts it: a cast keeps the reserve it is drawing on, whatever it
## casts. A thing's own gem pays for what the thing casts by itself, which
## is what its trigger does; cast by another, its gem is not touched unless
## it is tapped for the cast. A thing whose own slot is cast from one of its
## own spells passes its caster on unchanged, so in a spell set off by a
## trigger the caster is still whatever came. To every
## other rune a slot is the thing it is on: inscribe writes on a thing, in
## whichever of its slots is free, and not in a slot it is pointed at.
##
## Inscribe takes the same for what it writes: a spell, or one inscription,
## which stands for what is written in it. That copies it, marks and all;
## from a blank one there is nothing to write, and nothing happens. A thing
## that is no inscription is not a spell here either.
##
## Any number of spells can be going at once, from one thing or many. What
## they share is mana: whichever shoves first takes all there is, so two
## loops on one gem each shove about half as hard. A spell is stopped
## through its reserve: the stop rune snuffs one, which empties it and ends
## every spell it was keeping going. Casting a thing's spell from another
## spell runs it inside the caster's.
##
## A fizzle stops everything, but what was already carried out stays done.
## An effect that cannot be carried out, such as writing a spell where it
## does not fit or beyond the reach of inscribe, is a fizzle too.
##
## The world supplies the context: who caused the cast (caster) and what it
## comes out of (origin). `this` is whatever the origin is indicating. `that`
## is the same for an origin with a second indicator: the player's other
## hand. An origin with one indicator has no `that`: it is the empty set.
##
## What a noun gives is a set of things. Mostly it is a set of one. It can be
## empty: `this` when nothing is indicated, a mark whose thing is gone. And
## all gives everything of the kind of the thing it is handed that the
## origin can see, nearest first, never the origin itself. A verb acts on
## every member in turn, nearest first, and on an empty set it does
## nothing: that is no fizzle, and the spell goes on. A shove at a set is a
## shove at each member, and each gets its share like any other shove. An
## unquoted set is left in the spell as one mark for those particular
## things. Cast, given a set, casts each inscription in it.
##
## A sieve takes a set and gives back part of it. Lit is those that are
## giving light, moving those that are going somewhere. Near takes a second
## argument, a thing or a place, and gives the one member nearest to it,
## never that thing itself. But takes a second set and gives the first
## without it. A sieve goes by the set it is handed and by nothing else:
## sight is what all goes by when it makes a set, and no business of a
## sieve's. Or takes two expressions and is the first if that stands for
## something: a thing, a spell, an act on at least one thing. If it stands
## for nothing, an empty set or an act on none, or is the second, and only
## then is the second evaluated at all. So a sieve and an or make a
## condition, with no truth values anywhere.
##
## Each takes a set and a spell and casts the spell once for every member,
## nearest first, with that member as `this`. That holds for the spell it
## casts and for every quote cast inside it; a spell written on another
## thing, cast from in there, has its own `this` again. Each can be handed
## an inscription as cast can: its spell runs from the thing it is on, and
## each gives it its `this` all the same.
##
## Bind takes two sets and ties all their things together with a bond: from
## then on they keep their places among each other and move as one, by
## their masses. A bond is no act and takes no mana. It is kept by the
## reserve in use, as a trigger is, and ends when that reserve is snuffed or
## lets go. See magic/bond.gd.
##
## Still fizzles: the wrong kind of value (cast on a thing that is no
## inscription, a shove on a spell), a spell with a piece missing, and an
## effect that cannot be carried out on a member. A fizzle partway through a
## set leaves the nearer members done, and what a spell had already come to
## shove is still shoved.
##
## The cost model lives here, not in the world, so another magic system can
## count work differently.

const Runes := preload("res://magic/runes.gd")
const Things := preload("res://magic/things.gd")
const Effects := preload("res://magic/effects.gd")
const Bond := preload("res://magic/bond.gd")
const Clock := preload("res://magic/clock.gd")

const BEAT := 0.25             ## Where spells are paced by runes: how long one waits before it goes on (s). Elsewhere a beat is a frame.
const BUDGET := 32             ## Where spells are paced by runes: how many one may evaluate in a beat.
const MAX_DEPTH := 32          ## Casts nested inside one another before it fizzles.
const INSCRIBE_RANGE := 4.0    ## How far from its origin a spell can be written (m).
const PUSH_SPEED := 8.0        ## The speed of an ordinary shove (m/s): what a thing at rest gets from one mana for every WORTH of its mass.
const WORTH := 10.0            ## The mass (kg) that one mana sends off at the speed of an ordinary shove.
const JOULES := 0.5 * WORTH * PUSH_SPEED * PUSH_SPEED  ## So that is the energy in one mana: 320 joules.
const TOUCHING := 0.05         ## Closer than this, there is no direction to move in.
const SHOWN_KEPT := 256        ## How much of what a cast did is kept in its result.
const STILL := 0.2             ## Slower than this (m/s), a thing has no way to capture.
const WATCHING := &"triggers"  ## On a thing: how many triggers are left on it.
const AT_REST := 0.01          ## Slower than this (m/s), a thing has no motion to take.
const FAR := 60.0              ## An end of a shove farther off than this is not drawn to (m): the earth's middle.
const SHOWN_EVERY := 15        ## A spell that goes on beat after beat shows what it does to a thing only once in this many beats.

## How spells are paced. By casts, as the header says, unless this is set.
## The rooms built before the castle were made for a pace by runes, and
## whoever builds them says so here: a cast then comes about at once, and a
## spell may evaluate [constant BUDGET] runes in a beat of [constant BEAT]
## seconds, quoted ones not counted until they are cast; when it has used
## them up it waits where it is, and goes on a beat later with as many
## again. Each spell then keeps its own time and pays for its own acts.
static var paced_by_runes := false


## A spell held back from being evaluated.
class Quoted:
	var runes: Array[StringName] = []


## What let holds for one spell being cast.
class Held:
	var value: Variant
	var taken := false  ## A let has been carried out: from then on every let is what that one took.
	var holds := false  ## And what it took has been worked out.


## How something was moving, against straight away from the origin.
class Way:
	var spin := Quaternion.IDENTITY  ## Turns "straight away" into the way it goes.
	var speed := 1.0  ## Against the speed of an ordinary shove.


## Where a shove is told to go: away from something, toward something, along
## the line from the one to the other, round the line of sight to something,
## or along the arc from one thing to another. Each end is a thing, which is
## followed, or a place.
class Heading:
	var from: Variant  ## A thing or a place (a Vector3); null if it has no such end.
	var to: Variant
	var circling := false  ## Round: the line of sight to the one end, or with two ends the arc from the one to the other.
	var going: Variant  ## Things whose own way it goes, and not a line at all: null if it is one.
	var nowhere := false  ## An end of it stood for nothing: there is nowhere to go.


## Several things at once, nearest first, or none at all. One thing is a
## set of one, and is kept as the thing itself.
class Group:
	var things: Array[Node3D] = []


## A verb with its arguments, ready to affect the world.
class Effect:
	var verb: StringName
	var things: Array[Node3D] = []  ## What it acts on, in this order. None: it does nothing.
	var origin: Node3D
	var reserves: Array = []  ## What pays for it: the reserve in use when it was made, and those tapped.
	var spell: Array[StringName] = []  ## What inscribe will write.
	var way: Way    ## The way a shove was told to go, if it was told.
	var heading: Heading  ## Or the direction it was told to go.
	var negated := false  ## Whether the shove is reversed: toward the origin.


class Result:
	## What the cast did that can be seen, in the order it happened:
	## {"flash": thing} for a noun, {"pulse": [from, to]} for an effect. A
	## mark shows nothing: what it stands for is no secret.
	var shown: Array[Dictionary] = []
	var stage: Node  ## Where effects are drawn.
	var fizzled := false
	var running := false  ## Still going: waiting for the beat, to be paid for or for a cast of its own to come about.
	var ran_dry := false  ## A shove of it found nothing to draw on, or it ended because nothing kept it going.
	var stopped := false  ## Ended because its reserve was snuffed.
	var acted := false    ## Whether anything came of it: an effect on something, a trigger left, a thing named.
	var did := false      ## Whether it carried anything out: a shove that had mana, a writing, a stop, a trigger left.
	var spent := 0.0      ## All the mana its shoves have had.

	func ok() -> bool:
		return not fizzled


## One cast from start to finish, however many spells it runs through.
class Process:
	var id := 0
	var owner: Node3D  ## The thing it was cast from.
	var reserve: Node3D  ## What it is drawing mana from at the moment.
	var kin := 0         ## The trigger it was set off by, if any: what that one's reserve keeps for it is this one's too.
	var fed_by := {}     ## Every reserve it has drawn on or been kept going by -> how often that had been snuffed then.
	var lasting := {}    ## The reserves that are keeping it going.
	var taps: Array = []  ## Reserves tapped for what is being evaluated now, on top of the one in use.
	var pending: Array[Array] = []  ## Paced by runes: acts held back to be shared out, as the clock holds them elsewhere.
	var depth := 0
	var steps := BUDGET  ## Paced by runes: how many it may still evaluate in this beat.
	var halted := false  ## Fizzled, or come to an end.
	var waited := false  ## Whether it has ever waited a beat.
	var flashed := {}    ## The things it has lit up for being named, by id: each once.
	var clock: Node      ## The world's beat, where spells are paced by their casts.
	var unpaid := 0      ## How many of its acts are still to be paid for.
	var drawn := {}      ## The beat it last showed an act on a thing in, by the thing's id.
	var lit_at := -1000  ## The beat it last lit up the writing it was cast from in.
	var result: Result


static var _last_id := 0

var _proc: Process
var _runes: Array[StringName]
var _caster: Node3D
var _origin: Node3D
var _pos := 0
var _quiet := false  ## While a noun is evaluated that should not flash.
var _held: Held      ## What let holds in the spell this row is part of.
var _read_taken := false  ## While runes are read ahead: whether a let has been passed, or one was taken before.
var _each: Array = []     ## The one thing that is "this" here, when each is casting this spell on it; empty otherwise.


## Casts [param runes] with the given context, on the origin's reserve or
## on [param reserve] if one is given. It has been read through when this
## returns, as far as its first cast; what it does comes about on the beat,
## and the result goes on changing for as long as it says it is running. [param kin] is the trigger setting it off, if one is.
static func cast(runes: Array[StringName], caster: Node3D, origin: Node3D,
		reserve: Node3D = null, kin := 0) -> Result:
	_last_id += 1
	var proc := Process.new()
	proc.id = _last_id
	proc.kin = kin
	proc.owner = origin
	proc.reserve = reserve if reserve != null else Things.reserve_of(origin)
	proc.result = Result.new()
	proc.result.stage = origin.get_parent()
	proc.result.running = true
	if not paced_by_runes and origin.is_inside_tree():
		proc.clock = clock(origin.get_tree())
	_main(proc, runes, caster, origin)
	return proc.result


## The world's beat: the one there is, made the first time it is asked for.
static func clock(tree: SceneTree) -> Node:
	var found := tree.root.get_node_or_null("Beat")
	if found == null:
		found = Clock.new()
		found.name = "Beat"
		tree.root.add_child(found)
	return found


## How long a beat is (s): a frame, or where spells are paced by runes a
## quarter of a second.
static func beat() -> float:
	return BEAT if paced_by_runes else 1.0 / Engine.physics_ticks_per_second


static func _main(proc: Process, runes: Array[StringName], caster: Node3D,
		origin: Node3D) -> void:
	await _run(proc, runes, caster, origin)
	# What it came to shove is shoved, however it ended: at once where spells are paced by runes, and otherwise on
	# the beat, together with all that other spells have come to do.
	_settle(proc)
	while proc.unpaid > 0 and is_instance_valid(proc.clock):
		await proc.clock.beat
	proc.result.running = false
	for reserve: Variant in proc.fed_by:
		if is_instance_valid(reserve):
			reserve.leave(proc.id)
	if _alive(proc) and proc.waited and not proc.result.ran_dry and not proc.result.stopped:
		Things.show_cast(proc.owner, proc.result.ok())


static func _alive(proc: Process) -> bool:
	return is_instance_valid(proc.owner) and proc.owner.is_inside_tree()


## Runs a spell as part of a cast. Returns what its last expression came to,
## if that was not an effect.
static func _run(proc: Process, runes: Array[StringName], caster: Node3D,
		origin: Node3D, held: Held = null, each: Array = []) -> Variant:
	var frame := new()
	frame._each = each
	frame._proc = proc
	frame._runes = runes
	frame._caster = caster
	frame._origin = origin
	frame._held = held if held != null else Held.new()  # a quote goes on with what its caster holds; a spell on its own holds nothing yet
	return await frame._statements()


## Evaluates each expression of the row in turn and carries out the effects.
## The last expression is not nested: a begin there is opened up, and a cast
## replaces the row with its spell.
func _statements() -> Variant:
	var value: Variant = null
	var end := _runes.size()
	while _pos < end and not _proc.halted:
		var rune := _runes[_pos]
		var last := _end_of(_pos) == end

		if last and rune in [Runes.BEGIN, Runes.CAST] and not await _step():
			break

		if last and rune == Runes.BEGIN:
			_pos += 1
			end -= 1  # its end rune
			continue

		if last and rune == Runes.CAST:
			_pos += 1
			var spell: Variant = await _eval()
			if _proc.halted:
				break
			if spell is Group or _blank(spell):
				await _cast(spell)  # several, or nothing: there is no one spell to go on as
				value = null
				continue
			if not (spell is Quoted or (spell is Node3D and Things.is_slot(spell))):
				_fizzle()  # not a spell
				break
			if not await _stage():
				break
			var next_runes: Array[StringName] = []
			var next_origin := _origin
			if spell is Quoted:
				next_runes = spell.runes
			elif is_instance_valid(spell) and not Things.spell_of(spell).is_empty():  # a slot
				next_runes = Things.spell_of(spell)
				next_origin = Things.host_of(spell)
			else:
				value = null  # it was wiped, or is gone, before the cast came about
				break
			if spell is Node3D:
				Things.show_cast(spell, true)
				if next_origin != _origin:
					_caster = _origin  # a thing casting its own slot passes its caster on
				_origin = next_origin
			_runes = next_runes
			_pos = 0
			if not spell is Quoted:
				_held = Held.new()  # a thing's own spell holds nothing yet
				_each = []          # and its this is its own
			end = _runes.size()
			value = null
			continue

		value = await _eval()
		if value is Effect:
			await _perform(value)
			value = null
	return null if _proc.halted else value


## Evaluates the expression starting at _pos: its arguments first, then itself.
func _eval() -> Variant:
	if _pos >= _runes.size():
		return _fizzle()
	if not await _step():
		return null
	var rune := _runes[_pos]
	_pos += 1

	if Runes.is_mark(rune):
		return _as_value(Runes.marked_all(rune))  # what is gone is left out

	if Runes.is_way(rune):
		var kept := Way.new()
		kept.spin = Runes.way_of(rune)[0]
		kept.speed = Runes.way_of(rune)[1]
		return kept

	if Runes.is_spot(rune):
		return Runes.spot_of(rune)

	if Runes.is_heading(rune):
		var places: Array[Vector3] = Runes.heading_of(rune)[1]
		var fixed := Heading.new()
		match Runes.heading_of(rune)[0]:
			"f":
				fixed.from = places[0]
			"t":
				fixed.to = places[0]
			"r":
				fixed.from = places[0]
				fixed.circling = true
			_:
				fixed.from = places[0]
				fixed.to = places[1]
				fixed.circling = Runes.heading_of(rune)[0] == "a"
		return fixed

	match rune:
		Runes.QUOTE:
			var quoted := Quoted.new()
			if not await _quote(quoted.runes):
				return _fizzle()  # nothing whole to hold back, or an unquote failed
			return quoted

		Runes.WHEN:
			var held := Quoted.new()
			if not await _quote(held.runes):
				return _fizzle()  # nothing whole to carry out
			if not _leave_trigger(held.runes):
				return _fizzle()  # no reserve to keep it, or one that is keeping all it can
			return null

		Runes.BEGIN:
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
					await _perform(value)
					value = null

		Runes.END:
			return _fizzle()  # nothing to end

		Runes.TAP:
			_quiet = true  # what is tapped is drawn on, not acted on: it shows when it gives
			var tapped: Variant = await _eval()
			_quiet = false
			if _proc.halted:
				return null
			if _set_of(tapped) == null:
				return _fizzle()  # only a thing has a reserve
			var added: Array = []
			for thing: Node3D in _hosts(_set_of(tapped)):
				var reserve := Things.reserve_of(thing)
				if reserve != null and not reserve in added:
					added.append(reserve)
			_proc.taps.append_array(added)
			var value: Variant = await _eval()  # its acts are paid for by those as well
			for reserve: Variant in added:
				_proc.taps.erase(reserve)
			return value

		Runes.OR:
			var first: Variant = await _eval()
			if _proc.halted:
				return null
			if _nothing(first):
				return await _eval()
			var past := _end_of(_pos)  # the other is passed over, and nothing in it is carried out
			if past < 0:
				return _fizzle()  # there is no other
			_pos = past
			return first

		Runes.LET:
			if _held.holds:
				return _held.value
			if _held.taken:
				return _fizzle()  # a let inside what the first let is taking: there is nothing for it to be yet
			_held.taken = true  # the first let this cast carries out: it takes what follows, and is that
			var took: Variant = await _eval()
			if _proc.halted:
				return null
			_held.value = took
			_held.holds = true
			return took

	var args: Array = []
	for i in Runes.arity(rune):
		if _pos >= _runes.size():
			return _fizzle()  # an argument is missing
		args.append(await _eval())
		if _proc.halted:
			return null

	match rune:
		Runes.THIS:
			if not _each.is_empty():
				return _noun(_each[0] if is_instance_valid(_each[0]) else null)
			return _noun(Things.indicated_by(_origin))
		Runes.THAT:
			return _noun(Things.indicated_other_by(_origin))
		Runes.CASTER:
			return _noun(_caster if is_instance_valid(_caster) else null)
		Runes.ORIGIN:
			return _noun(_origin)
		Runes.EARTH:
			return _noun(Things.earth(_origin.get_tree()) if _origin.is_inside_tree() else null)
		Runes.PLACE:
			if args[0] is Vector3:
				return args[0]
			var stood: Variant = _set_of(args[0])
			if stood == null:
				return _fizzle()  # only a thing is anywhere
			var spot: Variant = _middle(stood)
			return spot if spot != null else Group.new()  # nothing is nowhere
		Runes.LIT, Runes.MOVING:
			var sifted: Variant = _set_of(args[0])
			if sifted == null:
				return _fizzle()  # only things can be told apart
			var passed: Array[Node3D] = []
			for thing: Node3D in sifted:
				if not is_instance_valid(thing):
					continue
				if Things.lit(thing) if rune == Runes.LIT else Things.velocity_of(thing).length() >= STILL:
					passed.append(thing)
			return _as_value(passed)
		Runes.NEAR:
			var among: Variant = _set_of(args[0])
			var others: Variant = _set_of(args[1])
			if among == null or (others == null and not args[1] is Vector3):
				return _fizzle()  # the nearest of things, to a thing or a place
			var to: Variant = args[1] if args[1] is Vector3 else _middle(others)
			var nearest: Node3D = null
			if to != null:
				var skipped: Array[Node3D] = _hosts(others) if others != null else ([] as Array[Node3D])
				for thing: Node3D in among:
					if not is_instance_valid(thing) or Things.host_of(thing) in skipped:
						continue  # nothing is near itself
					if nearest == null or Things.center(thing).distance_to(to) < Things.center(nearest).distance_to(to):
						nearest = thing
			return nearest if nearest != null else Group.new()
		Runes.BUT:
			var whole: Variant = _set_of(args[0])
			var less: Variant = _set_of(args[1])
			if whole == null or less == null:
				return _fizzle()  # things without things
			var barred := _hosts(less)
			var rest: Array[Node3D] = []
			for thing: Node3D in whole:
				if is_instance_valid(thing) and not Things.host_of(thing) in barred:
					rest.append(thing)
			return _as_value(rest)
		Runes.EACH:
			var members: Variant = _set_of(args[0])
			if members == null or not (args[1] is Quoted or args[1] is Node3D or args[1] is Group):
				return _fizzle()  # a spell, once for each of some things
			var came: Variant = null
			for member: Node3D in members:
				if _proc.halted:
					break
				if is_instance_valid(member):
					came = await _cast(args[1], [member])
			return null if _proc.halted else came
		Runes.BIND:
			var one: Variant = _set_of(args[0])
			var other: Variant = _set_of(args[1])
			if one == null or other == null:
				return _fizzle()  # only things can be tied together
			var effect := Effect.new()
			effect.verb = rune
			effect.origin = _origin
			if not one.is_empty() and not other.is_empty():
				var tied: Array[Node3D] = one.duplicate()
				tied.append_array(other)
				effect.things = _hosts(tied)
			if effect.things.size() < 2:
				effect.things = []  # nothing to tie it to
			return effect
		Runes.EVERY:
			var examples: Variant = _set_of(args[0])
			if examples == null:
				return _fizzle()  # only things are of a kind
			return _as_value(Things.all_like(examples, _origin))
		Runes.PUSH:
			if _set_of(args[0]) == null:
				return _fizzle()  # only a thing can be moved
			var effect := Effect.new()
			effect.verb = rune
			effect.things = _hosts(_set_of(args[0]))
			effect.origin = _origin
			effect.reserves = _paying()
			if _starts_way(_pos, _held.taken):
				var way: Variant = await _eval()
				if _proc.halted:
					return null
				if way is Way:
					effect.way = way
				elif way is Heading:
					effect.heading = way
					if way.nowhere:
						effect.things = []  # nowhere to go: nothing is shoved, and nothing is drawn for it
				else:
					return _fizzle()  # only a direction or a way tells a shove where to go
			return effect
		Runes.FROM, Runes.TO, Runes.ROT:
			var heading := Heading.new()
			heading.circling = rune == Runes.ROT
			if not _point(heading, rune != Runes.TO, args[0]):
				return _fizzle()  # only one thing gives a place
			if rune != Runes.TO and _pos < _runes.size() and _runes[_pos] == Runes.TO:
				var far: Variant = await _eval()  # from the one to the other
				if _proc.halted:
					return null
				heading.to = far.to
				heading.nowhere = heading.nowhere or far.nowhere
			return heading
		Runes.ALONG:
			var movers: Variant = _set_of(args[0])
			if movers == null:
				return _fizzle()  # only things are going anywhere
			var heading := Heading.new()
			if movers.is_empty():
				heading.nowhere = true
			else:
				heading.going = _hosts(movers)
			return heading
		Runes.GLOW, Runes.TAKE:
			if _set_of(args[0]) == null:
				return _fizzle()  # only a thing can be lit, or has anything to take
			var effect := Effect.new()
			effect.verb = rune
			effect.things = _hosts(_set_of(args[0]))
			effect.origin = _origin
			effect.reserves = _paying()
			return effect
		Runes.WAY:
			if not args[0] is Node3D:
				return _fizzle()  # only one thing's motion can be measured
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
			var written: Variant = args[1]
			if written is Node3D and Things.is_slot(written):
				# An inscription stands for what is written in it, as it does
				# for cast: this copies it, marks and all.
				if written.runes.is_empty():
					return null if _set_of(args[0]) != null else _fizzle()  # nothing there to write
				var copied := Quoted.new()
				copied.runes = written.runes.duplicate()
				written = copied
			if _set_of(args[0]) == null or not written is Quoted:
				return _fizzle()  # it writes a spell on a thing
			var effect := Effect.new()
			effect.verb = rune
			effect.things = _hosts(_set_of(args[0]))  # the thing, wherever on it was meant
			effect.origin = _origin
			effect.spell = written.runes
			return effect
		Runes.STOP:
			if _set_of(args[0]) == null:
				return _fizzle()  # only a thing has a reserve to snuff
			var effect := Effect.new()
			effect.verb = rune
			effect.things = _hosts(_set_of(args[0]))
			effect.origin = _origin
			return effect
		Runes.UNQUOTE:
			return args[0]  # outside a quote there is nothing to escape from
		Runes.NEGATE:
			if not (args[0] is Effect and args[0].verb == Runes.PUSH):
				return _fizzle()  # only a shove has a direction to reverse
			args[0].negated = not args[0].negated
			return args[0]
		Runes.CAST:
			return await _cast(args[0])
	return null


## Whether what starts at [param pos] is, by the look of its first rune, a
## direction or a way that the shove before it may take or leave out. An
## unquote is looked through, and a let counts if it is not one that takes:
## [param taken] says whether a let has been carried out, or passed, by then.
func _starts_way(pos: int, taken: bool) -> bool:
	if pos >= _runes.size():
		return false
	var item := _runes[pos]
	if item == Runes.UNQUOTE:
		return _starts_way(pos + 1, taken)
	return ((item == Runes.LET and taken) or item in [Runes.WAY, Runes.FROM, Runes.TO, Runes.ROT, Runes.ALONG]
			or Runes.is_way(item) or Runes.is_heading(item))


## Gives a direction one of its ends: the thing [param value] stands for,
## or the several, whose middle it then is. Standing for nothing, it leaves
## the direction with nowhere to go. Returns false if it is no thing at all.
func _point(heading: Heading, near: bool, value: Variant) -> bool:
	var things: Variant = _set_of(value)
	if things == null and not value is Vector3:
		return false
	var end: Variant = null
	if value is Vector3:
		end = value
	elif things.is_empty():
		heading.nowhere = true
	elif things.size() == 1:
		end = Things.host_of(things[0])
	else:
		end = _hosts(things)
	if near:
		heading.from = end
	else:
		heading.to = end
	return true


## The reserves that pay for an act made now: the one in use, and on top of
## it those that are tapped, each once.
func _paying() -> Array:
	var paying: Array = [_proc.reserve]
	for reserve: Variant in _proc.taps:
		if not reserve in paying:
			paying.append(reserve)
	return paying


## The index just past the expression that starts at [param pos], or -1 if
## the row ends before the expression does: read ahead from what the cast
## holds now.
func _end_of(pos: int) -> int:
	_read_taken = _held.taken
	return _extent(pos)


## The same, as part of a reading ahead that is under way.
func _extent(pos: int) -> int:
	if pos >= _runes.size():
		return -1
	var rune := _runes[pos]
	pos += 1
	if rune == Runes.END:
		return -1
	if rune == Runes.BEGIN:
		while pos >= 0 and pos < _runes.size() and _runes[pos] != Runes.END:
			pos = _extent(pos)
		return pos + 1 if pos >= 0 and pos < _runes.size() else -1
	var parts := Runes.arity(rune)
	if rune == Runes.LET:
		if _read_taken:
			parts = 0  # it is what an earlier one took
		_read_taken = true
	for i in parts:
		pos = _extent(pos)
		if pos < 0:
			return -1
	if rune == Runes.PUSH and _starts_way(pos, _read_taken):
		pos = _extent(pos)  # where it goes
	if rune in [Runes.FROM, Runes.ROT] and pos >= 0 and pos < _runes.size() and _runes[pos] == Runes.TO:
		pos = _extent(pos)  # from the one to the other
	return pos


## Copies the expression starting at _pos into [param out], as a quote
## does: see [method _quote_into]. A let in it is only a rune there, and
## whether it takes anything is read off as for any reading ahead.
func _quote(out: Array[StringName]) -> bool:
	var outer := _read_taken  # a quote being copied round this one keeps its own reading
	_read_taken = _held.taken
	var whole := await _quote_into(out)
	_read_taken = outer
	return whole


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
		if _proc.halted:
			return false
		if value is Node3D:
			out.append(Runes.mark(value))
		elif value is Group:
			out.append(Runes.mark_all(value.things))  # those particular things, as one mark
		elif value is Vector3:
			out.append(Runes.spot_item(value))
		elif value is Way:
			out.append(Runes.way_item(value.spin, value.speed))
		elif value is Heading and value.going != null:
			# Kept as the way they are going now.
			var now := _going(value.going)
			if now == Vector3.ZERO:
				return false  # they are standing still
			var line: Array[Vector3] = [Vector3.ZERO, now]
			out.append(Runes.heading_item("l", line))
		elif value is Heading:
			# Kept with its things where they are now.
			var near: Variant = _place(value.from, value.to != null or value.circling)
			var far: Variant = _place(value.to, true)
			if value.nowhere or (value.from != null and near == null) or (value.to != null and far == null):
				return false  # an end of it is gone
			var places: Array[Vector3] = []
			for place: Variant in [near, far]:
				if place != null:
					places.append(place)
			var kind := "l" if places.size() == 2 else "f" if far == null else "t"
			if value.circling:
				kind = "a" if places.size() == 2 else "r"
			out.append(Runes.heading_item(kind, places))
		elif value is Quoted:
			for inner: StringName in value.runes:
				out.append(inner)
		else:
			return false
		return true

	if rune == Runes.QUOTE or rune == Runes.WHEN:
		# Both hold what follows: unquotes in there are theirs to resolve.
		_read_taken = _read_taken or _held.taken  # an unquote before this may have had a let carried out
		var end := _extent(_pos)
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
		if _read_taken or _held.taken:
			parts = 0  # it is what an earlier one took
		_read_taken = true
	for i in parts:
		if not await _quote_into(out):
			return false
	if rune == Runes.PUSH and _starts_way(_pos, _read_taken or _held.taken):
		return await _quote_into(out)  # where it goes goes with it
	if rune in [Runes.FROM, Runes.ROT] and _pos < _runes.size() and _runes[_pos] == Runes.TO:
		return await _quote_into(out)  # from the one to the other
	return true


## Paced by runes, counts one rune against what the cast may evaluate this
## beat. When that is used up the cast waits first, and goes on a beat later
## with a full budget. Returns false if the cast came to an end instead.
func _step() -> bool:
	if _proc.halted:
		return false
	if not paced_by_runes:
		return true  # reading a spell through takes no time
	if _proc.steps <= 0:
		if not await _beat():
			return false
		_proc.steps = BUDGET
	_proc.steps -= 1
	return true


## Has the cast wait a beat for the spell it is about to cast to come
## about. Returns false if the cast came to an end instead, as
## [method _beat] says, or what the spell was to come out of is gone by
## then. Paced by runes there is no such wait.
func _stage() -> bool:
	if paced_by_runes:
		return not _proc.halted
	if not await _beat():
		return false
	if not is_instance_valid(_origin) or not _origin.is_inside_tree():
		_proc.halted = true  # what it was cast from is gone
		return false
	return true


## Has the cast wait a beat: what was to be shoved is shoved first, and
## from here on the cast is a lasting one, kept going by its reserve: that
## of whoever cast it. Returns false if the cast came to an end instead:
## there is no reserve to keep it going, or that one is keeping all it can,
## or it has nothing more to keep it going with, or a reserve the cast drew
## on was snuffed.
##
## Paced by casts, the wait is for the world's beat, on which what the cast
## had come to do is paid for with everything else. If that leaves its
## reserve empty, the cast waits on until the reserve has filled again: a
## spell that has spent all there was does not go on with nothing.
func _beat() -> bool:
	_settle(_proc)
	if _proc.halted:
		return false
	var reserve := _proc.reserve
	if not is_instance_valid(reserve) or not _alive(_proc):
		_run_dry()  # nothing to keep it going
		return false
	if not _proc.fed_by.has(reserve):
		_proc.fed_by[reserve] = reserve.snuffed
	if not _proc.lasting.has(reserve):
		if not reserve.feed(_proc.id):
			_fizzle()  # it is keeping all the spells it can
			return false
		_proc.lasting[reserve] = true
	if not reserve.holds(_proc.id):
		_run_dry()
		return false
	_proc.waited = true
	var filling := false  # whether it is waiting for its reserve to fill
	while true:
		if paced_by_runes:
			await _proc.owner.get_tree().create_timer(BEAT, false, true).timeout
		elif is_instance_valid(_proc.clock):
			await _proc.clock.beat
		else:
			_proc.halted = true
			return false
		if not _alive(_proc):
			_proc.halted = true  # the thing it was cast from is gone
			return false
		for fed: Variant in _proc.fed_by:
			if is_instance_valid(fed) and _proc.fed_by[fed] != fed.snuffed:
				_proc.result.stopped = true  # an end, not a fizzle
				_proc.halted = true
				return false
		if not is_instance_valid(reserve) or not reserve.holds(_proc.id):
			_run_dry()
			return false
		if paced_by_runes:
			break
		if filling:
			if reserve.fullness() >= 1.0:
				break
		elif reserve.fullness() <= 0.0:
			filling = true  # it has run out: the cast waits for it to fill again
		else:
			break
	# A spell still running keeps its runes lit.
	var now: int = _proc.clock.beats if is_instance_valid(_proc.clock) else 0
	if paced_by_runes or now - _proc.lit_at >= SHOWN_EVERY:
		_proc.lit_at = now
		Things.show_cast(_proc.owner, true)
	return true


## Ends the cast for want of anything to keep it going. An end, not a fizzle.
func _run_dry() -> void:
	_proc.result.ran_dry = true
	_proc.halted = true


## Where spells are paced by runes, carries out every shove, light and
## taking the cast has come to since it last did, on its own. Elsewhere
## those wait for the beat.
static func _settle(proc: Process) -> void:
	if proc.pending.is_empty():
		return
	var waiting := proc.pending
	proc.pending = []
	_pay_together(waiting)


## Pays for everything spells have come to do since the last beat, in the
## order they did it. A stop among it comes after what was made before it.
static func pay(owed: Array) -> void:
	var batch: Array = []
	for entry: Array in owed:
		var effect: Effect = entry[1]
		if effect.verb != Runes.STOP:
			batch.append(entry)
			continue
		_pay_together(batch)
		batch = []
		entry[0].unpaid -= 1
		var reserve := Things.reserve_of(entry[2])
		if reserve != null:
			reserve.snuff()
	_pay_together(batch)


## Carries out some shoves, lights and takings as of one moment: each is the
## cast it belongs to, its effect and its thing. Every reserve that pays
## gives all it has, shared evenly over the acts that draw on it, whichever
## casts they belong to, and an act gets the sum of its shares. One with
## nothing to draw on comes to nothing.
##
## An act takes what it can use. What a light is given and cannot use goes
## to the shoves that draw on the same reserve, evenly, on top of their
## shares; with no shove drawing on it, it goes back into the reserve. So a
## gem that is keeping a light going gives nearly all it has to a shove it
## is tapped for in the same moment. What a taking cannot use goes back
## into the reserve.
##
## A tapped reserve that gave shows it: its mana runs to the thing the act
## comes out of.
static func _pay_together(batch: Array) -> void:
	if batch.is_empty():
		return
	var from_of: Array = []  # for each act, the reserves it draws on; null for one whose thing or origin is gone
	var drawing := {}  # reserve -> how many acts draw on it
	var hungry := {}   # reserve -> how many of those are shoves, which can use all they get
	for entry: Array in batch:
		var proc: Process = entry[0]
		var effect: Effect = entry[1]
		proc.unpaid -= 1
		if not is_instance_valid(entry[2]) or not is_instance_valid(effect.origin):
			from_of.append(null)
			continue
		var from: Array = []
		for reserve: Variant in effect.reserves:
			if is_instance_valid(reserve) and not reserve in from and _may_draw(proc, reserve):
				from.append(reserve)
				drawing[reserve] = drawing.get(reserve, 0) + 1
				if effect.verb == Runes.PUSH:
					hungry[reserve] = hungry.get(reserve, 0) + 1
		from_of.append(from)
	var gave := {}
	var shares := {}
	for reserve: Variant in drawing:
		gave[reserve] = reserve.draw(0)
		shares[reserve] = gave[reserve] / drawing[reserve]
	# A tapped reserve that gave shows it, once for each cast it gave to.
	var shown_to := {}
	for i in batch.size():
		if from_of[i] == null:
			continue
		var proc: Process = batch[i][0]
		var effect: Effect = batch[i][1]
		for at in range(1, effect.reserves.size()):  # the first is the reserve in use, the rest were tapped
			var reserve: Variant = effect.reserves[at]
			if not reserve in from_of[i] or gave[reserve] <= 0.0 or shown_to.has([proc.id, reserve]):
				continue
			shown_to[[proc.id, reserve]] = true
			var out_of: Vector3 = reserve.global_position
			var into := Things.point_toward(effect.origin, out_of)
			if proc.result.shown.size() < SHOWN_KEPT:
				proc.result.shown.append({"tap": [out_of, into], "drawn": gave[reserve]})
			if _shows(proc, effect.origin, reserve.get_instance_id()):
				Effects.pulse(proc.result.stage, out_of, into)

	var notes: Array = []  # for each act that came to anything, what is kept of it: its path and its mana
	notes.resize(batch.size())
	# Lights first: what they are given and cannot use goes to the shoves.
	var spare := {}  # reserve -> what lights were given of it and could not use
	for i in batch.size():
		if from_of[i] == null or batch[i][1].verb != Runes.GLOW:
			continue
		var proc: Process = batch[i][0]
		var effect: Effect = batch[i][1]
		var thing: Node3D = batch[i][2]
		var share := 0.0
		for reserve: Variant in from_of[i]:
			share += shares[reserve]
		if share <= 0.0:
			proc.result.ran_dry = true
			continue
		var used := Things.light(thing, share)
		for reserve: Variant in from_of[i]:
			spare[reserve] = spare.get(reserve, 0.0) + shares[reserve] * (share - used) / share
		if used <= 0.0:
			continue  # nothing there to light
		var to := Things.center(thing)
		var lit: Array[Vector3] = [Things.point_toward(effect.origin, to), to]
		notes[i] = {"pulse": lit, "mana": used}
	for reserve: Variant in spare:
		if not hungry.has(reserve):
			reserve.put(spare[reserve])  # no shove to have it: it goes back where it came from

	# Then the shoves and the takings, in the order they were made.
	var before := {}  # thing -> how it was moving before any act of this moment
	var given := {}   # thing -> the velocity this moment's acts have given it so far
	for i in batch.size():
		if from_of[i] == null or batch[i][1].verb == Runes.GLOW:
			continue
		var proc: Process = batch[i][0]
		var effect: Effect = batch[i][1]
		var thing: Node3D = batch[i][2]
		var share := 0.0
		for reserve: Variant in from_of[i]:
			share += shares[reserve]
			if effect.verb == Runes.PUSH:
				share += spare.get(reserve, 0.0) / hungry[reserve]
		if share <= 0.0:
			proc.result.ran_dry = true
			continue
		if not before.has(thing):
			before[thing] = Things.velocity_of(thing)
			given[thing] = Vector3.ZERO
		var used := share
		var path: Array[Vector3]
		if effect.verb == Runes.TAKE:
			# What there is to take: its motion and its light, each as the mana it is worth.
			var moving: Vector3 = before[thing] + given[thing]
			var mass := Things.mass_of(thing)
			var motion := 0.0
			if moving.length() >= AT_REST and Things.host_of(thing).has_method("magic_impulse"):
				motion = 0.5 * mass * moving.length_squared() / JOULES
			used = minf(share, motion + Things.light_in(thing))
			# What it could not use goes back where it came from.
			for reserve: Variant in from_of[i]:
				reserve.put(shares[reserve] * (share - used) / share)
			if used <= 0.0:
				continue  # it has nothing to take
			var slowed := minf(used, motion)
			if slowed > 0.0:
				var left := sqrt(maxf(0.0, moving.length_squared() - 2.0 * JOULES * slowed / mass))
				var change := moving.normalized() * (left - moving.length())
				Things.impulse(thing, change)
				given[thing] += change
			if used > slowed:
				Things.dim(thing, used - slowed)
			var out_of := Things.center(thing)
			path = [out_of, Things.point_toward(effect.origin, out_of)]
		else:
			given[thing] += _push(effect, thing, share, before[thing] + given[thing])
			path = _push_path(effect, thing)
		notes[i] = {"pulse": path, "mana": used}

	for i in batch.size():
		if notes[i] == null:
			continue
		var proc: Process = batch[i][0]
		var effect: Effect = batch[i][1]
		var thing: Node3D = batch[i][2]
		var path: Array[Vector3] = notes[i]["pulse"]
		proc.result.spent += notes[i]["mana"]
		proc.result.acted = true
		proc.result.did = true
		if proc.result.shown.size() < SHOWN_KEPT:
			proc.result.shown.append(notes[i])
		if _shows(proc, effect.origin, thing.get_instance_id()):
			Effects.pulse(proc.result.stage, path[0], path[1])


## Whether a cast may draw on [param reserve]: not if it has been snuffed
## since the cast first had to do with it.
static func _may_draw(proc: Process, reserve: Variant) -> bool:
	if not proc.fed_by.has(reserve):
		proc.fed_by[reserve] = reserve.snuffed
	return proc.fed_by[reserve] == reserve.snuffed


## Whether what a cast does to the thing with this [param id] is drawn. A
## thing that goes on shoving beat after beat may say it does so quietly: a
## flock is not drawn shove by shove. And where a beat is a frame, a spell
## that goes on shows what it does to one thing only every so often.
static func _shows(proc: Process, origin: Node3D, id: int) -> bool:
	if proc.waited and origin.has_method("magic_quiet"):
		return false
	if paced_by_runes or not is_instance_valid(proc.clock):
		return true
	var now: int = proc.clock.beats
	if proc.drawn.has(id) and now - proc.drawn[id] < SHOWN_EVERY:
		return false
	proc.drawn[id] = now
	return true


## Leaves a trigger on the origin, kept by the reserve in use. Returns false
## if there is no reserve or it is keeping all it can. With a reserve that
## has nothing to keep it with, no trigger is left, and that is no failure.
func _leave_trigger(runes: Array[StringName]) -> bool:
	var reserve := _proc.reserve
	if not is_instance_valid(reserve) or not _origin.is_inside_tree():
		return false
	_last_id += 1
	if not reserve.feed(_last_id):
		return false
	if not reserve.holds(_last_id):
		reserve.leave(_last_id)
		return true
	_watch(_last_id, runes, _origin, reserve)
	_proc.result.acted = true
	_proc.result.did = true
	return true


## A trigger: carries [param runes] out each time something new comes to be
## what [param origin] indicates, until the reserve keeping it is snuffed
## or lets go of it.
## What is indicated when it is left does not count as new.
static func _watch(id: int, runes: Array[StringName], origin: Node3D, reserve: Node3D) -> void:
	var snuffed: int = reserve.snuffed
	origin.set_meta(WATCHING, origin.get_meta(WATCHING, 0) + 1)
	# What comes is a thing, whichever part of it is indicated.
	var seen: Node3D = _arrived_at(origin)
	while true:
		await origin.get_tree().physics_frame
		if (not is_instance_valid(origin) or not origin.is_inside_tree()
				or not is_instance_valid(reserve) or reserve.snuffed != snuffed
				or not reserve.holds(id)):
			break
		var now := _arrived_at(origin)
		if now == seen or (not is_instance_valid(seen) and now == null):
			continue
		seen = now
		if now != null:
			var result := cast(runes, now, origin, reserve, id)
			if not result.running or not result.ok():
				Things.show_cast(origin, result.ok())
	if is_instance_valid(reserve):
		reserve.leave(id)
	if is_instance_valid(origin):
		origin.set_meta(WATCHING, origin.get_meta(WATCHING, 1) - 1)


static func _arrived_at(origin: Node3D) -> Node3D:
	var indicated := Things.indicated_by(origin)
	return Things.host_of(indicated) if indicated != null else null


func _fizzle() -> Variant:
	if not _proc.halted:
		_proc.result.fizzled = true
		_proc.halted = true
	return null


func _noun(thing: Node3D) -> Variant:
	if thing == null:
		return Group.new()  # it stands for nothing: an empty set
	if not _quiet:
		_record({"flash": thing})
		# A spell lights up what it names the first time it names it: one that goes on beat after beat would
		# otherwise keep it lit. Paced by runes, that is whatever it names before it first waits.
		var id := thing.get_instance_id()
		if not (_proc.waited if paced_by_runes else _proc.flashed.has(id)):
			_proc.flashed[id] = true
			Things.flash(thing)
		_proc.result.acted = true
	return thing


## The things a value stands for, or null if it is not things at all.
static func _set_of(value: Variant) -> Variant:
	if value is Group:
		return value.things
	if value is Node3D:
		var one: Array[Node3D] = [value]
		return one
	return null


## Whether a value stands for nothing: no things, an act on no things, a
## direction with nowhere to go, or nothing at all.
static func _nothing(value: Variant) -> bool:
	if value is Group:
		return value.things.is_empty()
	if value is Effect:
		return value.things.is_empty()
	if value is Heading:
		return value.nowhere
	return value == null


## The middle of some things, or null if there are none.
static func _middle(things: Array) -> Variant:
	var sum := Vector3.ZERO
	var count := 0
	for thing: Variant in things:
		if is_instance_valid(thing):
			sum += Things.center(thing)
			count += 1
	return sum / count if count > 0 else null


## A set as a value: one thing is the thing itself.
static func _as_value(things: Array[Node3D]) -> Variant:
	if things.size() == 1:
		return things[0]
	var group := Group.new()
	group.things = things
	return group


## The things these are, or are on, each once and in the same order.
static func _hosts(things: Array[Node3D]) -> Array[Node3D]:
	var hosts: Array[Node3D] = []
	for thing in things:
		var host := Things.host_of(thing)
		if not host in hosts:
			hosts.append(host)
	return hosts


## Whether a value is an inscription with nothing written in it.
static func _blank(value: Variant) -> bool:
	return value is Node3D and Things.is_slot(value) and value.runes.is_empty()


## Runs a spell from the middle of another: a quoted one right here, or the
## one written in a slot from the thing the slot is on, with whatever this
## cast comes out of as its cause. It comes about a beat later, and is what
## is written in the slot by then; several come about a beat apart.
func _cast(spell: Variant, each: Array = []) -> Variant:
	if spell is Group:
		var last: Variant = null
		for slot in spell.things:  # each in turn, nearest first
			if _proc.halted:
				break
			last = await _cast(slot, each)
		return null if _proc.halted else last
	if _blank(spell):
		return null  # nothing is written there: there is nothing to cast
	if _proc.depth >= MAX_DEPTH:
		return _fizzle()  # nested too deep
	if not (spell is Quoted or (spell is Node3D and Things.is_slot(spell))):
		return _fizzle()  # a thing, an effect or nothing at all is not a spell
	if not await _stage():
		return null
	var runes: Array[StringName] = []
	var origin := _origin
	if spell is Quoted:
		runes = spell.runes
	elif is_instance_valid(spell) and not Things.spell_of(spell).is_empty():  # a slot
		runes = Things.spell_of(spell)
		origin = Things.host_of(spell)
	else:
		return null  # it was wiped, or is gone, before the cast came about
	_proc.depth += 1
	# A thing casting its own slot passes its caster on.
	# A quote goes on with the this of the spell it is cast in; a thing's own spell has its own, unless each hands it one.
	var value: Variant = await _run(_proc, runes, _caster if origin == _origin else _origin, origin,
			_held if spell is Quoted else null, each if not each.is_empty() else _each if spell is Quoted else [])
	if spell is Node3D:
		Things.show_cast(spell, _proc.result.ok())
	_proc.depth -= 1
	return value


## Carries an effect out on each thing it acts on. An act that costs mana,
## a shove or a light, is not carried out here: it is held back to be shared
## out with the cast's other such acts.
func _perform(effect: Effect) -> void:
	if effect.verb == Runes.BIND:
		_bind(effect)
		return
	for thing in effect.things:
		if _proc.halted or not is_instance_valid(effect.origin):
			return
		if not is_instance_valid(thing):
			continue
		var path: Array[Vector3]
		match effect.verb:
			Runes.PUSH, Runes.GLOW, Runes.TAKE:
				_owe(effect, thing)
				continue
			Runes.INSCRIBE:
				var to := Things.center(thing)
				var from := Things.point_toward(effect.origin, to)
				if from.distance_to(to) > INSCRIBE_RANGE:
					to = from + (to - from).normalized() * INSCRIBE_RANGE
					_fizzle()  # it falls short
				elif not Things.inscribe(thing, effect.spell):
					_fizzle()  # nowhere to write it, or no room
				path = [from, to]
			Runes.STOP:
				_settle(_proc)  # what came before it has happened by then
				var to := Things.center(thing)
				path = [Things.point_toward(effect.origin, to), to]
				var reserve := Things.reserve_of(thing)
				if reserve == null:
					_fizzle()  # it has no reserve
				elif paced_by_runes:
					reserve.snuff()
				else:
					_owe(effect, thing)  # on the beat, after what was made before it
		_proc.result.acted = true
		_proc.result.did = true
		_record({"pulse": path})
		Effects.pulse(_proc.result.stage, path[0], path[1])


## Holds an act back to be paid for: with the cast's other such acts where
## spells are paced by runes, and otherwise on the beat, with everyone's.
func _owe(effect: Effect, thing: Node3D) -> void:
	if paced_by_runes:
		_proc.pending.append([_proc, effect, thing])
	elif is_instance_valid(_proc.clock):
		_proc.clock.owed.append([_proc, effect, thing])
	else:
		return
	_proc.unpaid += 1


## Ties the things of [param effect] together with a bond, kept by the
## reserve in use as a trigger is. With no reserve to keep it, or one that
## is keeping all it can, that is a fizzle. Tying what the same reserve
## already has tied in just this way changes nothing.
func _bind(effect: Effect) -> void:
	var tied: Array[Node3D] = []
	for thing in effect.things:
		if is_instance_valid(thing) and thing.is_inside_tree():
			tied.append(thing)
	if tied.size() < 2 or _proc.halted or not is_instance_valid(effect.origin):
		return
	var reserve := _proc.reserve
	var stage := _proc.result.stage
	if not is_instance_valid(reserve) or not is_instance_valid(stage) or not stage.is_inside_tree():
		_fizzle()  # no reserve to keep it
		return
	if Bond.kept(stage.get_tree(), reserve, tied):
		return
	_last_id += 1
	if not reserve.feed(_last_id):
		_fizzle()  # it is keeping all it can
		return
	if not reserve.holds(_last_id):
		reserve.leave(_last_id)  # nothing to keep it with: no bond, and no failure
		return
	var bond := Bond.new()
	bond.id = _last_id
	bond.things = tied
	bond.reserve = reserve
	stage.add_child(bond)
	_proc.result.acted = true
	_proc.result.did = true
	for thing in tied:
		var to := Things.center(thing)
		var path: Array[Vector3] = [Things.point_toward(effect.origin, to), to]
		if path[0].distance_to(to) > FAR:
			continue  # the earth
		_record({"pulse": path})
		Effects.pulse(stage, path[0], path[1])


## Notes something the cast did, up to a point: a spell that never ends
## would otherwise keep notes for ever.
func _record(what: Dictionary) -> void:
	if _proc.result.shown.size() < SHOWN_KEPT:
		_proc.result.shown.append(what)


## Shoves one thing with [param mana] and returns the change it made to
## the thing's velocity. [param moving] is how the thing is moving already,
## other shoves of this moment counted in.
##
## Mana is energy, and a shove turns it into motion: the thing's kinetic
## energy along the line of the shove changes by just the mana given. A
## thing at rest that gets a mana for every ten kilograms of it leaves at the
## speed of an ordinary shove; four times the mana, or a quarter of the mass, is
## twice the speed. A thing already going that way gains less speed from
## the same mana, since it takes more energy to speed up what is fast. One
## coming the other way is slowed first, at the cost of the energy it had
## along that line, and only what is left of the mana sends it back. So no
## number of shoves gives a thing more energy than the mana they had.
##
## The shove goes where [method _along] says. A way also scales the speed
## that comes of it: that is the way's own, and outside the reckoning.
static func _push(effect: Effect, thing: Node3D, mana: float, moving: Vector3) -> Vector3:
	var along := _along(effect, thing)
	if along == Vector3.ZERO:
		return Vector3.ZERO  # there is no direction to move it in
	# Speeds squared stand for energy here, signed by which way along the line.
	var going := moving.dot(along)
	var squared := going * absf(going) + 2.0 * JOULES * mana / Things.mass_of(thing)
	var change := signf(squared) * sqrt(absf(squared)) - going
	if effect.way != null:
		change *= effect.way.speed
	Things.impulse(thing, along * change)
	return along * change


## Where an end of a direction is: a place is itself, and a thing is where
## it is now. [param flat] takes a thing's middle; otherwise it is the point
## a shove out of that thing is measured from, which for something wide and
## flat is not its middle. Null if there is no such end, or its thing is gone.
static func _place(end: Variant, flat: bool, toward: Variant = null) -> Variant:
	if end is Vector3:
		return end
	if end is Array:  # several things: the middle of those still there
		var sum := Vector3.ZERO
		var count := 0
		for thing: Variant in end:
			if is_instance_valid(thing):
				sum += Things.center(thing)
				count += 1
		return sum / count if count > 0 else null
	if not (end is Node3D and is_instance_valid(end)):
		return null
	if flat:
		return Things.center(end)
	return Things.shove_point(end, toward if toward != null else Things.center(end))


## The way a shove sends [param thing], as a direction of length one, or
## nothing if it has nowhere to go. With no direction given that is straight
## away from the origin, turned by the way if it was given one. A thing that
## what it is shoved away from is carrying goes the way that one is looking,
## out of its hand: that is what "away" is for something held. Negated, it
## is the reverse of all that.
static func _along(effect: Effect, thing: Node3D) -> Vector3:
	var at := Things.center(thing)
	var heading := effect.heading
	if heading == null:
		heading = Heading.new()
		heading.from = effect.origin
	if heading.nowhere:
		return Vector3.ZERO
	var along := Vector3.ZERO
	if heading.going != null:
		along = _going(heading.going)
		if along == Vector3.ZERO:
			return Vector3.ZERO  # they are standing still
	elif heading.circling:
		# Round a line through where the spell comes out of: the line of sight
		# to the one thing, or what the arc from the one to the other turns on.
		var middle := Things.center(effect.origin)
		var near: Variant = _place(heading.from, true)
		if near == null or near.distance_to(middle) < TOUCHING:
			return Vector3.ZERO  # there is no line of sight
		var axis: Vector3 = (near - middle).normalized()
		if heading.to != null:
			var far: Variant = _place(heading.to, true)
			if far == null or far.distance_to(middle) < TOUCHING:
				return Vector3.ZERO
			axis = axis.cross((far - middle).normalized())
			if axis.length() < 0.01:
				return Vector3.ZERO  # the two are in one line with it: there is no arc
			axis = axis.normalized()
		var out: Vector3 = (at - middle) - axis * (at - middle).dot(axis)  # its shortest way out from the line
		if out.length() < TOUCHING:
			return Vector3.ZERO  # it is on the line
		along = axis.cross(out).normalized()
	elif heading.from != null and heading.to != null:
		var near: Variant = _place(heading.from, true)
		var far: Variant = _place(heading.to, true)
		if near == null or far == null or near.distance_to(far) < TOUCHING:
			return Vector3.ZERO  # there is no line
		along = (far - near).normalized()
	elif heading.from != null:
		var near: Variant = _place(heading.from, false, at)
		if near == null or near.distance_to(at) < TOUCHING:
			return Vector3.ZERO
		along = (at - near).normalized()
		if heading.from is Node3D and thing.get("holder") == heading.from and heading.from.has_method("held_way"):
			along = heading.from.held_way()
	else:
		var far: Variant = _place(heading.to, true)
		if far == null or far.distance_to(at) < TOUCHING:
			return Vector3.ZERO
		along = (far - at).normalized()
	if effect.way != null:
		along = (effect.way.spin * along).normalized()
	return -along if effect.negated else along


## The way [param movers] are going between them, as a direction of length
## one: nothing if, between them, they are as good as standing still.
static func _going(movers: Array) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for mover: Variant in movers:
		if is_instance_valid(mover):
			sum += Things.velocity_of(mover)
			count += 1
	if count == 0 or sum.length() / count < STILL:
		return Vector3.ZERO
	return sum.normalized()


## The line a shove is drawn along, the way it pushes.
static func _push_path(effect: Effect, thing: Node3D) -> Array[Vector3]:
	var at := Things.center(thing)
	var heading := effect.heading
	var path: Array[Vector3] = [at, at]
	if heading == null or (not heading.circling and heading.to == null and heading.going == null and not heading.nowhere):
		var out_of: Variant = effect.origin if heading == null else heading.from
		var start: Variant = _place(out_of, true)
		if out_of is Node3D and is_instance_valid(out_of):
			start = Things.point_toward(out_of, at)
		path = [start if start != null else at, at]
		if effect.negated:
			path.reverse()
	elif not heading.circling and heading.from == null and heading.going == null and not heading.nowhere:
		var far: Variant = _place(heading.to, true)
		path = [at, far if far != null else at]
		if effect.negated:
			path.reverse()
	else:
		path = [at, at + _along(effect, thing) * 1.5]
	if path[0].distance_to(path[1]) > FAR:
		path = [at, at + _along(effect, thing) * 1.5]  # too far off to draw a line to: the way it goes, then
	var out_of := Things.center(effect.origin)
	if at.distance_to(out_of) > FAR:
		path = [out_of, out_of + (at - out_of).normalized() * 1.5]  # the earth itself: a start toward it
	return path
