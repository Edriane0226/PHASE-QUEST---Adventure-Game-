shader_type canvas_item;
render_mode unshaded;
// Draws the baked world map. One map pixel is always a whole number of screen pixels.
uniform sampler2D map : filter_nearest, repeat_disable;
uniform int levels[19];
uniform float owner_step = 13.0;
uniform float class_step = 32.0;
uniform vec2 map_size = vec2(1056.0, 517.0);
// Map cell at the upper left corner, map cells across the rectangle, and blocks of screen pixels across it.
uniform vec2 origin = vec2(0.0);
uniform vec2 span = vec2(72.0);
uniform vec2 blocks = vec2(72.0);
uniform bool round_mask = false;
// The land shown in full colour, 0 to 2. The others step back. -1: all of them.
uniform int focus = -1;
const vec3 SEA = vec3(0.145, 0.427, 0.541);
const vec3 WAVE = vec3(0.227, 0.529, 0.627);
const vec3 SHALLOW = vec3(0.325, 0.667, 0.722);
const vec3 LAND[3] = { vec3(0.698, 0.800, 0.898), vec3(0.443, 0.639, 0.310), vec3(0.588, 0.620, 0.624) };
const vec3 HIGH[3] = { vec3(0.988, 0.992, 0.984), vec3(0.796, 0.878, 0.486), vec3(0.910, 0.902, 0.855) };
const vec3 TRAIL[3] = { vec3(0.604, 0.443, 0.318), vec3(0.957, 0.878, 0.651), vec3(0.686, 0.502, 0.329) };
const vec3 MIST = vec3(0.710, 0.761, 0.788);
const vec3 SHUT = vec3(0.337, 0.404, 0.475);
const vec3 DARK = vec3(0.180, 0.231, 0.318);

vec2 cell_at(vec2 uv) {
	return floor(origin + (floor(uv * blocks) + 0.5) / blocks * span);
}

vec2 read(vec2 cell) {
	if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= map_size.x || cell.y >= map_size.y) return vec2(0.0);
	vec3 data = texture(map, (cell + 0.5) / map_size).rgb * 255.0;
	return floor(data.rg / vec2(owner_step, class_step) + 0.5);
}

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	if (round_mask && length(UV - vec2(0.5)) > 0.49) discard;
	vec2 cell = cell_at(UV);
	vec2 value = read(cell);
	int owner = int(value.x);
	float kind = value.y;
	vec2 right = read(cell + vec2(1.0, 0.0));
	vec2 left = read(cell - vec2(1.0, 0.0));
	vec2 down = read(cell + vec2(0.0, 1.0));
	vec2 up = read(cell - vec2(0.0, 1.0));
	vec3 colour = SEA;
	int zone = max(owner - 1, 0) / 6;
	if (kind < 2.0) {
		// All water is one water: shallow by the shore, a few short waves further out.
		bool near = max(max(right.y, left.y), max(down.y, up.y)) > 1.0;
		vec2 wave = vec2(floor(cell.x / 5.0), cell.y);
		if (near) colour = SHALLOW;
		else if (mod(cell.y, 4.0) < 1.0 && chance(wave) < 0.10) colour = WAVE;
	} else {
		int state = levels[owner];
		bool coast = min(min(right.y, left.y), min(down.y, up.y)) < 2.0;
		if (state == 4) {
			float tall = clamp((kind - 2.0) / 4.0, 0.0, 1.0);
			colour = mix(LAND[zone], HIGH[zone], tall);
			if (kind > 6.5) {
				colour = TRAIL[zone];
			} else {
				// The foot of a ledge is dark, its upper rim is lit.
				if (down.y > 1.0 && down.y < kind) colour *= 0.72;
				else if (up.y > 1.0 && up.y < 7.0 && up.y < kind) colour = min(colour * 1.10, vec3(1.0));
				else {
					float speck = chance(cell);
					if (speck < 0.035) colour *= 0.88;
					else if (speck > 0.975) colour = min(colour * 1.09, vec3(1.0));
				}
			}
			if (coast) colour *= down.y < 2.0 ? 0.62 : 0.80;
		} else if (state == 3) {
			// Open: the shape in mist.
			colour = MIST * (mod(cell.x + cell.y * 2.0, 8.0) < 1.0 ? 0.94 : 1.0);
			if (coast) colour *= 0.72;
		} else {
			// Closed: a flat shape with slanting lines. A land that is still locked is darker.
			colour = state == 2 ? SHUT : DARK;
			if (mod(cell.x + cell.y, 6.0) < 1.0) colour *= 1.14;
			if (coast) colour *= state == 2 ? 1.35 : 1.5;
		}
		if (kind < 6.5 && state > 1 && (right.y > 1.0 && right.x != value.x || down.y > 1.0 && down.x != value.x)) colour *= 0.80;
		if (focus >= 0 && zone != focus) colour = mix(colour, SEA, 0.55);
	}
	COLOR = vec4(colour, 1.0);
}
