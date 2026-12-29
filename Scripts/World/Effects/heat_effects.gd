class_name HeatEffects
extends Node2D
## Pixel effects that show where energy goes: light beams from mirrors, airflow from fans and heat from heaters.
## A level provider sets the lists every frame from its own state. Drawing never changes that state.
## Reduced Effects: the same shapes hold still, so direction stays readable without motion.
const BEAM_CORE := Color("fffbe0")
const BEAM_EDGE := Color(1.0, 0.86, 0.42, 0.75)
const BEAM_GLOW := Color(1.0, 0.78, 0.30, 0.22)
const SUN := Color(1.0, 0.93, 0.62, 0.35)
const AIR_COOL := Color(0.86, 0.95, 1.0, 0.85)
const AIR_WARM := Color(1.0, 0.66, 0.32, 0.9)
const HEAT := Color(1.0, 0.55, 0.22, 0.85)
const HEAT_GLOW := Color(1.0, 0.50, 0.18, 0.16)

## Light beams: {from, to, ends (true when it reaches a target), sun (true for the sky shaft)}.
var beams: Array = []

## Airflow: {from, to, warm, width}.
var flows: Array = []

## Heat sources: {at, strength 0..1, radius}.
var heats: Array = []
var still := false
var _clock := 0.0

func _init() -> void:
	z_index = 40
	z_as_relative = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

func clear() -> void:
	beams.clear()
	flows.clear()
	heats.clear()

func _process(delta: float) -> void:
	if not still:
		_clock += delta
	queue_redraw()

func _draw() -> void:
	for heat in heats:
		_draw_heat(heat)
	for flow in flows:
		_draw_flow(flow)
	for beam in beams:
		_draw_beam(beam)

# ---------------------------------------------------------------- light

func _draw_beam(beam: Dictionary) -> void:
	var a: Vector2 = Vector2(beam.from).round()
	var b: Vector2 = Vector2(beam.to).round()
	var length := a.distance_to(b)
	if length < 2.0:
		return
	var along := a.direction_to(b)
	var side := along.orthogonal()
	if beam.get("sun", false):
		# A soft shaft from the sky, three pixels wide, with drifting motes.
		draw_line(a, b, SUN, 5.0)
		draw_line(a, b, Color(SUN, 0.5), 1.0)
		for k in 4:
			var t := fposmod(_clock * 0.35 + k * 0.25, 1.0)
			_pixel(a.lerp(b, t) + side * float((k % 3) - 1) * 2.0, Color(BEAM_CORE, 0.8))
		return
	draw_line(a, b, BEAM_GLOW, 7.0)
	draw_line(a, b, BEAM_EDGE, 3.0)
	draw_line(a, b, BEAM_CORE, 1.0)
	# Bright packets travel from the mirror toward where the light goes: the direction is never in doubt.
	var gap := 18.0
	var shift := fposmod(_clock * 60.0, gap)
	var s := shift
	while s < length:
		var p := a + along * s
		_pixel(p, Color.WHITE)
		_pixel(p - along, Color(BEAM_CORE, 0.9))
		_pixel(p - along * 2.0, Color(BEAM_EDGE, 0.6))
		s += gap
	# An arrow head at the far end of a beam that reaches nothing.
	if not beam.get("ends", false):
		for k in range(1, 4):
			_pixel(b - along * k + side * k, BEAM_EDGE)
			_pixel(b - along * k - side * k, BEAM_EDGE)
		_pixel(b, BEAM_CORE)
	else:
		draw_circle(b, 4.0, Color(BEAM_GLOW, 0.5))
		draw_circle(b, 2.0, BEAM_CORE)

# ---------------------------------------------------------------- air

func _draw_flow(flow: Dictionary) -> void:
	var a: Vector2 = flow.from
	var b: Vector2 = flow.to
	var length := a.distance_to(b)
	if length < 2.0:
		return
	var along := a.direction_to(b)
	var side := along.orthogonal()
	var width: float = flow.get("width", 14.0)
	var colour: Color = AIR_WARM if flow.get("warm", false) else AIR_COOL
	# A faint corridor shows where the air reaches.
	var corridor := PackedVector2Array(
		[a + side * width * .5, b + side * width * .7, b - side * width * .7, a - side * width * .5]
	)
	draw_colored_polygon(corridor, Color(colour, 0.10))
	# Five lanes of streaks, two pixels thick; each curls a little and fades at both ends.
	for lane in 5:
		var offset := (lane / 4.0 - 0.5) * width
		var speed := 80.0 + float((lane * 37) % 23)
		var spacing := 28.0 + float((lane * 13) % 9)
		var s := fposmod(_clock * speed + lane * 11.0, spacing)
		while s < length:
			var fade := clampf(minf(s, length - s) / 16.0, 0.0, 1.0)
			var trail := PackedVector2Array()
			for k in 6:
				var t := maxf(0.0, s - k * 2.0)
				var wave := sin((t + lane * 9.0) * 0.16) * 1.5
				trail.append((a + along * t + side * (offset + wave)).round())
			# Bright head, fading tail.
			draw_polyline(trail, Color(colour, colour.a * fade * 0.55), 2.0)
			draw_line(trail[0], trail[2], Color(Color.WHITE.lerp(colour, 0.4), fade), 2.0)
			s += spacing
	# Chevrons along the way point where the air goes.
	var step := 40.0
	var s := fposmod(_clock * 50.0, step) + 12.0
	while s < length - 8.0:
		var tip := a + along * s
		for j in range(0, 4):
			_pixel(tip - along * j + side * j, colour)
			_pixel(tip - along * j - side * j, colour)
		s += step

# ---------------------------------------------------------------- heat

func _draw_heat(heat: Dictionary) -> void:
	var at: Vector2 = Vector2(heat.at).round()
	var strength: float = clampf(heat.get("strength", 1.0), 0.0, 1.0)
	if strength <= 0.0:
		return
	var radius: float = heat.get("radius", 30.0)
	var ground: Vector2 = Vector2(heat.get("ground", at)).round()
	# A warm halo on the ground, flattened like the floor.
	for ring in 3:
		var r := radius * (1.0 - ring * 0.28)
		_ellipse(ground, Vector2(r, r * 0.5), Color(HEAT_GLOW, HEAT_GLOW.a * strength * (1.0 + ring * 0.6)))
	# Its reach: a dashed ring on the ground and a faint fill. Inside it the player warms up.
	var reach: float = heat.get("range", 0.0)
	if reach > 0.0:
		_ellipse(ground, Vector2(reach, reach * 0.5), Color(HEAT, 0.07 * strength))
		_dashed_ring(ground, Vector2(reach, reach * 0.5), Color(HEAT, 0.8 * strength))
	# Rings spread out over the ground up to that reach: heat radiates from the source to everything around it.
	var outer := reach if reach > 0.0 else radius * 1.6
	for ring in 2:
		var t := fposmod(_clock * 0.6 + ring * 0.5, 1.0)
		var r := lerpf(radius * 0.4, outer, t)
		_ring(ground, Vector2(r, r * 0.5), Color(HEAT, 0.55 * (1.0 - t) * strength))
	# Four wavy lines, two pixels wide, rise and fade: heat leaves the source upward.
	var rise := 40.0 * strength + 12.0
	for line in 4:
		var x := (line - 1.5) * 6.0
		var start := fposmod(_clock * 24.0 + line * 9.0, rise)
		for k in 9:
			var h := start + k * 2.0
			if h > rise:
				h -= rise
			var fade := 1.0 - h / rise
			var wave := sin(h * 0.30 + line * 2.1 + _clock * 3.0) * 2.0
			var tone := Color(HEAT, HEAT.a * fade * strength)
			_pixel(at + Vector2(x + wave, -h), tone)
			_pixel(at + Vector2(x + wave + 1.0, -h), tone)

## Dashes that creep slowly around the ring; still under Reduced Effects.
func _dashed_ring(centre: Vector2, radii: Vector2, colour: Color) -> void:
	var count := maxi(32, int(radii.x * 1.6))
	var shift := int(_clock * 6.0)
	for k in count:
		if (k + shift) % 6 >= 4:
			continue
		var angle := k * TAU / count
		var p := centre + Vector2(cos(angle) * radii.x, sin(angle) * radii.y)
		_pixel(p, colour)
		_pixel(p + Vector2(1, 0), colour)

func _ring(centre: Vector2, radii: Vector2, colour: Color) -> void:
	if colour.a <= 0.01:
		return
	var count := maxi(16, int(radii.x * 1.2))
	for k in count:
		var angle := k * TAU / count
		_pixel(centre + Vector2(cos(angle) * radii.x, sin(angle) * radii.y), colour)

func _ellipse(centre: Vector2, radii: Vector2, colour: Color) -> void:
	var points := PackedVector2Array()
	for k in 20:
		var angle := k * TAU / 20.0
		points.append(centre + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	draw_colored_polygon(points, colour)

func _pixel(p: Vector2, colour: Color) -> void:
	draw_rect(Rect2(p.floor(), Vector2.ONE), colour)
