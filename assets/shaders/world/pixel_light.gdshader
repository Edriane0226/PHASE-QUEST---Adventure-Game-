shader_type canvas_item;
render_mode unshaded;
// ADV-07: the PX-03 light pass in the game (tools/art/pixel_v1/review/px03_light.gdshader, approved in PX-03).
// One pass over the finished world picture: an ambient colour and up to six lights in three hard bands with a
// wandering edge, on whole world pixels. The rectangle is drawn in world coordinates, so VERTEX is the world position.
// The same maths runs on Forward+ and on Compatibility (phones).
uniform sampler2D screen : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec3 ambient = vec3(1.0);
uniform vec4 place[6]; // x, y, radius, strength (0 = off)
uniform vec3 tint[6];
// ADV-07 step 3: cloud shadows drifting over open ground. 0 is none (indoors, Zone 3, Reduced Effects).
uniform float cloud_strength = 0.0;
uniform vec2 cloud_shift = vec2(0.0);
// No cloud shadow falls on the fog (navigation_fog.gdshader): only the open sea and revealed levels take one.
uniform bool fog_known = false;
uniform sampler2D fog_owners : filter_nearest, repeat_disable;
uniform int fog_levels[19];
uniform vec2 fog_extent = vec2(21120.0, 10340.0);
uniform float fog_top = -260.0;
uniform float fog_owner_step = 13.0;
varying vec2 world;

void vertex() { world = VERTEX; }

// Three bands (PX-03 approval). The edge wanders, so a pool of light does not look like a target.
float band(float r) {
	if (r < 0.36) return 1.0;
	if (r < 0.68) return 0.58;
	if (r < 1.0) return 0.24;
	return 0.0;
}

// A cloud's shadow: large soft shapes from a few slow waves, cut hard, with a one-step checker dither at the edge,
// on the 2:1 ground. Returns 1 in shadow, 0 in sun.
float cloud(vec2 p) {
	vec2 q = (p + cloud_shift) * vec2(1.0, 2.0);
	float n = sin(q.x * 0.0105 + sin(q.y * 0.013) * 1.7) + sin(q.y * 0.0091 - q.x * 0.0042 + 1.3) + 0.6 * sin((q.x + q.y) * 0.017);
	n /= 2.6;
	if (n > 0.42) return 1.0;
	if (n > 0.34 && mod(floor(p.x / 2.0) + floor(p.y), 2.0) < 1.0) return 1.0;
	return 0.0;
}

bool foggy(vec2 p) {
	if (!fog_known) return false;
	int state = fog_levels[int(texture(fog_owners, (p - vec2(0.0, fog_top)) / fog_extent).r * 255.0 / fog_owner_step + 0.5)];
	return state != 0 && state != 4;
}

void fragment() {
	vec2 p = floor(world) + 0.5;
	// The cloud dims the ambient only, so lights still shine in its shadow.
	float shadow = cloud_strength > 0.0 ? cloud(p) : 0.0;
	if (shadow > 0.0 && foggy(p)) shadow = 0.0;
	vec3 sum = ambient * (1.0 - 0.14 * cloud_strength * shadow);
	for (int i = 0; i < 6; i++) {
		if (place[i].w <= 0.0) continue;
		// The ground is seen at 2:1, so a round pool of light is twice as wide as high.
		// A light replaces the ambient colour band by band, so warm light stays warm on cold snow.
		vec2 d = ((floor(p / vec2(2.0, 1.0)) + 0.5) * vec2(2.0, 1.0) - place[i].xy) * vec2(1.0, 2.0);
		// PERF-01: the wander below is never more than 0.035 + 0.025 + 0.012 = 0.072, so from 1.08 radii out band()
		// is 0 and the mix leaves sum as it is. Skip the costly part there (most of the screen, on a phone).
		float reach = length(d) / max(place[i].z, 1.0);
		if (reach >= 1.08) continue;
		float turn = atan(d.y, d.x);
		float wander = sin(turn * 5.0 + float(i)) * 0.035 + sin(turn * 9.0 + float(i) * 2.0) * 0.025 + sin(turn * 17.0) * 0.012;
		float r = reach + wander;
		sum = mix(sum, max(sum, tint[i]) * vec3(1.0, 1.0, 0.0) + vec3(0.0, 0.0, tint[i].b), band(r) * place[i].w);
	}
	COLOR = vec4(texture(screen, SCREEN_UV).rgb * sum, 1.0);
}
