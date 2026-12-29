class_name CoreHall
extends Node
## Z3L6: the hall round the Phaseworks Core, so the level shows the Core indoors as the intro and ending films do. From
## outside it is a stone hall with a snowed glass dome; when the explorer steps in, the roof and the front walls go and
## the inside shows, as in Finn's Workshop. Its plan is HALL in core_layout.gd and its art is
## tools/art/pixel_v1/build_zone3_corehall.lua. The walls are blockers of core_works.gd. This node only shows; nothing
## about it is saved.

const LAYOUT = preload("res://Scripts/World/Zone3/PhaseworksCore/core_layout.gd")
const PROP = preload("res://Scripts/World/Art/sheet_prop.gd")
const SHEET = preload("res://Scripts/World/Art/prop_sheet.gd")

const ART := "res://assets/pixel_v1/zone_3/hall_"

## The slanting walls are cut into strips this wide, each sorted by its own foot, so the explorer passes in front of
## them and behind them rightly.
const STRIP := 10

## Each picture is two sheets, left and right of the hall's middle.
const HALVES := ["w", "e"]
var works: Node
var inside := false
var running := false
var _roof: Array[Node2D] = []
var _back: Array[Node2D] = []
var door: Node2D
var _outer: Array[Node2D] = [] # shown from outside
var _inner: Array[Node2D] = [] # shown from inside
var _front: Array[Sprite2D] = []

func install(owner_works: Node) -> void:
	works = owner_works
	name = "CoreHall"
	var top: float = -LAYOUT.HALL.back
	_part("floor", "idle", -1, top)
	_back = _part("back", "dark", 0, top)
	_roof = _part("roof", "dark", 2, 0.0)
	for half: String in HALVES:
		_outer.append(works.anchors["hall_roof_" + half])
	var front := {}
	var rim := {}
	for half: String in HALVES:
		front[half] = SHEET.read(ART + "front_" + half)
		rim[half] = SHEET.read(ART + "rim_" + half)
	var side := int(LAYOUT.HALL.side)
	var face := int(LAYOUT.HALL.face)
	var x := -side
	while x < side:
		# The front itself runs straight across the screen: one piece for each half of the picture.
		var wide := face if x == -face or x == 0 else STRIP
		var half := "w" if x < 0 else "e"
		var foot := LAYOUT.hall_front_y(x + wide * 0.5)
		_front.append(_strip("front", front[half], x, wide, foot, _outer))
		_strip("rim", rim[half], x, wide, foot, _inner)
		x += wide
	door = PROP.attach(
		works.world.prop_art,
		works._anchor("hall_door", LAYOUT.D + Vector2(0, LAYOUT.HALL.front), works.ground),
		ART + "door",
		"closed"
	)
	_outer.append(works.anchors.hall_door)
	inside = _is_inside()
	_apply()

func _part(id: String, state: String, layer: int, up: float) -> Array[Node2D]:
	var result: Array[Node2D] = []
	for half: String in HALVES:
		result.append(
			PROP.attach(
				works.world.prop_art,
				works._anchor("hall_%s_%s" % [id, half], LAYOUT.D, works.ground, layer, up),
				ART + id + "_" + half,
				state
			)
		)
	return result

## One upright strip of a wall's picture, x and wide in units from the hall's middle, standing at foot.
func _strip(id: String, sheet: RefCounted, x: int, wide: int, foot: float, list: Array[Node2D]) -> Sprite2D:
	var anchor: Node2D = works._anchor(
		"hall_%s_%d" % [id, x + int(LAYOUT.HALL.side)],
		LAYOUT.D,
		works.ground,
		0,
		0.5 - foot
	)
	var sprite := Sprite2D.new()
	sprite.name = "Artwork"
	sprite.texture = sheet.texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.centered = false
	sprite.region_enabled = true
	sprite.set_meta("sheet", sheet)
	sprite.set_meta("strip", Rect2(sheet.pivot.x + x, 0, wide, sheet.cell.y))
	sprite.position = Vector2(x, -sheet.pivot.y)
	_cut(sprite, 0)
	anchor.visuals.add_child(sprite)
	list.append(anchor)
	return sprite

func _cut(sprite: Sprite2D, index: int) -> void:
	var frame: Rect2 = sprite.get_meta("sheet").rects[index]
	var strip: Rect2 = sprite.get_meta("strip")
	sprite.region_rect = Rect2(frame.position + strip.position, strip.size)

## The Core runs: the pipe flows, the lamps and the windows are lit and the dome glows.
func show_running(value: bool, instant: bool) -> void:
	if value == running and not instant:
		return
	running = value
	for part in _back:
		part.set_state("running" if value else "dark")
	for part in _roof:
		part.set_state("lit" if value else "dark")
	for sprite in _front:
		_cut(sprite, 1 if value else 0)

func _is_inside() -> bool:
	var player: Node2D = works.world.get("player")
	return is_instance_valid(player) and absf(float(player.get("_floor_height")) - works.ground) < 30.0 \
			and LAYOUT.inside_hall(player.position, 2.0 if inside else 0.0)

func _apply() -> void:
	for node in _outer:
		node.visible = not inside
	for node in _inner:
		node.visible = inside
	# The words over the Core are drawn above everything, so they would show through the roof.
	for id: String in works.labels:
		works.labels[id].visible = inside

func _process(_delta: float) -> void:
	if works == null or not is_instance_valid(works.world):
		return
	var now := _is_inside()
	if now != inside:
		inside = now
		_apply()
	if inside:
		return
	var player: Node2D = works.world.get("player")
	if not is_instance_valid(player):
		return
	var away: Vector2 = player.position - LAYOUT.D - Vector2(0, LAYOUT.HALL.front)
	door.set_state("open" if absf(away.x) < 46.0 and away.y > -4.0 and away.y < 56.0 else "closed")
