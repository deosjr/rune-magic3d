extends Node3D
## The player's mana: rings with gemstones on the fingers. Add it as a child
## named "Reserve"; it answers to the same calls as a gem does.
##
## A ring gives only while its finger is held out. A spell takes all that
## the rings held out have in them, so which fingers are out is how hard
## the spell shoves, and with none out it shoves nothing at all.
##
## There is a place for a ring on each of eight fingers, and each place
## holds twice the one before: 1, 2, 4 and 8 on the dominant hand from the
## index finger to the little one, then 16, 32, 64 and 128 on the other
## hand. Held out in turn they count in binary. You start with the four of
## the dominant hand. The others have to be found, and until one is, its
## finger is bare: it can be held out or curled and gives nothing. Rings
## are told apart by colour, not by size.
##
## A spell that lasts, one that goes on past its first beat or a trigger, is
## kept going for as long as any ringed finger is held out, and every beat
## it takes what the rings held out have by then. With every ringed finger
## curled, every lasting spell of yours ends.
##
## A ring fills slowly: from empty it takes twelve seconds, whatever its
## size. So one spell has all the rings held out hold, and one cast right
## after it has only what has come back since; a spell that goes on, and
## shoves each time round, waits for the rings to fill each time, and so
## shoves every twelve seconds. That is what keeps a shove at yourself from
## holding you up in the air: it takes a mana and a half a second to hold
## up a person of eighty kilograms, and the four rings of the dominant
## hand, fifteen between them, give a mana and a quarter. A ring can be a quick one, which fills
## in a beat: that is a property of the ring that was found.

const FILL_TIME := 12.0  ## How long a ring takes to fill from empty (s), unless it is a quick one.
const QUICK := 0.25     ## How long a quick ring takes: a beat.
const HAND := 4          ## Fingers on a hand.
const COUNT := 8
## What each ring holds: the dominant hand's, index finger to little finger,
## then the other hand's.
const SIZES: Array[float] = [1.0, 2.0, 4.0, 8.0, 16.0, 32.0, 64.0, 128.0]
## The colour of each ring's gem.
const COLORS: Array[Color] = [Color(0.95, 0.25, 0.2), Color(0.3, 0.55, 1.0), Color(1.0, 0.85, 0.25),
		Color(0.35, 0.85, 0.4), Color(0.72, 0.42, 1.0), Color(1.0, 0.55, 0.15), Color(0.92, 0.92, 0.97),
		Color(1.0, 0.5, 0.75)]

var owned: Array[bool] = [true, true, true, true, false, false, false, false]  ## Which rings you have.
var out: Array[bool] = [true, false, false, false, true, true, true, true]  ## Which fingers are held out.
var levels: Array[float] = []  ## Mana in each ring now.
var fill_times: Array[float] = []  ## How long each ring takes to fill from empty (s).
var snuffed := 0  ## How many times they have been snuffed.

var _fed := {}   ## The lasting spells they are keeping going, by id.


func _init() -> void:
	levels.assign(SIZES)
	fill_times.resize(COUNT)
	fill_times.fill(FILL_TIME)


func _physics_process(delta: float) -> void:
	for ring in COUNT:
		levels[ring] = minf(SIZES[ring], levels[ring] + SIZES[ring] / fill_times[ring] * delta)


## Holds a finger out, or curls it.
func hold_out(ring: int, on: bool) -> void:
	out[ring] = on


func toggle(ring: int) -> void:
	hold_out(ring, not out[ring])


## Whether a ring gives right now: you have it and its finger is held out.
func gives(ring: int) -> bool:
	return owned[ring] and out[ring]


## Puts a ring on its finger. It is full, and gives at once if that finger
## is held out. [param fill_time] is how long this one takes to fill from
## empty, if not as long as most.
func find(ring: int, fill_time := FILL_TIME) -> void:
	owned[ring] = true
	levels[ring] = SIZES[ring]
	fill_times[ring] = fill_time


## Holds out the ringed fingers that add up to [param amount], and curls
## the other ringed ones. Bare fingers stay as they are.
func count(amount: int) -> void:
	for ring in COUNT:
		if owned[ring]:
			hold_out(ring, (amount >> ring) & 1 == 1)


## The number the ringed fingers held out add up to: what [method count]
## was given.
func counted() -> int:
	var amount := 0
	for ring in COUNT:
		if gives(ring):
			amount |= 1 << ring
	return amount


## What a spell cast now would have to shove with, if the rings were full.
func strength() -> float:
	var total := 0.0
	for ring in COUNT:
		if gives(ring):
			total += SIZES[ring]
	return total


## How full a ring is, 0 to 1.
func ring_fullness(ring: int) -> float:
	return clampf(levels[ring] / SIZES[ring], 0.0, 1.0)


## Starts keeping the lasting spell [param id] going. With no finger held
## out it has nothing to go on with, which [method holds] will say.
func feed(id: int) -> bool:
	_fed[id] = true
	return true


## Lets go of a spell that has come to an end.
func leave(id: int) -> void:
	_fed.erase(id)


## How many lasting spells the rings are keeping going.
func feeding() -> int:
	return _fed.size()


## Whether a lasting spell can still go on: while any ringed finger is held out.
func holds(_id: int) -> bool:
	for ring in COUNT:
		if gives(ring):
			return true
	return false


## Takes all that the rings held out have and returns how much that was.
## [param _id] is the spell it is for and [param _kin] the trigger that set
## that spell off, if any; the rings make nothing of either.
func draw(_id: int, _kin := 0) -> float:
	var total := 0.0
	for ring in COUNT:
		if gives(ring):
			total += levels[ring]
			levels[ring] = 0.0
	return total


## Takes back mana that was drawn and not used, into the rings held out.
func put(mana: float) -> void:
	for ring in COUNT:
		if gives(ring) and mana > 0.0:
			var room := SIZES[ring] - levels[ring]
			levels[ring] += minf(room, mana)
			mana -= minf(room, mana)


## Empties every ring and ends every spell they were keeping going.
func snuff() -> void:
	snuffed += 1
	_fed.clear()
	for ring in COUNT:
		levels[ring] = 0.0


## How full the rings held out are, taken together, 0 to 1.
func fullness() -> float:
	var held := 0.0
	var most := 0.0
	for ring in COUNT:
		if gives(ring):
			held += levels[ring]
			most += SIZES[ring]
	return clampf(held / most, 0.0, 1.0) if most > 0.0 else 0.0
