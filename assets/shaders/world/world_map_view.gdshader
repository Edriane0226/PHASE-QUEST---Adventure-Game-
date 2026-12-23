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
const vec3 SEA = vec3(0.451, 0.588, 0.741);
const vec3 WATER = vec3(0.184, 0.561, 0.651);
const vec3 TRAIL = vec3(0.741, 0.596, 0.439);
const vec3 LAND[3] = { vec3(0.784, 0.863, 0.918), vec3(0.553, 0.733, 0.361), vec3(0.627, 0.655, 0.631) };
const vec3 HIGH[3] = { vec3(0.988, 0.992, 0.961), vec3(0.839, 0.894, 0.537), vec3(0.914, 0.906, 0.859) };

vec2 cell_at(vec2 uv) {
	return floor(origin + (floor(uv * blocks) + 0.5) / blocks * span);
}

vec2 read(vec2 cell) {
	if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= map_size.x || cell.y >= map_size.y) return vec2(0.0);
	vec3 data = texture(map, (cell + 0.5) / map_size).rgb * 255.0;
	return floor(data.rg / vec2(owner_step, class_step) + 0.5);
}

void fragment() {
	if (round_mask && length(UV - vec2(0.5)) > 0.49) discard;
	vec2 cell = cell_at(UV);
	vec2 value = read(cell);
	int owner = int(value.x);
	int kind = int(value.y);
	vec3 colour = SEA;
	if (owner > 0) {
		int zone = (owner - 1) / 6;
		int state = levels[owner];
		bool land = kind > 1;
		vec2 step = max(vec2(1.0), span / blocks);
		vec2 right = cell_at(UV + vec2(1.0 / blocks.x, 0.0));
		vec2 down = cell_at(UV + vec2(0.0, 1.0 / blocks.y));
		bool coast = land && (read(right).y < 2.0 || read(down).y < 2.0 || read(cell - vec2(step.x, 0.0)).y < 2.0 || read(cell - vec2(0.0, step.y)).y < 2.0);
		bool border = read(right).x != value.x || read(down).x != value.x;
		if (state == 4) {
			colour = !land ? WATER : (kind == 7 ? TRAIL : (kind >= 4 ? HIGH[zone] : LAND[zone]));
			if (coast) colour *= 0.8;
		} else if (state == 3) {
			// Open: the shape in mist.
			colour = land ? vec3(0.627, 0.655, 0.631) : vec3(0.761, 0.773, 0.733);
			if (coast) colour = vec3(0.494, 0.533, 0.525);
		} else if (state == 2) {
			colour = land ? vec3(0.373, 0.412, 0.451) : vec3(0.494, 0.533, 0.525);
			if (coast) colour = vec3(0.627, 0.655, 0.631);
		} else {
			// A locked land is one dark shape.
			colour = vec3(0.169, 0.184, 0.247);
		}
		if (border && land && kind != 7 && state > 1) colour *= 0.86;
	}
	COLOR = vec4(colour, 1.0);
}
