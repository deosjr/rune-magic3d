extends Node3D
## A store of mana on a thing. Add it as a child named "Reserve".
##
## A spell draws on one reserve at a time, by default that of the thing it
## is cast from. A reserve holds up to its limit and fills at a steady rate;
## a spell that finds too little in it waits. The limit is how much can
## happen in one go, the rate how fast anything that keeps going can go.
## One that does not fill at all is a charge: what is in it is all there
## will be, and a spell that uses it up ends there.
##
## A reserve can feed several spells at once, up to a few. They take turns:
## one spell takes what it can, then goes to the back of the line, and
## nobody takes mana ahead of a spell already waiting. Snuffing a reserve empties it and ends
## every spell it was feeding; it goes on filling afterwards.
##
## The player carries one. A statue or a plate has none of its own: it needs
## a gemstone, which is a reserve that can be seen. The gem's glow shows how
## full it is.

const GEM_COLOR := Color(0.55, 0.85, 1.0)
const FEEDS := 8  ## Spells it can feed at once.

var limit := 20.0   ## Most mana it holds.
var refill := 16.0  ## Mana it gains each second.
var level := -1.0   ## Mana in it now; full to begin with unless set.
var gained := 0.0   ## All the mana it has ever filled up by: tells whether any came in.
var gem := false    ## Whether it shows as a gemstone where this node is.
var gem_size := 0.14
var snuffed := 0    ## How many times it has been snuffed: a spell fed since before the last is over.

var _fed := {}               ## The casts it is feeding, by id.
var _line: Array[int] = []   ## Those of them waiting for mana, first in line first.
var _turn := -1              ## The cast that is taking mana just now,
var _turn_frame := -1        ## and the physics frame it last took some in.

var _stone: StandardMaterial3D


func _ready() -> void:
	if level < 0.0:
		level = limit
	if not gem:
		return
	# A sphere with four sides and two rings is an octahedron: a cut stone.
	var cut := SphereMesh.new()
	cut.radius = gem_size
	cut.height = gem_size * 2.6
	cut.radial_segments = 4
	cut.rings = 1
	_stone = StandardMaterial3D.new()
	_stone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stone.albedo_color = GEM_COLOR
	var mesh := MeshInstance3D.new()
	mesh.mesh = cut
	mesh.material_override = _stone
	add_child(mesh)


func _physics_process(delta: float) -> void:
	var before := level
	level = minf(limit, level + refill * delta)
	gained += level - before
	if _stone != null:
		_stone.albedo_color = GEM_COLOR.darkened(0.75 * (1.0 - fullness()))


## Starts feeding the cast [param id]. Returns false if it is feeding all it
## can already.
func feed(id: int) -> bool:
	if not _fed.has(id) and _fed.size() >= FEEDS:
		return false
	_fed[id] = true
	return true


## Stops feeding a cast that has come to an end.
func leave(id: int) -> void:
	_fed.erase(id)
	_line.erase(id)


## How many casts it is feeding.
func feeding() -> int:
	return _fed.size()


## Takes [param cost] out for the cast [param id], if it is that cast's turn
## and there is that much.
##
## A turn lasts for as long as a cast keeps taking without a pause. A cast
## that runs short after taking goes to the back of the line. One that finds
## nothing when its turn comes keeps its place, and nobody takes ahead of a
## cast that is waiting.
func take(id: int, cost: float) -> bool:
	var now := Engine.get_physics_frames()
	var mid_turn := _turn == id and _turn_frame == now
	if not mid_turn and not _line.is_empty() and _line[0] != id:
		if not id in _line:
			_line.append(id)
		return false
	if level < cost:
		if mid_turn:
			_line.erase(id)
			_line.append(id)  # it has had its turn
			_turn = -1
		elif _line.is_empty():
			_line.append(id)  # first in line
		return false
	level -= cost
	_line.erase(id)
	_turn = id
	_turn_frame = now
	return true


## Empties it and ends every spell it is feeding.
func snuff() -> void:
	snuffed += 1
	level = 0.0
	_line.clear()
	_turn = -1


## How full it is, 0 to 1.
func fullness() -> float:
	return clampf(level / limit, 0.0, 1.0) if limit > 0.0 else 0.0
