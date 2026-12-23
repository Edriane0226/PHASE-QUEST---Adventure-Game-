extends Control
## First-use demonstration pop-up (plan D21, ADV-11): a looping pixel clip in a pixel frame, one plain line and a
## button that closes it at once. It only shows and reports; the world input decides when it opens, pauses the world
## and saves the record. Reduced Effects shows one still frame with the same line.
signal finished(id: String, action: String)
const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const SHEET := preload("res://Scripts/World/Art/prop_sheet.gd")
const DEMOS := preload("res://Scripts/Content/demonstrations.gd")
const SHEETS := "res://assets/pixel_v1/%s"
## Beam colours from the palette's meaning pairs. Each mode also has its own dash shape, never colour alone.
const BEAM := {"thermal":Color("d9741f"),"cryo":Color("6cc6cf"),"lens":Color("d6e489")}
const GROUND := Color("c2c5bb")
const SKY := Color("e9e7db")
const FRAME_DARK := Color("08183f") # PX-15: the interface outline (blue1)
const FRAME_LIGHT := Color("4f85c9") # PX-15: the lit edge (blue4)

var demo_id := ""
var clip: Dictionary = {}
var reduced := false
var replay := false
var time := 0.0
var _sheets: Dictionary = {}
var shade: ColorRect
var card: PanelContainer
var title: Label
var stage: Control
var words: Label
var primary: Button
var secondary: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# PX-15: smooth text (the project's nearest filter breaks text up under 1280x720); pixel pictures set nearest.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade = ColorRect.new(); shade.name = "Shade"; shade.color = Color(.02,.06,.17,.6); shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(shade); shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card = PanelContainer.new(); card.name = "Card"; card.add_theme_stylebox_override("panel",STYLE.paper()); add_child(card)
	card.theme = STYLE.theme_for()
	var column := VBoxContainer.new(); column.add_theme_constant_override("separation",10); card.add_child(column)
	title = Label.new(); title.name = "Title"; title.add_theme_font_size_override("font_size",22); title.add_theme_color_override("font_color",STYLE.AMBER); column.add_child(title)
	stage = Control.new(); stage.name = "Stage"; stage.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	stage.custom_minimum_size = Vector2(176,112); stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.draw.connect(_draw_stage); column.add_child(stage)
	words = Label.new(); words.name = "Line"; words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; words.add_theme_font_size_override("font_size",18)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; column.add_child(words)
	var row := HBoxContainer.new(); row.alignment = BoxContainer.ALIGNMENT_END; row.add_theme_constant_override("separation",10); column.add_child(row)
	secondary = Button.new(); secondary.name = "Replay"; secondary.custom_minimum_size = Vector2(150,48); row.add_child(secondary)
	primary = Button.new(); primary.name = "Skip"; primary.custom_minimum_size = Vector2(150,48); row.add_child(primary)
	primary.pressed.connect(func(): if visible: finished.emit(demo_id,"back" if replay else "skip"))
	secondary.pressed.connect(func(): if visible: time = 0.0; stage.queue_redraw())
	resized.connect(reflow)
	hide()

## Opens one demonstration. replay: from the Journal, with Replay and Back instead of Skip.
func present(id: String, reduced_effects: bool, from_journal := false) -> bool:
	var entry := DEMOS.definition(id)
	if entry.is_empty(): return false
	demo_id = id; clip = entry.clip; reduced = reduced_effects; replay = from_journal
	time = float(clip.get("still",0.0)) if reduced else 0.0
	title.text = str(entry.title); words.text = str(entry.line)
	primary.text = "Back" if replay else "Skip"
	secondary.text = "Watch again"; secondary.visible = replay and not reduced
	for layer: Dictionary in clip.get("layers",[]): _sheet(str(layer.sheet))
	add_to_group("teaching_modal")
	# Measured again a frame later: on the first open the words have not been laid out yet.
	show(); reflow(); reflow.call_deferred(); primary.grab_focus.call_deferred()
	return true

func close() -> void:
	if is_in_group("teaching_modal"): remove_from_group("teaching_modal")
	hide(); demo_id = ""

func _sheet(key: String) -> RefCounted:
	if not _sheets.has(key): _sheets[key] = SHEET.read(SHEETS % key)
	return _sheets[key]

func _process(delta: float) -> void:
	if not visible or clip.is_empty(): return
	if not reduced:
		var before := time
		time = fposmod(time + delta, float(clip.length))
		# After one full loop the button says what it does now.
		if time < before and not replay: primary.text = "Continue"
	stage.queue_redraw()

func reflow() -> void:
	if not is_node_ready(): return
	shade.position = Vector2.ZERO; shade.size = size
	var safe := Rect2(Vector2.ZERO,size).grow(-12)
	if OS.has_feature("android"):
		var display := DisplayServer.get_display_safe_area()
		var inverse := get_viewport().get_screen_transform().affine_inverse()
		safe = safe.intersection(Rect2(inverse * Vector2(display.position), inverse * Vector2(display.end) - inverse * Vector2(display.position)))
	var width := minf(640.0,safe.size.x)
	# The stage keeps a whole-number scale of the clip and never stretches. It takes at most 55% of the height, so
	# the line and the button stay on a phone screen.
	var art := Vector2(clip.get("size",[176,112])[0],clip.get("size",[176,112])[1])
	var scale := maxi(1,mini(floori((width - 40) / (art.x + 4)),floori(safe.size.y * .55 / (art.y + 4))))
	stage.custom_minimum_size = (art + Vector2(4,4)) * scale
	# Wrapped words know their height only at a width: give them the card's inner width first, or the first open
	# measures them one letter wide and the card runs off the screen.
	var panel_style := card.get_theme_stylebox("panel")
	var inner := width - (panel_style.get_margin(SIDE_LEFT) + panel_style.get_margin(SIDE_RIGHT) if panel_style else 0.0)
	for view: Label in card.find_children("*","Label",true,false):
		# A label in the card's column takes the whole width; one beside the star, the width less the star and gap.
		if view.autowrap_mode != TextServer.AUTOWRAP_OFF: view.custom_minimum_size.x = inner if view.get_parent().get_parent() == card else inner - 50.0
	card.size = Vector2(width,0)
	card.size = Vector2(width,minf(card.get_combined_minimum_size().y,safe.size.y))
	card.position = (safe.get_center() - card.size / 2).round()

## The art scale chosen by reflow.
func art_scale() -> int:
	var art := Vector2(clip.get("size",[176,112])[0],clip.get("size",[176,112])[1]) + Vector2(4,4)
	return maxi(1,floori(minf(stage.size.x / art.x, stage.size.y / art.y)))

func _draw_stage() -> void:
	if clip.is_empty(): return
	var art := Vector2(clip.size[0],clip.size[1])
	var k := art_scale()
	var origin := ((stage.size - art * k) / 2).floor()
	# The pixel frame: a dark line and a light inner line, one art pixel each.
	stage.draw_rect(Rect2(origin - Vector2(2,2) * k, (art + Vector2(4,4)) * k), FRAME_DARK)
	stage.draw_rect(Rect2(origin - Vector2(1,1) * k, (art + Vector2(2,2)) * k), FRAME_LIGHT)
	stage.draw_rect(Rect2(origin, art * k), SKY)
	stage.draw_rect(Rect2(origin + Vector2(0, art.y - 20) * k, Vector2(art.x, 20) * k), GROUND)
	for layer: Dictionary in clip.get("layers",[]): _draw_layer(layer, origin, k)
	for beam: Dictionary in clip.get("beams",[]): _draw_beam(beam, origin, k)
	if clip.has("stick"): _draw_stick(origin, k)

static func _shown(layer: Dictionary, t: float) -> bool:
	var spans: Array = layer.get("show",[])
	if spans.is_empty(): return true
	for span: Array in spans:
		if t >= float(span[0]) and t < float(span[1]): return true
	return false

static func position_at(layer: Dictionary, t: float) -> Vector2:
	var path: Array = layer.get("path",[])
	var at := Vector2(layer.at[0],layer.at[1])
	if path.is_empty(): return at
	if t <= float(path[0][0]): return Vector2(path[0][1],path[0][2])
	for i in range(1,path.size()):
		var a: Array = path[i-1]; var b: Array = path[i]
		if t <= float(b[0]):
			var span := maxf(0.001,float(b[0]) - float(a[0]))
			return Vector2(a[1],a[2]).lerp(Vector2(b[1],b[2]),(t - float(a[0])) / span).round()
	var last: Array = path.back()
	return Vector2(last[1],last[2])

## The clip and the time inside it at t. A step of 0 seconds lasts as long as its own clip.
static func step_at(sheet: RefCounted, layer: Dictionary, t: float) -> Array:
	var start := 0.0
	var steps: Array = layer.get("steps",[])
	for i in steps.size():
		var name := str(steps[i][0])
		var piece: Dictionary = sheet.clips.get(name,{})
		if piece.is_empty(): continue
		var span := float(steps[i][1]) if float(steps[i][1]) > 0.0 else float(piece.length)
		if t < start + span or i == steps.size() - 1: return [piece, t - start]
		start += span
	return [{}, 0.0]

func _draw_layer(layer: Dictionary, origin: Vector2, k: int) -> void:
	if not _shown(layer,time): return
	var sheet: RefCounted = _sheet(str(layer.sheet))
	if sheet == null: return
	var found := step_at(sheet,layer,time)
	var piece: Dictionary = found[0]
	if piece.is_empty(): return
	var name := str(piece.name)
	# Play test 2: the new explorer's carry and fire clips loop as well; lift and aim play once and hold.
	var looping := name.begins_with("idle") or name.begins_with("walk") or name == "carry" or name.begins_with("carry_") or name.begins_with("fire")
	var frame := int(SHEET.frame_at(piece,float(found[1]),looping).x)
	var at := position_at(layer,time)
	var corner: Vector2 = origin + (at - sheet.pivot) * k
	stage.draw_texture_rect_region(sheet.texture, Rect2(corner, sheet.cell * k), sheet.rects[frame])

## Dashes from the device to the target. Thermal: long dashes; Cryo: dots; Vacuum: marks moving back to the
## device; Pressure: marks moving out. Under Reduced Effects the dashes hold still.
func _draw_beam(beam: Dictionary, origin: Vector2, k: int) -> void:
	if time < float(beam.start) or time >= float(beam.end): return
	var mode := str(beam.mode)
	var from := Vector2(beam.from[0],beam.from[1]); var to := Vector2(beam.to[0],beam.to[1])
	var steps := int(from.distance_to(to))
	var phase := 0 if reduced else int(time * 24.0)
	var colour: Color = BEAM.get(mode,Color.WHITE)
	var pattern: Array = {"thermal":[5,2],"cryo":[1,2],"lens":[1,3]}.get(mode,[3,3])
	var period: int = pattern[0] + pattern[1]
	for s in steps + 1:
		if posmod(s - phase, period) >= pattern[0]: continue
		var p := from.lerp(to, float(s) / maxf(1.0, steps)).round()
		stage.draw_rect(Rect2(origin + p * k, Vector2(k, k)), colour)
		if mode == "thermal": stage.draw_rect(Rect2(origin + (p + Vector2(0,1)) * k, Vector2(k, k)), colour)

## Knob offset of the Fire stick (ADV-13) at t, in art pixels: centred, then pushed inside the ring toward the target
## for half a second (looking), past the ring while the beam runs (firing), then let go. Reduced Effects shows the
## firing push, the gesture the clip teaches.
const STICK_RADIUS := 10
const STICK_RING := 6
const STICK_LOOK := 4
const STICK_FIRE := 9
func stick_push(t: float) -> Vector2:
	var beams: Array = clip.get("beams",[])
	if beams.is_empty(): return Vector2.ZERO
	var beam: Dictionary = beams[0]
	var direction := (Vector2(beam.to[0],beam.to[1]) - Vector2(beam.from[0],beam.from[1])).normalized()
	if reduced or (t >= float(beam.start) and t < float(beam.end)): return (direction * STICK_FIRE).round()
	if t >= float(beam.start) - 0.5 and t < float(beam.start): return (direction * STICK_LOOK).round()
	return Vector2.ZERO

## A pixel disc: one rect per row, so no smoothing.
func _disc(centre: Vector2, radius: int, origin: Vector2, k: int, colour: Color) -> void:
	for y in range(-radius, radius + 1):
		var half := floori(sqrt(float(radius * radius - y * y)))
		stage.draw_rect(Rect2(origin + (centre + Vector2(-half, y)) * k, Vector2(half * 2 + 1, 1) * k), colour)

func _draw_stick(origin: Vector2, k: int) -> void:
	var at := Vector2(clip.stick[0], clip.stick[1])
	var push := stick_push(time)
	var firing := push.length() > STICK_RING
	var mode := str(clip.get("beams",[{}])[0].get("mode",""))
	_disc(at, STICK_RADIUS, origin, k, FRAME_DARK)
	# The ring where firing starts: dotted while looking, solid while firing (shape, not colour alone).
	var dots := 24
	for i in dots:
		if not firing and i % 2 == 1: continue
		var p := (at + Vector2.from_angle(i * TAU / dots) * STICK_RING).round()
		stage.draw_rect(Rect2(origin + p * k, Vector2(k, k)), BEAM.get(mode, Color.WHITE) if firing else FRAME_LIGHT)
	_disc(at + push, 3, origin, k, FRAME_LIGHT)
	_disc(at + push, 2, origin, k, BEAM.get(mode, Color.WHITE) if firing else SKY)
