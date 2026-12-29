class_name ProfilePage
extends VBoxContainer
## The Profile page of the Journal: the player's name, rank and stars.

const PIXEL := preload("res://Scripts/UI/Theme/pixel_ui.gd")

signal rename

## The Profile pages of the Journal. The left one is the explorer: the picture taped in, the name, the rank and a row of
## stars for each land. The right one shows the three rank medals. The data comes from journal_book.gd.
const STYLE := preload("res://Scripts/UI/Support/support_style.gd")
const PICTURE := 110.0 # kit_portrait at 2x

func explorer(data: Dictionary) -> Control:
	_start(14)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 22)
	add_child(top)
	top.add_child(_picture("kit_portrait", "idle", Vector2(PICTURE, PICTURE)))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	top.add_child(words)
	# A long name is written smaller, so all of it shows.
	var tall := 28
	while tall > 16 and STYLE.FONT.get_string_size(str(data.name), HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x > 330:
		tall -= 1
	_text(str(data.name), words, tall, STYLE.AMBER)
	_text(str(data.rank), words, 20, STYLE.INK)
	_text("%d of 18 stars" % int(data.stars), words, 16, STYLE.MUTED)
	add_child(HSeparator.new())
	for land: Dictionary in data.lands:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		add_child(row)
		_text(str(land.title), row, 16, STYLE.INK)
		var stars := HBoxContainer.new()
		stars.add_theme_constant_override("separation", 4)
		stars.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(stars)
		for done: bool in land.done:
			stars.add_child(_picture("kit_star", "on" if done else "off", Vector2(30, 30)))
	add_child(HSeparator.new())
	for line: Array in data.found:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", STYLE.inset())
		add_child(row)
		var pair := HBoxContainer.new()
		row.add_child(pair)
		_text(str(line[0]), pair, 16, STYLE.INK)
		var count := _text(str(line[1]), pair, 18, STYLE.AMBER)
		count.size_flags_horizontal = SIZE_SHRINK_END
		count.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if data.rename:
		var change := Button.new()
		change.name = "ChangeName"
		change.text = "Change name"
		change.theme_type_variation = &"Tag"
		change.custom_minimum_size = Vector2(170, 48)
		change.size_flags_horizontal = SIZE_SHRINK_BEGIN
		change.pressed.connect(func(): rename.emit())
		add_child(change)
	return self

func medals(data: Dictionary) -> Control:
	_start(12)
	_text("Ranks", self, 22, STYLE.AMBER)
	add_child(HSeparator.new())
	_text("Finish a level to earn a star. Stars raise your rank.", self, 16, STYLE.MUTED)
	for rank: Dictionary in data.ranks:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", STYLE.inset(bool(rank.now)))
		add_child(row)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 20)
		row.add_child(pair)
		pair.add_child(_picture("kit_rank", str(rank.id) + ("_on" if rank.reached else "_off"), Vector2(80, 96)))
		var words := VBoxContainer.new()
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.size_flags_horizontal = SIZE_EXPAND_FILL
		pair.add_child(words)
		_text(str(rank.title), words, 20, STYLE.AMBER if rank.now else STYLE.INK)
		_text(str(rank.text), words, 16, STYLE.INK if rank.now else STYLE.MUTED)
	return self

func _start(gap: int) -> void:
	size_flags_horizontal = SIZE_EXPAND_FILL
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", gap)

func _picture(group: String, tag: String, extent: Vector2) -> Control:
	var view := Control.new()
	view.custom_minimum_size = extent
	view.mouse_filter = MOUSE_FILTER_IGNORE
	view.size_flags_vertical = SIZE_SHRINK_CENTER
	view.draw.connect(func(): PIXEL.frame(view, group, tag, Rect2(Vector2.ZERO, extent), Color.WHITE, 2.0))
	return view

func _text(words: String, parent: Node, size: int, colour: Color) -> Label:
	var view := Label.new()
	view.text = words
	view.size_flags_horizontal = SIZE_EXPAND_FILL
	view.mouse_filter = MOUSE_FILTER_IGNORE
	view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if parent == self else TextServer.AUTOWRAP_OFF
	if parent != self:
		view.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	view.add_theme_font_size_override("font_size", size)
	view.add_theme_color_override("font_color", colour)
	parent.add_child(view)
	return view
