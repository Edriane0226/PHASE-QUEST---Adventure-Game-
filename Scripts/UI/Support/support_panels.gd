extends Control
## Shared opt-in modal presentation. Emits intents; never acknowledges/saves/awards/travels.
signal intent_requested(panel_id: String,action: String,payload: Dictionary)
const STYLE=preload("res://Scripts/UI/Support/support_style.gd")
const SCIENCE=preload("res://Scripts/UI/Support/science_card.gd")
const BADGE_ICON=preload("res://Scripts/UI/achievement_icon.gd")
const BADGES=preload("res://Scripts/Autoload/achievement_registry.gd")
const TEACHING=preload("res://Scripts/World/Learning/professor_content.gd")
const RANKS=preload("res://assets/ui/ranks/rank_badges.png")
var catalog: Dictionary={}
var portraits: Dictionary={}
var model: Dictionary={}
var panel_id:=""
var revision:=0
var safe_override:=Rect2()
var card: PanelContainer
var column: VBoxContainer
var header: HBoxContainer
var title: Label
var close_button: Button
var scroll: ScrollContainer
var body: VBoxContainer
var footer: GridContainer
var science: Control
var choices: Dictionary={}
var chosen_id:=""
var buttons: Array[Button]=[]
var text_views: Array[Control]=[]
var action_buttons: Dictionary={}
var search: LineEdit
var status: Label
var safe:=Rect2()
var portrait_views: Array[TextureRect]=[]
## The dialogue presentation (U2), used when a model asks for "dialogue": a large portrait standing at the left, a
## name plate, and a dark text box along the bottom with its buttons. Our own art and colours.
var dialogue: Control
var dialogue_portrait: TextureRect
var dialogue_box: PanelContainer
var dialogue_body: VBoxContainer
var dialogue_actions: HBoxContainer
var dialogue_plate: PanelContainer
var dialogue_name: Label
var dialogue_words: Label
var shade: ColorRect
var card_body: VBoxContainer
var library_root: HBoxContainer
var library_list: VBoxContainer
var library_detail: VBoxContainer
var library_rows: Dictionary={}
const DIALOGUE_GOLD:=Color("4f85c9") # PX-15: the blue ramp's lit edge, so the dialogue matches the rest of the interface.
const DIALOGUE_TEXT:=Color("dcefff")
## PX-15: the shade behind a panel, from the darkest blue.
const SHADE:=Color(.03,.09,.25,.72)
const SHADE_DIALOGUE:=Color(.03,.09,.25,.36)

func _ready() -> void:
	process_mode=Node.PROCESS_MODE_ALWAYS
	# PX-15: smooth text (the project's nearest filter breaks text up under 1280x720); pixel pictures set nearest.
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	add_to_group("teaching_modal") # Retain original toast-deferral contract when this view is bound.
	catalog=JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/support/r3_v1/panels.json"))
	portraits=JSON.parse_string(FileAccess.get_file_as_string("res://assets/ui/support/r3_v1/portrait-index.json"))
	shade=ColorRect.new();shade.name="ModalShade";shade.color=SHADE;shade.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(shade);shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_dialogue()
	card=PanelContainer.new();card.name="SharedCard";add_child(card)
	column=VBoxContainer.new();column.add_theme_constant_override("separation",8);card.add_child(column)
	header=HBoxContainer.new();header.add_theme_constant_override("separation",12);column.add_child(header)
	title=Label.new();title.name="PanelTitle";title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;header.add_child(title)
	close_button=Button.new();close_button.name="Close";close_button.text="Close";close_button.custom_minimum_size=Vector2(72,44);header.add_child(close_button)
	close_button.pressed.connect(func():_emit(str(model.get("close_action","close")),{},revision))
	column.add_child(HSeparator.new())
	scroll=ScrollContainer.new();scroll.name="ContentScroll";scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.follow_focus=true;column.add_child(scroll)
	body=VBoxContainer.new();body.name="Body";body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",12);scroll.add_child(body)
	# The library layout (Guides, Journal): a list of entries on the left, the chosen entry on the right.
	card_body=body
	library_root=HBoxContainer.new();library_root.name="Library";library_root.size_flags_vertical=Control.SIZE_EXPAND_FILL;library_root.add_theme_constant_override("separation",14);column.add_child(library_root)
	var list_scroll:=ScrollContainer.new();list_scroll.name="EntryList";list_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;list_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;list_scroll.size_flags_stretch_ratio=0.8;list_scroll.follow_focus=true;library_root.add_child(list_scroll)
	library_list=VBoxContainer.new();library_list.size_flags_horizontal=Control.SIZE_EXPAND_FILL;library_list.add_theme_constant_override("separation",6);list_scroll.add_child(library_list)
	library_root.add_child(VSeparator.new())
	var detail_scroll:=ScrollContainer.new();detail_scroll.name="EntryDetail";detail_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;detail_scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL;detail_scroll.size_flags_stretch_ratio=1.2;library_root.add_child(detail_scroll)
	library_detail=VBoxContainer.new();library_detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL;library_detail.add_theme_constant_override("separation",10);detail_scroll.add_child(library_detail)
	library_root.hide()
	footer=GridContainer.new();footer.name="Actions";footer.add_theme_constant_override("h_separation",8);footer.add_theme_constant_override("v_separation",6);column.add_child(footer)
	resized.connect(reflow);hide()

## PX-15: the text box is the dark pixel panel; the name plate is the light frame (the HUD's thought bubble).
static func _dialogue_style(light:=false) -> StyleBox:
	return STYLE.PIXEL.style("ui_bubble","idle",Vector4(16,6,16,6)) if light else STYLE.PIXEL.style("ui_panel","idle",Vector4(22,18,22,14))

func _build_dialogue() -> void:
	dialogue=Control.new();dialogue.name="Dialogue";dialogue.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(dialogue);dialogue.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialogue_portrait=TextureRect.new();dialogue_portrait.name="Portrait";dialogue_portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;dialogue_portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;dialogue_portrait.mouse_filter=Control.MOUSE_FILTER_IGNORE;dialogue.add_child(dialogue_portrait)
	dialogue_box=PanelContainer.new();dialogue_box.name="TextBox";dialogue_box.add_theme_stylebox_override("panel",_dialogue_style());dialogue.add_child(dialogue_box)
	var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",10);dialogue_box.add_child(stack)
	dialogue_body=VBoxContainer.new();dialogue_body.size_flags_vertical=Control.SIZE_EXPAND_FILL;stack.add_child(dialogue_body)
	dialogue_actions=HBoxContainer.new();dialogue_actions.alignment=BoxContainer.ALIGNMENT_END;dialogue_actions.add_theme_constant_override("separation",10);stack.add_child(dialogue_actions)
	dialogue_plate=PanelContainer.new();dialogue_plate.name="NamePlate";var plate:=_dialogue_style(true);dialogue_plate.add_theme_stylebox_override("panel",plate);dialogue.add_child(dialogue_plate)
	dialogue_name=Label.new();dialogue_name.add_theme_font_override("font",STYLE.FONT);dialogue_name.add_theme_color_override("font_color",STYLE.OUTLINE);dialogue_name.add_theme_constant_override("outline_size",0);dialogue_plate.add_child(dialogue_name)
	dialogue.hide()

## Fills the dialogue presentation from the model. Buttons are the same intents as on the card.
func _open_dialogue() -> void:
	for parent in [dialogue_body,dialogue_actions]:
		for child in parent.get_children():parent.remove_child(child);child.queue_free()
	var speaker: String=portraits.legacy_aliases.get(str(model.get("speaker","")),str(model.get("speaker","")))
	var info: Dictionary=portraits.roles.get(speaker,{})
	dialogue_portrait.texture=load(info.portraits.get(str(model.get("expression","neutral")),info.portraits.neutral)) if not info.is_empty() else null
	dialogue_name.text=str(info.get("name","")).to_upper()
	# Pixel portraits (Pip) keep hard pixels when scaled; a narrator line has no name plate (ADV-08).
	dialogue_portrait.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST if info.get("pixel",false) else CanvasItem.TEXTURE_FILTER_PARENT_NODE
	dialogue_plate.visible=not dialogue_name.text.is_empty()
	var heading:=label(str(model.get("title","")),dialogue_body,"heading");heading.add_theme_color_override("font_color",STYLE.AMBER)
	status=label(str(model.get("status","")),dialogue_body);status.visible=not status.text.is_empty();status.add_theme_color_override("font_color",STYLE.WARN)
	var words:=label(str(model.get("body","")),dialogue_body);dialogue_words=words;words.add_theme_color_override("font_color",DIALOGUE_TEXT);words.add_theme_font_size_override("font_size",17 if not model.get("large_text",false) else 20)
	for spec: Dictionary in model.get("actions",[]):
		var view:=button(spec.label,spec.id,dialogue_actions,null,spec.get("enabled",true));action_buttons[spec.id]=view
		view.size_flags_horizontal=Control.SIZE_SHRINK_END;view.custom_minimum_size=Vector2(180,46)
		view.grab_focus.call_deferred()

func label(text: String,parent: Node,kind:="body") -> Label:
	var view:=Label.new();view.text=text;view.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;view.size_flags_horizontal=Control.SIZE_EXPAND_FILL;view.mouse_filter=Control.MOUSE_FILTER_IGNORE
	view.add_theme_font_size_override("font_size",(22 if kind=="heading" else 16)+(3 if model.get("large_text",false) else 0));view.add_theme_color_override("font_color",STYLE.INK)
	parent.add_child(view);text_views.append(view);return view

func attach_guide_demo(preview: Control) -> void:
	var token := revision
	if is_instance_valid(preview):
		if is_instance_valid(science): science.hide()
		preview.process_mode = Node.PROCESS_MODE_ALWAYS
		preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		preview.custom_minimum_size = Vector2(0,220)
		var narration := label("",body)
		preview.narrated.connect(func(words): narration.text = words)
		body.add_child(preview)
		body.move_child(preview,narration.get_index())
		for caption in ["Replay demonstration","Pause / Play"]:
			var control := Button.new()
			control.text = caption
			control.custom_minimum_size.y = 48
			body.add_child(control)
			var replay: bool = caption == "Replay demonstration"
			control.pressed.connect(func():
				if not visible or revision != token or not is_instance_valid(preview): return
				if replay: preview.replay()
				else: preview.toggle_playback())
		return
	if not is_instance_valid(science): return
	for process: String in model.get("guide_processes",[]):
		var control := Button.new()
		control.text = "Replay " + process.capitalize()
		control.custom_minimum_size.y = 48
		body.add_child(control)
		control.pressed.connect(func():
			if visible and revision == token:
				science.present(process,0,model.get("large_text",false))
				status.text = "Step 1 of 3 · demonstration"
				status.show())
	button("Previous step","demo_previous",body)
	button("Next step","demo_next",body)

static func journal_model(profile: Node) -> Dictionary:
	var rows: Array = []
	for row in profile.WORLD_SAVE.REGISTRY.definitions():
		if profile.is_level_complete(row.zone_id,row.level):
			rows.append({"title":row.name,"text":"Completed district"})
	for record: Dictionary in profile.guide_records().values():
		# ADV-14: an old save's lesson the game no longer has (sublimation, deposition) has nothing to read; the Guides
		# library skips it the same way.
		if str(TEACHING.guide(record).body).strip_edges().is_empty():continue
		var district := TEACHING.REGISTRY.definition(TEACHING.region_for(record.zone,record.level))
		rows.append({"title":TEACHING.guide(record).title,"text":"Guide · " + district.get("name","")})
	var badges: Array = []
	var achievements: Dictionary = profile.achievement_state()
	for item: Dictionary in BADGES.DEFINITIONS:
		badges.append({"id":item.id,"earned":achievements.unlocks.has(item.id),"count":BADGES.progress_count(item,achievements)})
	var stars: int = profile.total_stars()
	return {"title":"Journal","body":"%s · %d stars" % [profile.rank_name(),stars],
		"rows":rows,"badges":badges,"rank_index":0 if stars <= 6 else 1 if stars <= 12 else 2}

func button(text: String,id: String,parent: Node,value: Variant=null,enabled:=true) -> Button:
	var view:=Button.new();view.text=text;view.name="Intent_"+id.validate_node_name();view.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;view.custom_minimum_size=Vector2(0,48);view.size_flags_horizontal=Control.SIZE_EXPAND_FILL;view.disabled=not enabled
	var token:=revision
	view.pressed.connect(func():
		if id=="choose_answer":_choose(str(value),token)
		_emit(id,{"value":value},token))
	parent.add_child(view);buttons.append(view);return view

func _emit(action: String,payload: Dictionary,token: int) -> void:
	if not visible or token!=revision:return
	if action_buttons.has(action) and action_buttons[action].disabled:return
	if action=="close" and not model.get("can_close",true):return
	if action in ["demo_replay","demo_next","demo_previous"] and is_instance_valid(science):
		var next:=0 if action=="demo_replay" else clampi(science.stage+(-1 if action=="demo_previous" else 1),0,2)
		science.present(science.process,next,model.get("large_text",false),model.get("reduced_motion",true));status.text="Step %d of 3 · demonstration only"%(next+1);status.show()
	payload=payload.duplicate(true);payload.selected_choice=chosen_id;payload.context_key=model.get("context_key","");payload.view_revision=revision
	intent_requested.emit(panel_id,action,payload)

func open_panel(id: String,override: Dictionary={}) -> bool:
	if not catalog.get("panels",{}).has(id):return false
	revision+=1;panel_id=id;model=catalog.panels[id].duplicate(true);model.merge(override.duplicate(true),true)
	theme=STYLE.theme_for(model.get("large_text",false),model.get("high_contrast",false));card.add_theme_stylebox_override("panel",STYLE.paper(model.get("high_contrast",false)))
	for parent in [card_body,footer,library_list,library_detail]:
		for child in parent.get_children():parent.remove_child(child);child.queue_free()
	var as_library: bool=model.get("library",false)
	body=library_detail if as_library else card_body
	scroll.visible=not as_library;library_root.visible=as_library;library_rows.clear()
	buttons.clear();text_views.clear();choices.clear();portrait_views.clear();action_buttons.clear();science=null;search=null
	title.text=str(model.get("title",""));title.tooltip_text=title.text;title.add_theme_font_size_override("font_size",24 if not model.get("large_text",false) else 27)
	var as_dialogue: bool=model.get("dialogue",false) and not str(model.get("speaker","")).is_empty()
	card.visible=not as_dialogue;dialogue.visible=as_dialogue
	shade.color=SHADE_DIALOGUE if as_dialogue else SHADE
	if as_dialogue:
		# Wrapped words know their height only after one layout pass: place the box again then.
		_open_dialogue();show();reflow();reflow.call_deferred();return true
	close_button.disabled=not bool(model.get("can_close",true));chosen_id=str(model.get("selected_choice",""))
	if as_library:
		_fill_library()
		if not model.has("detail_title"):
			for entry: Dictionary in model.get("entries",[]):
				if str(entry.get("id",""))==str(model.get("selected","")) and not entry.has("action"):_show_entry(entry)
		if model.has("detail_title"):
			var heading:=label(str(model.detail_title),body,"heading");heading.add_theme_color_override("font_color",STYLE.AMBER)
			var line:=HSeparator.new();body.add_child(line)
			if model.has("detail_subtitle"):label(str(model.detail_subtitle),body).add_theme_color_override("font_color",STYLE.MUTED)
	status=label(str(model.get("status","")),body);status.visible=not status.text.is_empty()
	var speaker: String=portraits.legacy_aliases.get(str(model.get("speaker","")),str(model.get("speaker","")))
	if not speaker.is_empty():_portrait(speaker)
	else:label(str(model.get("body","")),body)
	if model.get("search",false):
		search=LineEdit.new();search.placeholder_text="Search Guides";search.clear_button_enabled=true;search.custom_minimum_size.y=48;body.add_child(search);search.text=str(model.get("search_text",""))
		var token:=revision;search.text_changed.connect(func(value):_emit("search",{"text":value},token))
	if model.has("field"):
		var field:=LineEdit.new();field.name="PlayerNameInput";field.placeholder_text="Your name";field.max_length=24;field.custom_minimum_size.y=48;field.text=str(model.field.get("value",""));body.add_child(field)
		var token:=revision;field.text_changed.connect(func(value):_emit("edit_name",{"text":value},token))
	var diagram: String=model.get("diagram","")
	if not diagram.is_empty():science=SCIENCE.new();science.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST;body.add_child(science);science.present(diagram,int(model.get("demo_stage",0)),model.get("large_text",false),model.get("reduced_motion",true))
	if model.has("rank_index"):_rank(int(model.rank_index))
	if not as_library:
		for row: Dictionary in model.get("rows",[]):_row(row)
		for definition: Dictionary in model.get("badges",[]):_badge(definition)
	for choice: Dictionary in model.get("choices",[]):
		var view:=button(choice.label,"choose_answer",body,choice.id)
		view.toggle_mode=true;view.set_pressed_no_signal(str(choice.id)==chosen_id);choices[str(choice.id)]=view
	var feedback: String=model.get("feedback","")
	if not feedback.is_empty():
		var frame:=PanelContainer.new();frame.add_theme_stylebox_override("panel",STYLE.inset() if not model.get("high_contrast",false) else STYLE.paper(true));body.add_child(frame);var explanation:=label(feedback,frame)
		_focus_feedback.call_deferred(explanation,revision)
	for setting: Dictionary in model.get("settings",[]):
		var view:=CheckButton.new();view.text=setting.label;view.custom_minimum_size.y=48;view.set_pressed_no_signal(setting.get("value",false));body.add_child(view);buttons.append(view)
		var token:=revision;view.toggled.connect(func(value):_emit("setting",{"setting_id":setting.id,"value":value},token))
	for spec: Dictionary in model.get("actions",[]):
		var view:=button(spec.label,spec.id,footer,null,spec.get("enabled",true));action_buttons[spec.id]=view
		if spec.id in ["submit","next_item"] and not choices.is_empty():view.disabled=view.disabled or chosen_id.is_empty()
	scroll.scroll_vertical=0;show();reflow();return true

## The list of a library panel. An entry with an action asks the owner to show it (a guide needs its demonstration);
## one without shows its own detail here.
func _fill_library() -> void:
	var token:=revision;var selected:=str(model.get("selected",""))
	for entry: Dictionary in model.get("entries",[]):
		if entry.get("section",false):
			var section:=label(str(entry.get("title","")),library_list);section.add_theme_color_override("font_color",STYLE.MUTED);section.add_theme_font_size_override("font_size",14);continue
		var id:=str(entry.get("id",""))
		var row:=Button.new();row.name="Entry_"+id.validate_node_name();row.alignment=HORIZONTAL_ALIGNMENT_LEFT;row.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		row.text=str(entry.get("title",""))+("\n"+str(entry.subtitle) if not str(entry.get("subtitle","")).is_empty() else "")
		row.custom_minimum_size=Vector2(0,56);row.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.disabled=not entry.get("enabled",true)
		for state in ["normal","hover","focus","pressed","disabled"]:row.add_theme_stylebox_override(state,STYLE.inset(id==selected or state in ["hover","focus","pressed"]))
		if id==selected:row.add_theme_color_override("font_color",STYLE.AMBER)
		library_list.add_child(row);buttons.append(row);library_rows[id]=row
		row.pressed.connect(func():
			if not visible or token!=revision:return
			if entry.has("action"):_emit(str(entry.action),{"value":id},token)
			else:_show_entry(entry))

func _show_entry(entry: Dictionary) -> void:
	for child in library_detail.get_children():library_detail.remove_child(child);child.queue_free()
	text_views.clear()
	for id: String in library_rows:
		var chosen:=id==str(entry.get("id",""))
		for state in ["normal","disabled"]:library_rows[id].add_theme_stylebox_override(state,STYLE.inset(chosen))
		if chosen:library_rows[id].add_theme_color_override("font_color",STYLE.AMBER)
		else:library_rows[id].remove_theme_color_override("font_color")
	var heading:=label(str(entry.get("detail_title",entry.get("title",""))),library_detail,"heading");heading.add_theme_color_override("font_color",STYLE.AMBER)
	library_detail.add_child(HSeparator.new())
	if not str(entry.get("subtitle","")).is_empty():label(str(entry.subtitle),library_detail).add_theme_color_override("font_color",STYLE.MUTED)
	if entry.has("badge"):
		var icon:=BADGE_ICON.new();icon.kind=str(entry.badge.kind);icon.earned=bool(entry.badge.earned);library_detail.add_child(icon)
	label(str(entry.get("detail_text","")),library_detail)

func _focus_feedback(explanation: Control,token: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if token==revision and is_instance_valid(explanation):scroll.ensure_control_visible(explanation)

func _choose(id: String,token: int) -> void:
	if token!=revision:return
	chosen_id=id
	for key: String in choices:choices[key].set_pressed_no_signal(key==id)
	for key: String in ["submit","next_item"]:
		if action_buttons.has(key):
			var specs: Array=model.get("actions",[]).filter(func(spec):return spec.id==key)
			action_buttons[key].disabled=specs.is_empty() or not specs[0].get("enabled",true)

func _portrait(speaker: String) -> void:
	var info: Dictionary=portraits.roles.get(speaker,{})
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",14);body.add_child(row)
	if not info.is_empty():
		var view:=TextureRect.new();view.texture=load(info.portraits.get(str(model.get("expression","neutral")),info.portraits.neutral));view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;view.custom_minimum_size=Vector2(100,125);row.add_child(view);portrait_views.append(view)
		view.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
		# Pixel portraits (PX-12) keep hard pixels here too.
		if info.get("pixel",false):view.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
	label(str(info.get("name","Speaker unavailable")),words,"heading");label(str(model.get("body","")),words)

func _row(data: Dictionary) -> void:
	var frame:=PanelContainer.new();frame.add_theme_stylebox_override("panel",STYLE.inset());body.add_child(frame)
	var stack:=VBoxContainer.new();frame.add_child(stack)
	label(str(data.get("title","")),stack,"heading");label(str(data.get("text","")),stack)
	if data.has("action"):button("Open",str(data.action),stack,data.get("id",""),data.get("enabled",true))

func _badge(record: Dictionary) -> void:
	var matches: Array=BADGES.DEFINITIONS.filter(func(item):return item.id==record.get("id"))
	if matches.is_empty():return
	var definition: Dictionary=matches[0];var earned: bool=record.get("earned",false);var hidden: bool=definition.get("hidden",false) and not earned
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",12);body.add_child(row)
	var icon:=BADGE_ICON.new();icon.kind="hidden" if hidden else definition.icon;icon.earned=earned;row.add_child(icon)
	var words:=VBoxContainer.new();words.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(words)
	label("Hidden discovery" if hidden else definition.name,words,"heading")
	label("Keep exploring to discover this achievement." if hidden else definition.condition,words)
	label("Earned" if earned else "Locked" if hidden else "Locked · %d / %d"%[int(record.get("count",0)),BADGES.target(definition)],words)

func _rank(index: int) -> void:
	index=clampi(index,0,2);var texture:=AtlasTexture.new();texture.atlas=RANKS;var width:=RANKS.get_width()/3.0;var height:=minf(width,RANKS.get_height());texture.region=Rect2(index*width,(RANKS.get_height()-height)/2,width,height)
	var view:=TextureRect.new();view.texture=texture;view.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;view.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;view.custom_minimum_size.y=100;body.add_child(view)

func reflow() -> void:
	if not is_node_ready():return
	safe=Rect2(Vector2.ZERO,size)
	if safe_override.has_area():safe=safe.intersection(safe_override)
	elif OS.has_feature("android"):
		var display:=DisplayServer.get_display_safe_area();var inverse:=get_viewport().get_screen_transform().affine_inverse();var display_rect:=Rect2(inverse*Vector2(display.position),inverse*Vector2(display.end)-inverse*Vector2(display.position));safe=safe.intersection(display_rect)
	safe=safe.grow(-8);card.size=Vector2(minf(1120 if library_root.visible else 920,safe.size.x),minf(680 if library_root.visible else 640,safe.size.y));card.position=safe.get_center()-card.size/2
	if is_instance_valid(dialogue) and dialogue.visible:
		# The portrait stands at the left and runs off the bottom; the text box spans the rest of the bottom.
		var compact:=safe.size.y<440
		var portrait_h:=safe.size.y*(.62 if compact else .5)
		dialogue_portrait.size=Vector2(portrait_h*.8,portrait_h);dialogue_portrait.position=Vector2(safe.position.x+safe.size.x*.02,safe.end.y-portrait_h+8)
		var box_h:=clampf(safe.size.y*(.3 if compact else .22),96,170)
		var box_x:=safe.position.x+safe.size.x*(.24 if compact else .2)
		# Grow upward if the words need more room, so the buttons always stay on screen.
		# The words wrap at the box's inner width; giving it first makes their height right on the first pass.
		if is_instance_valid(dialogue_words):dialogue_words.custom_minimum_size.x=safe.end.x-box_x-48
		dialogue_box.size=Vector2(safe.end.x-box_x,box_h)
		var need:=maxf(box_h,dialogue_box.get_combined_minimum_size().y)
		dialogue_box.size=Vector2(safe.end.x-box_x,need);dialogue_box.position=Vector2(box_x,safe.end.y-need)
		dialogue_plate.position=dialogue_box.position+Vector2(18,-22);dialogue_plate.size=Vector2.ZERO
		dialogue_name.add_theme_font_size_override("font_size",16 if compact else 20)
	footer.columns=mini(3,maxi(1,footer.get_child_count()))
	for view in portrait_views:view.custom_minimum_size=Vector2(76,95) if safe.size.y<440 else Vector2(144,180)
	for view in buttons:view.add_theme_font_size_override("font_size",19 if model.get("large_text",false) else 16)
