extends RefCounted
## The rune vocabulary of the Lisp magic system.
##
## Each rune has a name (the word the player types to add it to their
## spellbook), an arity (how many runes it consumes after itself), a cost
## (mana paid when it is evaluated, not when it is written) and a glyph. The
## ids below are only used in code; the player never sees them. Glyphs
## are strokes on a unit square with y pointing down, so the same data draws
## the rune on the 2D slate and on objects in the world.
##
## Verbs carry an open bracket on their right side: one per argument they are
## hungry for. Nouns have none.

const THIS := &"this"
const CASTER := &"caster"
const ORIGIN := &"origin"
const PUSH := &"push"
const PULL := &"pull"

## Order in which the slate offers them.
const ALL: Array[StringName] = [PUSH, PULL, THIS, CASTER, ORIGIN]

const DEFS := {
	THIS: {
		"name": "BEH",
		"arity": 0,
		"cost": 1,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.88, 0.5), Vector2(0.5, 0.88),
					Vector2(0.12, 0.5), Vector2(0.5, 0.12)],
			[Vector2(0.5, 0.4), Vector2(0.5, 0.6)],
		],
	},
	# Caster and origin are mirror images: they behave the same until a spell
	# is cast from something other than yourself.
	CASTER: {
		"name": "EM",
		"arity": 0,
		"cost": 1,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.5, 0.88)],
			[Vector2(0.2, 0.12), Vector2(0.5, 0.48), Vector2(0.8, 0.12)],
		],
	},
	ORIGIN: {
		"name": "MU",
		"arity": 0,
		"cost": 1,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.5, 0.88)],
			[Vector2(0.2, 0.88), Vector2(0.5, 0.52), Vector2(0.8, 0.88)],
		],
	},
	PUSH: {
		"name": "SHU",
		"arity": 1,
		"cost": 1,
		"strokes": [
			[Vector2(0.12, 0.25), Vector2(0.4, 0.5), Vector2(0.12, 0.75)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	PULL: {
		"name": "LU",
		"arity": 1,
		"cost": 1,
		"strokes": [
			[Vector2(0.4, 0.25), Vector2(0.12, 0.5), Vector2(0.4, 0.75)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
}

## Outline drawn for an empty socket.
const SOCKET_STROKES := [
	[Vector2(0.04, 0.04), Vector2(0.96, 0.04), Vector2(0.96, 0.96),
			Vector2(0.04, 0.96), Vector2(0.04, 0.04)],
]


static func name_of(rune: StringName) -> String:
	return DEFS[rune]["name"]


## The rune called [param word], ignoring case and surrounding spaces, or &""
## if no rune has that name.
static func named(word: String) -> StringName:
	var wanted := word.strip_edges().to_upper()
	for rune: StringName in DEFS:
		if name_of(rune).to_upper() == wanted:
			return rune
	return &""


static func arity(rune: StringName) -> int:
	return DEFS[rune]["arity"]


static func cost(rune: StringName) -> int:
	return DEFS[rune]["cost"]


static func strokes(rune: StringName) -> Array:
	return DEFS[rune]["strokes"]
