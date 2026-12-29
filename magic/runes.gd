extends RefCounted
## The rune vocabulary of the Lisp magic system.
##
## Each rune has a name (the word the player types), an arity (how many
## expressions it takes after itself) and a glyph. No rune costs anything
## to say or to evaluate: mana pays for what a spell does. The ids below are only
## used in code; the player never sees them. Glyphs are strokes on a unit
## square with y pointing down, so the same data draws the rune on the HUD
## and on objects in the world.
##
## Runes that take arguments carry an open bracket on their right side for
## each one. Nouns have none.
##
## A spell can also hold marks, which are not runes. A mark stands for one
## particular thing, fixed when the spell was written; in a row of runes it
## is an id that starts with "@" and carries the thing's instance id. A mark
## can also stand for several particular things, or for none: it then
## carries all their ids. There are no names of the writer's own: the one
## value a spell holds, it holds with let.
##
## A captured way is the second thing a spell can hold that is no rune: how
## something was moving, as a turn and a speed measured against "straight
## away from the origin". It is an id that starts with "^" and carries the
## numbers, and it is drawn as an arrow: up for straight away, sideways for
## across, longer for faster.
##
## A kept direction is the third: where a shove was told to go, with the
## places it was measured from fixed as they were. It is an id that starts
## with "~" and carries what kind it is and those places.
##
## A kept place is the fourth: a spot that stays where it is, whatever
## becomes of the thing it was taken from. It is an id that starts with "*"
## and carries where it is.

const THIS := &"this"
const THAT := &"that"
const CASTER := &"caster"
const ORIGIN := &"origin"
const PUSH := &"push"
const NEGATE := &"negate"
const CAST := &"cast"
const QUOTE := &"quote"
const INSCRIBE := &"inscribe"
const UNQUOTE := &"unquote"
const BEGIN := &"begin"
const END := &"end"
const LET := &"let"
const WAY := &"way"
const STOP := &"stop"
const WHEN := &"when"
const EVERY := &"every"  ## The rune the player calls ALL; ALL below is the list of runes.
const TAP := &"tap"
const GLOW := &"glow"
const FROM := &"from"
const TO := &"to"
const ROT := &"rot"
const ALONG := &"along"
const EARTH := &"earth"
const PLACE := &"place"
const LIT := &"lit"
const MOVING := &"moving"
const NEAR := &"near"
const BUT := &"but"
const OR := &"or"
const TAKE := &"take"
const EACH := &"each"
const BIND := &"bind"

const ALL: Array[StringName] = [PUSH, NEGATE, THIS, CASTER, ORIGIN, CAST, QUOTE, INSCRIBE,
		UNQUOTE, BEGIN, END, LET, WAY, STOP, WHEN, EVERY, THAT, TAP, GLOW, FROM, TO, ROT, ALONG,
		EARTH, PLACE, LIT, MOVING, NEAR, BUT, OR, TAKE, EACH, BIND]

const MARK_PREFIX := "@"
const WAY_PREFIX := "^"
const HEADING_PREFIX := "~"
const SPOT_PREFIX := "*"

const DEFS := {
	THIS: {
		"name": "BEH",
		"arity": 0,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.88, 0.5), Vector2(0.5, 0.88),
					Vector2(0.12, 0.5), Vector2(0.5, 0.12)],
			[Vector2(0.5, 0.4), Vector2(0.5, 0.6)],
		],
	},
	# That is this for the other hand: whatever the origin indicates with
	# its second indicator, if it has one. A statue has one, so on a statue
	# that is nothing. Its name is a placeholder until the user invents a
	# word.
	THAT: {
		"name": "THAT",
		"arity": 0,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.88, 0.5), Vector2(0.5, 0.88),
					Vector2(0.12, 0.5), Vector2(0.5, 0.12)],
			[Vector2(0.4, 0.5), Vector2(0.6, 0.5)],
		],
	},
	# Caster and origin are mirror images: they behave the same until a spell
	# is cast from something other than yourself.
	CASTER: {
		"name": "EM",
		"arity": 0,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.5, 0.88)],
			[Vector2(0.2, 0.12), Vector2(0.5, 0.48), Vector2(0.8, 0.12)],
		],
	},
	ORIGIN: {
		"name": "MU",
		"arity": 0,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.5, 0.88)],
			[Vector2(0.2, 0.88), Vector2(0.5, 0.52), Vector2(0.8, 0.88)],
		],
	},
	PUSH: {
		"name": "SHU",
		"arity": 1,
		"strokes": [
			[Vector2(0.12, 0.25), Vector2(0.4, 0.5), Vector2(0.12, 0.75)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Negate takes a shove and reverses it: a pull is a negated push.
	NEGATE: {
		"name": "NU",
		"arity": 1,
		"strokes": [
			[Vector2(0.08, 0.5), Vector2(0.42, 0.5)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Cast is eval: it runs the spell it is given.
	CAST: {
		"name": "ZU",
		"arity": 1,
		"strokes": [
			[Vector2(0.1, 0.78), Vector2(0.26, 0.22), Vector2(0.42, 0.78)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Quote holds the expression after it back from being evaluated, except
	# for what is unquoted inside it. It is Lisp's quasiquote.
	QUOTE: {
		"name": "KU",
		"arity": 1,
		"strokes": [
			[Vector2(0.1, 0.32), Vector2(0.42, 0.32), Vector2(0.42, 0.68),
					Vector2(0.1, 0.68), Vector2(0.1, 0.32)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Inscribe writes a spell on a thing: first the thing, then the spell,
	# or an inscription to copy what is written in it.
	INSCRIBE: {
		"name": "RIT",
		"arity": 2,
		"strokes": [
			[Vector2(0.06, 0.78), Vector2(0.4, 0.78)],
			[Vector2(0.23, 0.78), Vector2(0.23, 0.22)],
			[Vector2(0.68, 0.15), Vector2(0.52, 0.15), Vector2(0.52, 0.85), Vector2(0.68, 0.85)],
			[Vector2(0.94, 0.15), Vector2(0.78, 0.15), Vector2(0.78, 0.85), Vector2(0.94, 0.85)],
		],
	},
	# Unquote, inside a quote, is evaluated when the quote is: a thing is
	# left there as a mark, a spell is spliced in. UNK is the user's own
	# placeholder name.
	UNQUOTE: {
		"name": "UNK",
		"arity": 1,
		"strokes": [
			[Vector2(0.26, 0.26), Vector2(0.43, 0.5), Vector2(0.26, 0.74),
					Vector2(0.09, 0.5), Vector2(0.26, 0.26)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Begin runs the clauses after it in order, up to the end rune. Its
	# name, and those of end and let, are placeholders until the user
	# invents words.
	BEGIN: {
		"name": "BEGIN",
		"arity": 0,
		"strokes": [
			[Vector2(0.68, 0.12), Vector2(0.3, 0.5), Vector2(0.68, 0.88)],
		],
	},
	END: {
		"name": "END",
		"arity": 0,
		"strokes": [
			[Vector2(0.32, 0.12), Vector2(0.7, 0.5), Vector2(0.32, 0.88)],
		],
	},
	# Way is how a thing is moving, as seen from the origin: which way next
	# to straight away, and how fast. A shove can be given one. Its name is
	# a placeholder until the user invents a word.
	WAY: {
		"name": "WAY",
		"arity": 1,
		"strokes": [
			[Vector2(0.08, 0.78), Vector2(0.4, 0.26)],
			[Vector2(0.2, 0.26), Vector2(0.4, 0.26), Vector2(0.4, 0.5)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# When holds the expression after it, as quote does, and leaves a
	# trigger on the origin: the expression is carried out each time
	# something new comes to be what the origin indicates. Its name is a
	# placeholder until the user invents a word.
	WHEN: {
		"name": "WHEN",
		"arity": 1,
		"strokes": [
			[Vector2(0.08, 0.3), Vector2(0.25, 0.72), Vector2(0.42, 0.3)],
			[Vector2(0.25, 0.72), Vector2(0.25, 0.86)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Stop snuffs a thing's reserve: it is emptied and every spell it was
	# feeding ends. Its name is a placeholder until the user invents a word.
	STOP: {
		"name": "STOP",
		"arity": 1,
		"strokes": [
			[Vector2(0.08, 0.28), Vector2(0.42, 0.72)],
			[Vector2(0.42, 0.28), Vector2(0.08, 0.72)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Let holds one value for a cast: the first let a cast carries out
	# takes what follows it and is that, and every let it carries out
	# after is that same value and takes nothing. In a quote it is only a
	# rune until the quote is cast. Its name is a placeholder until the
	# user invents a word.
	LET: {
		"name": "LET",
		"arity": 1,
		"strokes": [
			[Vector2(0.08, 0.38), Vector2(0.42, 0.38)],
			[Vector2(0.08, 0.62), Vector2(0.42, 0.62)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},

	# All is everything of the kind of the thing it is given that the origin
	# can see, nearest first. Its name is a placeholder until the user
	# invents a word.
	EVERY: {
		"name": "ALL",
		"arity": 1,
		"strokes": [
			[Vector2(0.26, 0.14), Vector2(0.42, 0.3), Vector2(0.26, 0.46), Vector2(0.1, 0.3),
					Vector2(0.26, 0.14)],
			[Vector2(0.26, 0.54), Vector2(0.42, 0.7), Vector2(0.26, 0.86), Vector2(0.1, 0.7),
					Vector2(0.26, 0.54)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Tap takes things and then an expression: while that is evaluated, the
	# reserves of those things pay for its acts too. TAP is the word the
	# user wrote for it. Its glyph is a gem with a drop running out of it.
	TAP: {
		"name": "TAP",
		"arity": 2,
		"strokes": [
			[Vector2(0.24, 0.12), Vector2(0.42, 0.34), Vector2(0.24, 0.56), Vector2(0.06, 0.34),
					Vector2(0.24, 0.12)],
			[Vector2(0.24, 0.56), Vector2(0.24, 0.88)],
			[Vector2(0.68, 0.15), Vector2(0.52, 0.15), Vector2(0.52, 0.85), Vector2(0.68, 0.85)],
			[Vector2(0.94, 0.15), Vector2(0.78, 0.15), Vector2(0.78, 0.85), Vector2(0.94, 0.85)],
		],
	},
	# Glow gives a thing light, as much as the mana it is offered. Its name
	# is a placeholder until the user invents a word. Its glyph is a flame.
	GLOW: {
		"name": "GLOW",
		"arity": 1,
		"strokes": [
			[Vector2(0.26, 0.1), Vector2(0.44, 0.5), Vector2(0.4, 0.78), Vector2(0.26, 0.9),
					Vector2(0.12, 0.78), Vector2(0.08, 0.5), Vector2(0.26, 0.1)],
			[Vector2(0.26, 0.5), Vector2(0.26, 0.78)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# From tells a shove where to go: away from a thing. Followed by to, it
	# is the line from the one thing to the other. Its name is a placeholder
	# until the user invents a word. Its glyph is an arrow leaving a point.
	FROM: {
		"name": "FROM",
		"arity": 1,
		"strokes": [
			[Vector2(0.12, 0.42), Vector2(0.2, 0.5), Vector2(0.12, 0.58), Vector2(0.04, 0.5), Vector2(0.12, 0.42)],
			[Vector2(0.2, 0.5), Vector2(0.46, 0.5)],
			[Vector2(0.36, 0.38), Vector2(0.46, 0.5), Vector2(0.36, 0.62)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# To tells a shove where to go: toward a thing. Its name is a
	# placeholder until the user invents a word. Its glyph is an arrow
	# arriving at a point.
	TO: {
		"name": "TO",
		"arity": 1,
		"strokes": [
			[Vector2(0.04, 0.5), Vector2(0.3, 0.5)],
			[Vector2(0.2, 0.38), Vector2(0.3, 0.5), Vector2(0.2, 0.62)],
			[Vector2(0.38, 0.42), Vector2(0.46, 0.5), Vector2(0.38, 0.58), Vector2(0.3, 0.5), Vector2(0.38, 0.42)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Rot tells a shove where to go: round. With one thing, round the line
	# of sight from the origin to that thing, clockwise as seen along it.
	# Followed by to, it is the arc from the one thing to the other as seen
	# from the origin. ROT is the word the user wrote for it. Its glyph is
	# an arrow going round.
	ROT: {
		"name": "ROT",
		"arity": 1,
		"strokes": [
			[Vector2(0.1, 0.62), Vector2(0.06, 0.44), Vector2(0.14, 0.28), Vector2(0.26, 0.24), Vector2(0.38, 0.3),
					Vector2(0.44, 0.46), Vector2(0.38, 0.64), Vector2(0.26, 0.72)],
			[Vector2(0.36, 0.78), Vector2(0.26, 0.72), Vector2(0.34, 0.62)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Along tells a shove where to go: the way a thing is going. Given
	# several things, the way they are going between them. Its name is a
	# placeholder until the user invents a word. Its glyph is one arrow
	# beside another.
	ALONG: {
		"name": "ALONG",
		"arity": 1,
		"strokes": [
			[Vector2(0.06, 0.34), Vector2(0.44, 0.34)],
			[Vector2(0.34, 0.22), Vector2(0.44, 0.34), Vector2(0.34, 0.46)],
			[Vector2(0.06, 0.68), Vector2(0.3, 0.68)],
			[Vector2(0.22, 0.58), Vector2(0.3, 0.68), Vector2(0.22, 0.78)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},

	# Earth is the ground under everything, as a thing: from it is straight
	# up, to it is straight down, and round the line of sight to it is
	# level. It is far too heavy for a shove to show. Its name, and those
	# of the nine runes after it, are placeholders until the user invents
	# words. Its glyph is a staff standing on the ground.
	EARTH: {
		"name": "EARTH",
		"arity": 0,
		"strokes": [
			[Vector2(0.5, 0.12), Vector2(0.5, 0.5)],
			[Vector2(0.14, 0.5), Vector2(0.86, 0.5)],
			[Vector2(0.27, 0.68), Vector2(0.73, 0.68)],
			[Vector2(0.4, 0.86), Vector2(0.6, 0.86)],
		],
	},
	# Place is where a thing is, as a spot: the middle of several. It is
	# measured when it is evaluated, and unquoted into a spell it stays
	# put from then on. Its glyph is a stake in the ground.
	PLACE: {
		"name": "PLACE",
		"arity": 1,
		"strokes": [
			[Vector2(0.1, 0.18), Vector2(0.42, 0.18), Vector2(0.26, 0.58), Vector2(0.1, 0.18)],
			[Vector2(0.26, 0.58), Vector2(0.26, 0.84)],
			[Vector2(0.12, 0.84), Vector2(0.4, 0.84)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Lit is a sieve: of the things it is given, those that are giving
	# light. Its glyph is a point with rays.
	LIT: {
		"name": "LIT",
		"arity": 1,
		"strokes": [
			[Vector2(0.26, 0.40), Vector2(0.36, 0.50), Vector2(0.26, 0.60), Vector2(0.16, 0.50), Vector2(0.26, 0.40)],
			[Vector2(0.26, 0.14), Vector2(0.26, 0.3)],
			[Vector2(0.26, 0.7), Vector2(0.26, 0.86)],
			[Vector2(0.06, 0.3), Vector2(0.14, 0.38)],
			[Vector2(0.46, 0.3), Vector2(0.38, 0.38)],
			[Vector2(0.06, 0.7), Vector2(0.14, 0.62)],
			[Vector2(0.46, 0.7), Vector2(0.38, 0.62)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Moving is a sieve: of the things it is given, those that are going
	# somewhere. Its glyph is a point with a wake.
	MOVING: {
		"name": "MOVING",
		"arity": 1,
		"strokes": [
			[Vector2(0.33, 0.38), Vector2(0.45, 0.50), Vector2(0.33, 0.62), Vector2(0.21, 0.50), Vector2(0.33, 0.38)],
			[Vector2(0.04, 0.38), Vector2(0.18, 0.38)],
			[Vector2(0.04, 0.62), Vector2(0.18, 0.62)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Near takes things and then a thing or a place: the one of the first
	# that is nearest to the second, never the second itself. Its glyph is
	# a point closed in on.
	NEAR: {
		"name": "NEAR",
		"arity": 2,
		"strokes": [
			[Vector2(0.24, 0.43), Vector2(0.31, 0.50), Vector2(0.24, 0.57), Vector2(0.17, 0.50), Vector2(0.24, 0.43)],
			[Vector2(0.08, 0.16), Vector2(0.24, 0.34), Vector2(0.4, 0.16)],
			[Vector2(0.08, 0.84), Vector2(0.24, 0.66), Vector2(0.4, 0.84)],
			[Vector2(0.68, 0.15), Vector2(0.52, 0.15), Vector2(0.52, 0.85), Vector2(0.68, 0.85)],
			[Vector2(0.94, 0.15), Vector2(0.78, 0.15), Vector2(0.78, 0.85), Vector2(0.94, 0.85)],
		],
	},
	# But takes things and then more things: the first without any of the
	# second. Its glyph is a point struck through.
	BUT: {
		"name": "BUT",
		"arity": 2,
		"strokes": [
			[Vector2(0.24, 0.34), Vector2(0.40, 0.50), Vector2(0.24, 0.66), Vector2(0.08, 0.50), Vector2(0.24, 0.34)],
			[Vector2(0.06, 0.82), Vector2(0.42, 0.18)],
			[Vector2(0.68, 0.15), Vector2(0.52, 0.15), Vector2(0.52, 0.85), Vector2(0.68, 0.85)],
			[Vector2(0.94, 0.15), Vector2(0.78, 0.15), Vector2(0.78, 0.85), Vector2(0.94, 0.85)],
		],
	},
	# Or takes two expressions: it is the first if that stands for
	# something, and only otherwise the second, which is then all that is
	# evaluated of the two. Its glyph is a fork.
	OR: {
		"name": "OR",
		"arity": 2,
		"strokes": [
			[Vector2(0.06, 0.5), Vector2(0.2, 0.5)],
			[Vector2(0.42, 0.22), Vector2(0.2, 0.5), Vector2(0.42, 0.78)],
			[Vector2(0.68, 0.15), Vector2(0.52, 0.15), Vector2(0.52, 0.85), Vector2(0.68, 0.85)],
			[Vector2(0.94, 0.15), Vector2(0.78, 0.15), Vector2(0.78, 0.85), Vector2(0.94, 0.85)],
		],
	},
	# Take draws out of a thing the motion it has, and its light, at the
	# cost of as much mana as it takes. Its glyph is a shove turned round.
	TAKE: {
		"name": "TAKE",
		"arity": 1,
		"strokes": [
			[Vector2(0.4, 0.25), Vector2(0.12, 0.5), Vector2(0.4, 0.75)],
			[Vector2(0.88, 0.15), Vector2(0.62, 0.15), Vector2(0.62, 0.85), Vector2(0.88, 0.85)],
		],
	},
	# Each takes things and then a spell, and casts the spell once for
	# every one of them, nearest first, with that one as this. Its glyph
	# is a point and the next one down.
	EACH: {
		"name": "EACH",
		"arity": 2,
		"strokes": [
			[Vector2(0.24, 0.16), Vector2(0.38, 0.30), Vector2(0.24, 0.44), Vector2(0.10, 0.30), Vector2(0.24, 0.16)],
			[Vector2(0.12, 0.62), Vector2(0.24, 0.82), Vector2(0.36, 0.62)],
			[Vector2(0.68, 0.15), Vector2(0.52, 0.15), Vector2(0.52, 0.85), Vector2(0.68, 0.85)],
			[Vector2(0.94, 0.15), Vector2(0.78, 0.15), Vector2(0.78, 0.85), Vector2(0.94, 0.85)],
		],
	},
	# Bind takes things and then more things, and ties them all together:
	# they move as one for as long as the reserve in use keeps the bond.
	# Its glyph is two points tied.
	BIND: {
		"name": "BIND",
		"arity": 2,
		"strokes": [
			[Vector2(0.24, 0.12), Vector2(0.34, 0.22), Vector2(0.24, 0.32), Vector2(0.14, 0.22), Vector2(0.24, 0.12)],
			[Vector2(0.24, 0.68), Vector2(0.34, 0.78), Vector2(0.24, 0.88), Vector2(0.14, 0.78), Vector2(0.24, 0.68)],
			[Vector2(0.24, 0.32), Vector2(0.24, 0.68)],
			[Vector2(0.68, 0.15), Vector2(0.52, 0.15), Vector2(0.52, 0.85), Vector2(0.68, 0.85)],
			[Vector2(0.94, 0.15), Vector2(0.78, 0.15), Vector2(0.78, 0.85), Vector2(0.94, 0.85)],
		],
	},
}

## Drawn for a kept place: a stake in the ground.
const SPOT_STROKES := [
	[Vector2(0.24, 0.12), Vector2(0.76, 0.12), Vector2(0.5, 0.6), Vector2(0.24, 0.12)],
	[Vector2(0.5, 0.6), Vector2(0.5, 0.86)],
	[Vector2(0.28, 0.86), Vector2(0.72, 0.86)],
]

## Drawn for a kept direction, by its kind: away from a place, toward one,
## along a line, round a line of sight, along an arc.
const HEADING_STROKES := {
	"f": [
		[Vector2(0.2, 0.4), Vector2(0.3, 0.5), Vector2(0.2, 0.6), Vector2(0.1, 0.5), Vector2(0.2, 0.4)],
		[Vector2(0.3, 0.5), Vector2(0.88, 0.5)],
		[Vector2(0.72, 0.34), Vector2(0.88, 0.5), Vector2(0.72, 0.66)],
	],
	"t": [
		[Vector2(0.12, 0.5), Vector2(0.68, 0.5)],
		[Vector2(0.52, 0.34), Vector2(0.68, 0.5), Vector2(0.52, 0.66)],
		[Vector2(0.78, 0.4), Vector2(0.88, 0.5), Vector2(0.78, 0.6), Vector2(0.68, 0.5), Vector2(0.78, 0.4)],
	],
	"l": [
		[Vector2(0.2, 0.4), Vector2(0.3, 0.5), Vector2(0.2, 0.6), Vector2(0.1, 0.5), Vector2(0.2, 0.4)],
		[Vector2(0.3, 0.5), Vector2(0.7, 0.5)],
		[Vector2(0.56, 0.36), Vector2(0.7, 0.5), Vector2(0.56, 0.64)],
		[Vector2(0.8, 0.4), Vector2(0.9, 0.5), Vector2(0.8, 0.6), Vector2(0.7, 0.5), Vector2(0.8, 0.4)],
	],
	"r": [
		[Vector2(0.2, 0.68), Vector2(0.12, 0.44), Vector2(0.26, 0.2), Vector2(0.5, 0.12), Vector2(0.74, 0.2),
				Vector2(0.88, 0.44), Vector2(0.8, 0.7), Vector2(0.56, 0.86)],
		[Vector2(0.72, 0.92), Vector2(0.56, 0.86), Vector2(0.66, 0.72)],
		[Vector2(0.5, 0.42), Vector2(0.58, 0.5), Vector2(0.5, 0.58), Vector2(0.42, 0.5), Vector2(0.5, 0.42)],
	],
	"a": [
		[Vector2(0.18, 0.74), Vector2(0.26, 0.44), Vector2(0.5, 0.26), Vector2(0.74, 0.44), Vector2(0.8, 0.66)],
		[Vector2(0.66, 0.58), Vector2(0.8, 0.66), Vector2(0.88, 0.5)],
		[Vector2(0.18, 0.74), Vector2(0.26, 0.82), Vector2(0.18, 0.9), Vector2(0.1, 0.82), Vector2(0.18, 0.74)],
		[Vector2(0.8, 0.74), Vector2(0.88, 0.82), Vector2(0.8, 0.9), Vector2(0.72, 0.82), Vector2(0.8, 0.74)],
	],
}

## Drawn for a mark: a ring around a point.
const MARK_STROKES := [
	[Vector2(0.5, 0.1), Vector2(0.78, 0.22), Vector2(0.9, 0.5), Vector2(0.78, 0.78),
			Vector2(0.5, 0.9), Vector2(0.22, 0.78), Vector2(0.1, 0.5), Vector2(0.22, 0.22),
			Vector2(0.5, 0.1)],
	[Vector2(0.5, 0.38), Vector2(0.62, 0.5), Vector2(0.5, 0.62), Vector2(0.38, 0.5),
			Vector2(0.5, 0.38)],
]

## Drawn for a mark that stands for several things, or for none: two rings.
const SET_MARK_STROKES := [
	[Vector2(0.36, 0.14), Vector2(0.56, 0.24), Vector2(0.64, 0.5), Vector2(0.56, 0.76),
			Vector2(0.36, 0.86), Vector2(0.16, 0.76), Vector2(0.08, 0.5), Vector2(0.16, 0.24),
			Vector2(0.36, 0.14)],
	[Vector2(0.64, 0.14), Vector2(0.84, 0.24), Vector2(0.92, 0.5), Vector2(0.84, 0.76),
			Vector2(0.64, 0.86), Vector2(0.44, 0.76), Vector2(0.36, 0.5), Vector2(0.44, 0.24),
			Vector2(0.64, 0.14)],
]

## Outline drawn for an empty socket.
const SOCKET_STROKES := [
	[Vector2(0.04, 0.04), Vector2(0.96, 0.04), Vector2(0.96, 0.96),
			Vector2(0.04, 0.96), Vector2(0.04, 0.04)],
]


## The mark that stands for [param thing] in a written spell.
static func mark(thing: Node3D) -> StringName:
	return StringName(MARK_PREFIX + str(thing.get_instance_id()))


static func is_mark(item: StringName) -> bool:
	return String(item).begins_with(MARK_PREFIX)


## Whether a mark was written for exactly one thing.
static func is_one(item: StringName) -> bool:
	return is_mark(item) and String(item).length() > MARK_PREFIX.length() and not "," in String(item)


## The mark that stands for these particular things, however many.
static func mark_all(things: Array[Node3D]) -> StringName:
	var ids := PackedStringArray()
	for thing in things:
		ids.append(str(thing.get_instance_id()))
	return StringName(MARK_PREFIX + ",".join(ids))


## The thing a mark stands for, the first if it stands for several; null if
## it is gone or this is no mark.
static func marked(item: StringName) -> Node3D:
	var all := marked_all(item)
	return all[0] if not all.is_empty() else null


## Everything a mark stands for that is still there, in the order written.
static func marked_all(item: StringName) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if is_mark(item):
		for id in String(item).substr(MARK_PREFIX.length()).split(",", false):
			var thing := instance_from_id(int(id))
			if is_instance_valid(thing) and thing is Node3D:
				found.append(thing)
	return found


## A captured way, for holding in a written spell: [param spin] turns
## "straight away" into the way it goes, [param speed] is how fast against
## an ordinary shove.
static func way_item(spin: Quaternion, speed: float) -> StringName:
	return StringName("%s%.4f,%.4f,%.4f,%.4f,%.3f"
			% [WAY_PREFIX, spin.x, spin.y, spin.z, spin.w, speed])


static func is_way(item: StringName) -> bool:
	return String(item).begins_with(WAY_PREFIX)


## The [spin, speed] a captured way holds.
static func way_of(item: StringName) -> Array:
	var numbers := String(item).substr(WAY_PREFIX.length()).split_floats(",")
	return [Quaternion(numbers[0], numbers[1], numbers[2], numbers[3]).normalized(), numbers[4]]


## A kept direction, for holding in a written spell. [param kind] is "f" for
## away from a place, "t" for toward one, "l" for along the line from one
## place to another, "r" for round the line of sight to a place and "a" for
## the arc from one place to another; [param places] are the one place or
## the two.
static func heading_item(kind: String, places: Array[Vector3]) -> StringName:
	var numbers := PackedStringArray()
	for place in places:
		numbers.append("%.3f,%.3f,%.3f" % [place.x, place.y, place.z])
	return StringName(HEADING_PREFIX + kind + ",".join(numbers))


static func is_heading(item: StringName) -> bool:
	return String(item).begins_with(HEADING_PREFIX)


## The [kind, places] a kept direction holds.
static func heading_of(item: StringName) -> Array:
	var text := String(item)
	var numbers := text.substr(HEADING_PREFIX.length() + 1).split_floats(",")
	var places: Array[Vector3] = []
	for i in range(0, numbers.size() - 2, 3):
		places.append(Vector3(numbers[i], numbers[i + 1], numbers[i + 2]))
	return [text.substr(HEADING_PREFIX.length(), 1), places]


## A kept place, for holding in a written spell.
static func spot_item(place: Vector3) -> StringName:
	return StringName("%s%.3f,%.3f,%.3f" % [SPOT_PREFIX, place.x, place.y, place.z])


static func is_spot(item: StringName) -> bool:
	return String(item).begins_with(SPOT_PREFIX)


## Where a kept place is.
static func spot_of(item: StringName) -> Vector3:
	var numbers := String(item).substr(SPOT_PREFIX.length()).split_floats(",")
	return Vector3(numbers[0], numbers[1], numbers[2])


## Whether an item in a spell is no rune: a mark, a captured way, a kept
## direction or a kept place.
static func is_held(item: StringName) -> bool:
	return is_mark(item) or is_way(item) or is_heading(item) or is_spot(item)


## The word of a rune; nothing for a mark, a captured way, a kept direction
## or a kept place.
static func name_of(rune: StringName) -> String:
	return "" if is_held(rune) else DEFS[rune]["name"]


## The rune called [param word], ignoring case and surrounding spaces, or &""
## if no rune has that name.
static func named(word: String) -> StringName:
	var wanted := word.strip_edges().to_upper()
	for rune: StringName in DEFS:
		if name_of(rune).to_upper() == wanted:
			return rune
	return &""


static func arity(rune: StringName) -> int:
	return 0 if is_held(rune) else DEFS[rune]["arity"]


static func strokes(rune: StringName) -> Array:
	if is_mark(rune):
		return MARK_STROKES if is_one(rune) else SET_MARK_STROKES
	if is_way(rune):
		return _arrow(rune)
	if is_heading(rune):
		return HEADING_STROKES[heading_of(rune)[0]]
	if is_spot(rune):
		return SPOT_STROKES
	return DEFS[rune]["strokes"]


## A glyph for a captured way: an arrow from a small ring. Up is straight
## away from the origin; it leans to the side it turns to, and is longer the
## faster it is.
static func _arrow(item: StringName) -> Array:
	var spin: Quaternion = way_of(item)[0]
	var speed: float = way_of(item)[1]
	var angle := spin.get_angle()
	var side := -1.0 if spin.get_axis().y >= 0.0 else 1.0  # counter-clockwise from above is left
	var along := Vector2(side * sin(angle), -cos(angle))
	var across := Vector2(-along.y, along.x)
	var reach := clampf(0.14 + 0.2 * speed, 0.2, 0.42)
	var tail := Vector2(0.5, 0.5) - along * reach
	var tip := Vector2(0.5, 0.5) + along * reach
	return [
		[tail, tip],
		[tip - along * 0.17 + across * 0.13, tip, tip - along * 0.17 - across * 0.13],
		[tail + across * 0.07, tail - along * 0.07, tail - across * 0.07, tail + along * 0.07,
				tail + across * 0.07],
	]
