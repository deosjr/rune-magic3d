extends Node
## The beat of the world's magic: one to every physics frame.
##
## Spells do not pay for what they do one by one. Whatever any of them comes
## to shove, light or take between one beat and the next is kept here, and
## on the beat all of it is paid for together: every reserve shares what it
## has over all that draws on it in that beat, whichever spells those acts
## belong to. Then the spells that were waiting for the beat go on. So a
## spell's acts come about on the beat after it made them, and one made by
## a spell that was cast a beat ago shares with one made by a spell that
## has been going for an hour.
##
## There is one of these, under the root, made the first time a spell needs
## it. It runs before everything else in a frame, so what spells do on a
## beat is done before anything moves or fills in that frame.
##
## The rooms built before the castle do not use it: see
## [member Spell.paced_by_runes].

const Spell := preload("res://magic/spell.gd")

## The beat: what was made since the last one has been paid for.
signal beat

var beats := 0  ## How many there have been.
var owed: Array[Array] = []  ## What spells have come to do since the last beat, in the order they did: the cast, the effect and the thing of each.


func _ready() -> void:
	process_physics_priority = -1000


func _physics_process(_delta: float) -> void:
	beats += 1
	if not owed.is_empty():
		var due := owed
		owed = []
		Spell.pay(due)
	beat.emit()
