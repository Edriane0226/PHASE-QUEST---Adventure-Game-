class_name SheetProp
extends "res://Scripts/World/Art/prop_actor.gd"
## A pixel prop without a catalog entry. Its owner names the sheet and the state.
static var _art: Dictionary = {}
var base := ""
var prop_state := ""

static func attach(owner_director: Node, anchor: Node2D, sheet_base: String, first_state: String) -> Node2D:
	var holder := Sprite2D.new()
	holder.name = "Artwork"
	holder.centered = false
	anchor.visuals.add_child(holder)
	var actor: Node2D = (load("res://Scripts/World/Art/sheet_prop.gd") as GDScript).new()
	actor.base = sheet_base
	actor.prop_state = first_state
	actor.bind(owner_director, holder)
	holder.add_child(actor)
	return actor

## Draws a sheet over a sprite that its provider keeps. Without the sheet the old picture stays.
static func cover(owner_director: Node, sprite: Sprite2D, sheet_base: String, first_state: String) -> Node2D:
	var actor: Node2D = (load("res://Scripts/World/Art/sheet_prop.gd") as GDScript).new()
	actor.base = sheet_base
	actor.prop_state = first_state
	actor.bind(owner_director, sprite)
	sprite.add_child(actor)
	return actor

func set_state(value: String) -> void:
	if prop_state == value:
		return
	prop_state = value
	_art_changed()

func wanted() -> Dictionary:
	if not _art.has(base):
		_art[base] = SHEET.read(base)
	return {"sheet": _art[base], "state": prop_state}
