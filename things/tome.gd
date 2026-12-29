extends StaticBody3D
## The tome in the reception hall: how to play, for whoever wants to read
## it. It lies open on a lectern. Reading it (a click, like reading an
## inscription) copies notes into your spellbook, written as if in a hurry,
## and opens the book there. Nothing makes you read it, and without a
## spellbook there is nothing to copy it into.
##
## The notes name runes; they do not put them in the book. A rune is yours
## once you write its name there, as with any name you learn.
##
## Its front is local +Z: you read it from that side.

const Things := preload("res://magic/things.gd")
const Runes := preload("res://magic/runes.gd")
const Flat := preload("res://tower/flat.gd")

const WOOD := Color(0.2, 0.12, 0.07)
const LEATHER := Color(0.16, 0.2, 0.34)
const PAGES := Color(0.9, 0.86, 0.72)

var pages: Array = []  ## For a tome that is not the one in the reception hall: its pages, each written as NOTES is.

var _page := 0  ## Which page is read next.

## What is copied out of it: each a rune (or &"") and a line of text. The
## tome is only part of a book: what tap does was on a page that is gone.
const NOTES: Array = [
	[&"", "Copied in haste from the tome in the hall. Half its pages are gone."],
	[&"", "Magic is said in runes, one after another: a spell is a line of them. A rune is mine to use once its name is written in the box at the top of this book."],
	[Runes.THIS, "this. Whatever my ring hand points at."],
	[Runes.THAT, "the same, for my other hand. With one hand fixed on a thing, the other is free to point elsewhere."],
	[Runes.PUSH, "shove. Takes a thing and shoves it away from me: SHU BEH."],
	[Runes.CAST, "cast. Takes a spell that is written somewhere and sets it off: ZU BEH, at an inscription."],
	[Runes.TAP, "takes a thing, and then (the page is torn off here)"],
	[&"", "A spell is as strong as the rings on the fingers I hold out. With no ring it does nothing."],
]


func _ready() -> void:
	add_to_group(Things.GROUP)
	# A post, a sloping desk, and the book open on it.
	_add_box(Vector3(0.16, 1.0, 0.16), Vector3(0.0, 0.5, 0.0), 0.0, WOOD)
	_add_box(Vector3(0.5, 0.06, 0.5), Vector3(0.0, 0.03, 0.0), 0.0, WOOD)
	var slope := deg_to_rad(28.0)
	_add_box(Vector3(0.8, 0.05, 0.6), Vector3(0.0, 1.05, 0.0), slope, WOOD)
	_add_box(Vector3(0.7, 0.05, 0.5), Vector3(0.0, 1.1, 0.02), slope, LEATHER)
	for side: float in [-1.0, 1.0]:
		_add_box(Vector3(0.32, 0.05, 0.46), Vector3(side * 0.17, 1.13, 0.035), slope, PAGES)

	var shape := BoxShape3D.new()
	shape.size = Vector3(0.8, 1.45, 0.6)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position.y = shape.size.y / 2.0
	add_child(collider)


## Whoever reads it copies its notes into their spellbook, if they have one.
## A tome of several pages gives the next page each time it is read, and
## after the last the first again.
func read_by(reader: Node3D) -> void:
	var book: Variant = reader.get("slate")
	if book == null:
		return
	if pages.is_empty():
		book.take_notes(NOTES)
	elif book.take_notes(pages[_page]):
		_page = (_page + 1) % pages.size()


func magic_center() -> Vector3:
	return to_global(Vector3(0.0, 1.1, 0.0))


func _add_box(size: Vector3, at: Vector3, slope: float, color: Color) -> void:
	var box := BoxMesh.new()
	box.size = size
	var material := Flat.new()
	material.albedo_color = color
	var mesh := MeshInstance3D.new()
	mesh.mesh = box
	mesh.material_override = material
	mesh.position = at
	mesh.rotation.x = slope
	add_child(mesh)
