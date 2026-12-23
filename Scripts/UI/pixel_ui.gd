extends RefCounted
## PX-15: the interface pixel kit (assets/pixel_v1/interface, built by tools/art/pixel_v1/build_interface.lua).
## Every piece is drawn at a whole-number scale, normally 2x on the 1280x720 interface canvas, so one art pixel is
## one world pixel. Each sheet is wrapped in a CanvasTexture with nearest filtering, so the art stays sharp while
## the HUD's own text keeps the default smooth filter (nearest text breaks up when the screen is under 1280x720).
const SHEET=preload("res://Scripts/World/Art/prop_sheet.gd")
const ROOT:="res://assets/pixel_v1/interface/"
## A group with a folder in its name ("cast/pip_portrait") is read from assets/pixel_v1/ instead (the puzzle screens
## show Pip's portrait).
const ART:="res://assets/pixel_v1/"
## The interface ramp, dark to light: blue1, ice1, blue2, blue3, blue4, blue5, blue6.
const R:=[Color("08183f"),Color("0d2f57"),Color("1d3d82"),Color("2c5aa8"),Color("4f85c9"),Color("84b8ee"),Color("dcefff")]
## Light text and its outline. Light text passes 4.5:1 on ramp steps 1 to 4; dark text (INK) on steps 6 and 7.
const TEXT:=Color("dcefff")
const INK:=Color("08183f")
## Bar fills: health red2 with a red3 top line; warmth amber2 with an amber3 top line.
const FILLS:={"hp":[Color("942036"),Color("d1434a")],"warmth":[Color("9c3f16"),Color("d9741f")]}
## The art scale on the interface canvas: the world is shown at 2x and so is the interface.
const SCALE:=2.0

## The caches live on the scene tree's root window, not in static variables: static ones outlive the rendering
## server at exit, and freeing a CanvasTexture after it crashes the game on quit.
static func _cache(name: String) -> Dictionary:
	var root: Node=(Engine.get_main_loop() as SceneTree).root
	var key:=StringName("pixel_ui_"+name)
	if not root.has_meta(key):root.set_meta(key,{})
	return root.get_meta(key)

## One sheet: its texture, its cell size and the frame of each tag.
static func sheet(group: String) -> Dictionary:
	var _sheets:=_cache("sheets")
	if _sheets.has(group):return _sheets[group]
	var found:={"texture":null,"cell":Vector2.ZERO,"tags":{},"spans":{}}
	var path:=(ART if "/" in group else ROOT)+group
	var texture: Texture2D=SHEET._picture(path+".png")
	var meta=JSON.parse_string(FileAccess.get_file_as_string(path+".meta.json")) if FileAccess.file_exists(path+".meta.json") else null
	if texture and meta is Dictionary:
		var sharp:=CanvasTexture.new();sharp.diffuse_texture=texture;sharp.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		found.texture=sharp;found.cell=Vector2(meta.cell[0],meta.cell[1])
		var i:=0
		for tag: String in meta.get("clips",{}):
			found.tags[tag.trim_prefix("idle_").trim_prefix("variant_")]=i;i+=1
		# A sheet whose clips run over several frames (cast/pip): the frames of each tag come from Aseprite's data.
		var data=JSON.parse_string(FileAccess.get_file_as_string(path+".json")) if FileAccess.file_exists(path+".json") else null
		if data is Dictionary and data.get("meta",{}) is Dictionary:
			for tag in data.meta.get("frameTags",[]):
				var name:=str(tag.name).trim_prefix("idle_").trim_prefix("variant_")
				found.tags[name]=int(tag.from);found.spans[name]=int(tag.to)-int(tag.from)+1
	_sheets[group]=found
	return found

## The source rectangle of one tag (frames are in rows of 8).
## "step" picks a frame within a tag that has several, going round.
static func region(group: String,tag: String,step:=0) -> Rect2:
	var s:=sheet(group)
	var i: int=s.tags.get(tag,s.tags.get("normal",s.tags.get("idle",0)))
	if s.spans.has(tag):i+=posmod(step,s.spans[tag])
	return Rect2(Vector2(i%8,i/8)*s.cell,s.cell)

static func has(group: String) -> bool:
	return sheet(group).texture!=null

## The scale for a piece drawn into a box: the nearest whole number when the box is within 15% of it (most
## sizes on the HUD), otherwise the exact fit, so a much smaller screen still shows the whole piece.
static func fit(cell: Vector2,box: Vector2) -> float:
	var k:=minf(box.x/cell.x,box.y/cell.y)
	var whole:=maxf(1.0,roundf(k))
	return whole if absf(k-whole)<=whole*.15 else k

## Draws one frame centred in a box.
static func frame(ci: CanvasItem,group: String,tag: String,box: Rect2,tint:=Color.WHITE) -> void:
	var s:=sheet(group)
	if s.texture==null:return
	var k:=fit(s.cell,box.size);var extent: Vector2=s.cell*k
	ci.draw_texture_rect_region(s.texture,Rect2((box.get_center()-extent/2).round(),extent),region(group,tag),tint)

## Draws a frame as a nine-slice box at the art scale; the 3-pixel border keeps its size, the middle stretches.
static func nine(ci: CanvasItem,group: String,tag: String,box: Rect2,scale:=SCALE) -> void:
	var key:=group+"/"+tag;var _boxes:=_cache("boxes")
	if not _boxes.has(key):
		var s:=sheet(group)
		if s.texture==null:return
		var style:=StyleBoxTexture.new();style.texture=s.texture;style.region_rect=region(group,tag)
		style.texture_margin_left=3;style.texture_margin_top=3;style.texture_margin_right=3;style.texture_margin_bottom=3
		_boxes[key]=style
	var origin:=box.position.round()
	ci.draw_set_transform(origin,0,Vector2.ONE*scale)
	ci.draw_style_box(_boxes[key],Rect2(Vector2.ZERO,(box.size/scale).round()))
	ci.draw_set_transform(Vector2.ZERO)

## An icon as its own texture, for code that keeps a Texture2D (button glyphs).
static func icon(name: String) -> Texture2D:
	var _icons:=_cache("icons")
	if _icons.has(name):return _icons[name]
	var group:="ui_icons_mode" if sheet("ui_icons_mode").tags.has(name) else "ui_icons"
	var s:=sheet(group)
	if s.texture==null or not s.tags.has(name):return null
	var atlas:=AtlasTexture.new();atlas.atlas=s.texture;atlas.region=region(group,name)
	_icons[name]=atlas
	return atlas

## A bar's fill: a dark body with a lighter top line, in art pixels.
static func fill(ci: CanvasItem,kind: String,box: Rect2,fraction: float,scale:=SCALE) -> void:
	var colours: Array=FILLS.get(kind,[R[3],R[4]])
	var inner:=Rect2(box.position+Vector2.ONE*scale,box.size-Vector2.ONE*scale*2)
	var width:=floorf(inner.size.x*clampf(fraction,0,1)/scale)*scale
	if width<=0:return
	var at:=inner.position.round()
	ci.draw_rect(Rect2(at,Vector2(width,inner.size.y).round()),colours[0])
	ci.draw_rect(Rect2(at,Vector2(width,scale)),colours[1])

## PX-15 step 2b: a frame as a theme StyleBox, drawn at 2x. The frame is enlarged by whole pixels once, so the
## stylebox's 6-unit border is the art's 3-pixel border; the middle stretches. content: left, top, right, bottom.
static func style(group: String,tag: String,content:=Vector4(14,10,14,10)) -> StyleBoxTexture:
	var key:="%s/%s/%s"%[group,tag,content];var made:=_cache("styles")
	if made.has(key):return made[key]
	var texture:=big(group,tag)
	var box:=StyleBoxTexture.new()
	if texture:
		box.texture=texture
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:box.set_texture_margin(side,3*SCALE)
	box.content_margin_left=content.x;box.content_margin_top=content.y;box.content_margin_right=content.z;box.content_margin_bottom=content.w
	made[key]=box
	return box

## One frame enlarged to 2x by whole pixels, as a sharp texture (for theme styleboxes and icons, which draw at their
## texture's own size).
static func big(group: String,tag: String) -> Texture2D:
	var key:=group+"/"+tag;var made:=_cache("big")
	if made.has(key):return made[key]
	var s:=sheet(group)
	if s.texture==null:return null
	var source: Texture2D=(s.texture as CanvasTexture).diffuse_texture
	var image:=source.get_image()
	if image.is_compressed():image.decompress()
	var part:=image.get_region(Rect2i(region(group,tag)))
	part.resize(part.get_width()*int(SCALE),part.get_height()*int(SCALE),Image.INTERPOLATE_NEAREST)
	var sharp:=CanvasTexture.new();sharp.diffuse_texture=ImageTexture.create_from_image(part);sharp.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	made[key]=sharp
	return sharp
