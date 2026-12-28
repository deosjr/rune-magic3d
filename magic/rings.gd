extends Node3D
## The player's mana: a ring with a gemstone on each finger of the dominant
## hand. Add it as a child named "Reserve"; it answers to the same calls as
## a gem does.
##
## A ring gives only while its finger is held out. A spell takes all that
## the rings held out have in them, so which fingers are out is how hard
## the spell shoves, and with none out it shoves nothing at all.
##
## The rings hold 1, 2, 4 and 8, from the index finger to the little one:
## held out in turn they count in binary, up to 15. They are told apart by
## colour, red, blue, yellow and green, and not by size.
##
## A spell that lasts, one that goes on past its first beat or a trigger, is
## kept going for as long as any finger is held out, and every beat it takes
## what the rings held out have by then. Clenching the hand into a fist
## ends every lasting spell of yours at once.
##
## Every ring fills from empty in a beat.

const FILL_TIME := 0.25  ## How long a ring takes to fill from empty (s): a beat.
const COUNT := 4
## What each ring holds, index finger to little finger.
const SIZES: Array[float] = [1.0, 2.0, 4.0, 8.0]
## The colour of each ring's gem.
const COLORS: Array[Color] = [Color(0.95, 0.25, 0.2), Color(0.3, 0.55, 1.0), Color(1.0, 0.85, 0.25),
		Color(0.35, 0.85, 0.4)]

var out: Array[bool] = [true, false, false, false]  ## Which fingers are held out.
var levels: Array[float] = []  ## Mana in each ring now.
var snuffed := 0  ## How many times they have been snuffed.

var _fed := {}   ## The lasting spells they are keeping going, by id.


func _ready() -> void:
	levels.assign(SIZES)


func _physics_process(delta: float) -> void:
	for ring in COUNT:
		levels[ring] = minf(SIZES[ring], levels[ring] + SIZES[ring] / FILL_TIME * delta)


## Holds a finger out, or curls it.
func hold_out(ring: int, on: bool) -> void:
	out[ring] = on


func toggle(ring: int) -> void:
	hold_out(ring, not out[ring])


## Holds out the fingers that add up to [param amount], and curls the others.
func count(amount: int) -> void:
	for ring in COUNT:
		hold_out(ring, (amount >> ring) & 1 == 1)


## The number the fingers held out add up to: what [method count] was given.
func counted() -> int:
	var amount := 0
	for ring in COUNT:
		if out[ring]:
			amount |= 1 << ring
	return amount


## What a spell cast now would have to shove with, if the rings were full.
func strength() -> float:
	var total := 0.0
	for ring in COUNT:
		if out[ring]:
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


## Whether a lasting spell can still go on: while any finger is held out.
func holds(_id: int) -> bool:
	return true in out


## Takes all that the rings held out have and returns how much that was.
## [param _id] is the spell it is for and [param _kin] the trigger that set
## that spell off, if any; the rings make nothing of either.
func draw(_id: int, _kin := 0) -> float:
	var total := 0.0
	for ring in COUNT:
		if out[ring]:
			total += levels[ring]
			levels[ring] = 0.0
	return total


## Takes back mana that was drawn and not used, into the rings held out.
func put(mana: float) -> void:
	for ring in COUNT:
		if out[ring] and mana > 0.0:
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
		if out[ring]:
			held += levels[ring]
			most += SIZES[ring]
	return clampf(held / most, 0.0, 1.0) if most > 0.0 else 0.0
