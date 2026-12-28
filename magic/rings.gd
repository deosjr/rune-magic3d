extends Node3D
## The player's mana: a ring with a gemstone on every finger. Add it as a
## child named "Reserve"; it answers to the same calls as a gem does.
##
## A ring gives only while its finger is held out. A spell takes all that
## the rings held out have in them, so which fingers are out is how hard
## the spell shoves, and with none out it shoves nothing at all.
##
## The rings of the dominant hand hold 1, 2, 4 and 8, from the index finger
## to the little one: held out in turn they count in binary, up to 15. They
## give once to each spell. A spell that lasts gets nothing more from them.
##
## The rings of the other hand hold 1 each and are for what lasts. A spell
## that goes on past its first beat, or a trigger, takes the free ones that
## are held out as it begins to last, and from then on they are its own:
## they fill for it again every beat, and no other spell gets anything from
## them. It goes on for as long as one of them stays out. Curl the finger
## and the ring is free again; curl the last and the spell ends. A spell
## with none of them free ends with its first beat, and a trigger is not
## left at all.
##
## Every ring fills from empty in a beat.

const FILL_TIME := 0.25  ## How long a ring takes to fill from empty (s): a beat.
const HAND := 4         ## Rings on one hand.
const COUNT := 8
## What each ring holds: the dominant hand's first, index finger to little
## finger, then the other hand's.
const SIZES: Array[float] = [1.0, 2.0, 4.0, 8.0, 1.0, 1.0, 1.0, 1.0]

var out: Array[bool] = [true, false, false, false, false, false, false, false]  ## Which fingers are held out.
var levels: Array[float] = []  ## Mana in each ring now.
var bound: Array[int] = [0, 0, 0, 0, 0, 0, 0, 0]  ## The lasting spell each ring belongs to, or 0.
var snuffed := 0  ## How many times they have been snuffed.

var _fed := {}   ## The lasting spells they are keeping going, by id.
var _gave := {}  ## The spells that have had what the dominant hand gives.


func _ready() -> void:
	levels.assign(SIZES)


func _physics_process(delta: float) -> void:
	for ring in COUNT:
		levels[ring] = minf(SIZES[ring], levels[ring] + SIZES[ring] / FILL_TIME * delta)


## Whether a ring is one of those that keep a lasting spell going.
static func flows(ring: int) -> bool:
	return ring >= HAND


## Holds a finger out, or curls it. A curled finger's ring lets go of the
## spell it belonged to.
func hold_out(ring: int, on: bool) -> void:
	out[ring] = on
	if not on:
		bound[ring] = 0


func toggle(ring: int) -> void:
	hold_out(ring, not out[ring])


## Holds out the dominant hand's fingers that add up to [param amount], and
## curls its others.
func count(amount: int) -> void:
	for ring in HAND:
		hold_out(ring, (amount >> ring) & 1 == 1)


## What a spell cast now would have to shove with, if the rings were full.
func strength() -> float:
	var total := 0.0
	for ring in COUNT:
		if out[ring] and bound[ring] == 0:
			total += SIZES[ring]
	return total


## Whether a ring belongs to a lasting spell.
func busy(ring: int) -> bool:
	return bound[ring] != 0


## How full a ring is, 0 to 1.
func ring_fullness(ring: int) -> float:
	return clampf(levels[ring] / SIZES[ring], 0.0, 1.0)


## Starts keeping the lasting spell [param id] going: the free rings of the
## other hand that are held out become its own. If there are none it has
## nothing to go on with, which [method holds] will say.
func feed(id: int) -> bool:
	_fed[id] = true
	for ring in range(HAND, COUNT):
		if out[ring] and bound[ring] == 0:
			bound[ring] = id
	return true


## Lets go of a spell that has come to an end.
func leave(id: int) -> void:
	_fed.erase(id)
	_gave.erase(id)
	for ring in COUNT:
		if bound[ring] == id:
			bound[ring] = 0


## How many lasting spells the rings are keeping going.
func feeding() -> int:
	return _fed.size()


## Whether the lasting spell [param id] still has a ring of its own held out.
func holds(id: int) -> bool:
	for ring in range(HAND, COUNT):
		if bound[ring] == id and out[ring]:
			return true
	return false


## Takes all that the rings held out have for the spell [param id] and
## returns how much that was. The dominant hand gives to a spell once. The
## other hand's rings give if they are free or the spell's own, or the own
## rings of [param kin], the trigger that set the spell off.
func draw(id: int, kin := 0) -> float:
	var total := 0.0
	for ring in COUNT:
		if not out[ring]:
			continue
		if flows(ring):
			if bound[ring] != 0 and bound[ring] != id and bound[ring] != kin:
				continue
		elif _gave.has(id):
			continue
		total += levels[ring]
		levels[ring] = 0.0
	_gave[id] = true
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
	_gave.clear()
	for ring in COUNT:
		levels[ring] = 0.0
		bound[ring] = 0


## How full the rings held out are, taken together, 0 to 1.
func fullness() -> float:
	var held := 0.0
	var most := 0.0
	for ring in COUNT:
		if out[ring]:
			held += levels[ring]
			most += SIZES[ring]
	return clampf(held / most, 0.0, 1.0) if most > 0.0 else 0.0
