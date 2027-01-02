extends Node3D
## A store of mana on a thing: a gemstone. Add it as a child named "Reserve".
##
## Mana pays for acts, and the acts that cost are a shove, a light and a
## taking. A spell does not ask for an amount: when it comes to shove, it
## takes all the gem has and shares that over what it shoves. So the size of a gem is how hard the
## thing it is on can shove, and nothing is left for whoever asks next
## until it has filled again.
##
## A gem fills by itself, and slowly: left to itself it takes thirty-six
## seconds from empty, three times as long as a ring. So what a gem gives
## once it gives in full, and a spell that goes on and has emptied it waits
## for it to fill before it goes round again. A thing whose own spell is to
## go round often is given a quick one, which fills in a quarter of a
## second: then its spell goes round four times a second, with a full gem
## every time, and two such spells on one gem get as much between them as
## one would alone. One that does not fill at all is a charge: what is in it
## is all there will be.
##
## A spell that lasts, one that goes on past its first beat or a trigger, is
## kept going by a gem, and a
## gem keeps only a few going at once. Snuffing a gem empties it and ends
## every spell it was keeping going; it goes on filling afterwards.
##
## A statue or a plate has one, set where it can be seen: its size shows
## how much it holds and its glow how full it is. The player has rings
## instead, which answer to the same calls.

const GEM_COLOR := Color(0.55, 0.85, 1.0)
const FEEDS := 8        ## Lasting spells it can keep going at once.
const FILL_TIME := 36.0  ## How long a gem takes to fill from empty (s), left to itself.
const QUICK := 0.25      ## How long a quick one takes: a beat.

## Whether a gem left to itself is a quick one. The rooms built before the
## castle were made with those, and whoever builds them says so here.
static var quick_by_default := false
const PERSON := 8.0     ## A gem this size shoves a person as hard as a finger's worth shoves a door.

var limit := PERSON  ## Its size: the most mana it holds, and so the most it gives at once.
var refill := -1.0   ## Mana it gains each second. Unset, it fills in FILL_TIME; 0 makes it a charge.
var level := -1.0    ## Mana in it now; full to begin with unless set.
var gem := false     ## Whether it shows as a gemstone where this node is.
var gem_size := -1.0  ## How big it is drawn (m). Unset, that goes by its size.
var stone: Mesh      ## What it is drawn as, if not as a plain cut stone: white, to take the gem's colour.
var snuffed := 0     ## How many times it has been snuffed: a spell kept going since before the last is over.

var _fed := {}  ## The lasting spells it is keeping going, by id.

var _stone: StandardMaterial3D


func _ready() -> void:
	if refill < 0.0:
		refill = limit / (QUICK if quick_by_default else FILL_TIME)
	if level < 0.0:
		level = limit
	if gem_size < 0.0:
		gem_size = size_for(limit)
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
	if stone != null:
		_stone.vertex_color_use_as_albedo = true  # its facets differ, and the gem's glow colours them all
		_stone.vertex_color_is_srgb = true
	var mesh := MeshInstance3D.new()
	mesh.mesh = stone if stone != null else cut
	mesh.material_override = _stone
	add_child(mesh)


func _physics_process(delta: float) -> void:
	level = minf(limit, level + refill * delta)
	if _stone != null:
		_stone.albedo_color = GEM_COLOR.darkened(0.75 * (1.0 - fullness()))


## How big a gem that holds [param mana] is drawn (m): eight times the mana
## is twice the stone.
static func size_for(mana: float) -> float:
	return 0.07 * pow(maxf(mana, 0.1), 1.0 / 3.0)


## Starts keeping the lasting spell [param id] going. Returns false if it is
## keeping all it can already.
func feed(id: int) -> bool:
	if not _fed.has(id) and _fed.size() >= FEEDS:
		return false
	_fed[id] = true
	return true


## Lets go of a spell that has come to an end.
func leave(id: int) -> void:
	_fed.erase(id)


## How many lasting spells it is keeping going.
func feeding() -> int:
	return _fed.size()


## Whether it can still keep the spell [param _id] going: not if it is a
## charge that has been spent.
func holds(_id: int) -> bool:
	return refill > 0.0 or level > 0.0


## Takes all there is in it, for the spell [param _id], and returns how
## much that was. [param _kin] is the trigger that spell was set off by, if
## any; a gem makes nothing of either.
func draw(_id: int, _kin := 0) -> float:
	var had := level
	level = 0.0
	return had


## Takes back mana that was drawn and not used.
func put(mana: float) -> void:
	level = minf(limit, level + mana)


## Empties it and ends every spell it is keeping going.
func snuff() -> void:
	snuffed += 1
	level = 0.0


## How full it is, 0 to 1.
func fullness() -> float:
	return clampf(level / limit, 0.0, 1.0) if limit > 0.0 else 0.0
