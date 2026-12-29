shader_type canvas_item;
render_mode unshaded;
// The Hush. Each level is locked, open or revealed; the picture below a closed level is never shown.
// Everything is cut on whole art pixels and in flat tones.
// Plain, still fog (24 December 2026, the user's wish): nothing drifts or pulses, and no land shapes or patches show in
// it. Only the clearing around the explorer and the roll-back from a woken beacon change it.
uniform sampler2D owners : filter_nearest, repeat_disable;
uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 extent = vec2(21120.0, 10340.0);
uniform float top = -260.0;
uniform float owner_step = 13.0;
// 0 no level, 1 zone locked, 2 locked, 3 open, 4 revealed. Index 0 is the open sea.
uniform int levels[19];
uniform vec2 beacons[19];
uniform vec2 player = vec2(0.0);
uniform int clearing = 0;
uniform float clear_radius = 0.0;
// The fog, from its lightest to its darkest. A locked land is the same fog, deeper.
const vec3 MIST[2] = { vec3(0.878, 0.906, 0.929), vec3(0.827, 0.863, 0.898) };
const vec3 BANK[2] = { vec3(0.722, 0.769, 0.827), vec3(0.671, 0.725, 0.792) };
const vec3 GLOW = vec3(1.0, 0.941, 0.639);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

vec2 place(vec2 p) {
	return (p - vec2(0.0, top)) / extent;
}

int owner_of(vec2 p) {
	return int(texture(owners, place(p)).r * 255.0 / owner_step + 0.5);
}

void fragment() {
	vec2 p = floor(at) + 0.5;
	float slow = texture(noise, p / vec2(760.0, 420.0)).r;
	float fine = texture(noise, p.yx / vec2(310.0, 520.0) + vec2(0.37, 0.11)).r;
	vec2 wander = vec2(slow, fine) - 0.5;
	int here = owner_of(p + wander * vec2(80.0, 44.0));
	int state = levels[here];
	if (state == 0 || state == 4 || p.y > top + extent.y) {
		// Wisps reach out of a closed level.
		int near = levels[owner_of(p + wander * vec2(330.0, 190.0))];
		if (state == 0 || near == 0 || near == 4) {
			discard;
		}
		COLOR = vec4(near == 1 ? BANK[0] : MIST[0], 0.45);
	} else {
		vec3 data = texture(field, place(p)).rgb;
		// Broad and very soft: the steps are too close together to show as patches.
		float depth = floor(smoothstep(0.25, 0.75, texture(noise, p / vec2(2600.0, 1300.0)).r) * 16.0) / 16.0;
		vec3 colour = state == 1 ? mix(BANK[0], BANK[1], depth) : mix(MIST[0], MIST[1], depth);
		float alpha = 1.0;
		// Open level: a lane from the border to the beacon and a circle around the explorer.
		// Waking level: the fog rolls back from the beacon.
		float edge = 1000.0;
		float rough = (slow - 0.5) * 34.0 + (fine - 0.5) * 18.0;
		if (state == 3) {
			vec2 away = (p - player) * vec2(1.0, 1.5);
			edge = min(length(away) - 118.0, (1.0 - data.g) * 160.0 - 74.0 + (data.g < 0.02 ? 900.0 : 0.0)) + rough;
			vec2 lamp = (p - beacons[here]) * vec2(1.0, 1.35);
			float light = length(lamp) + rough * 0.6;
			edge = min(edge, light - 96.0);
			if (here == clearing) edge = min(edge, length(lamp) - clear_radius + rough);
			// The lamp lights the mist itself, never the clear ground in front of it.
			float glow = light + (slow - 0.5) * 60.0;
			if (edge >= 40.0) {
				if (glow < 128.0) colour = mix(colour, GLOW, 0.45);
				else if (glow < 158.0) colour = mix(colour, GLOW, 0.28);
				else if (glow < 196.0) colour = mix(colour, GLOW, 0.12);
			}
		}
		// The fog thins out in five steps.
		if (edge < 0.0) discard;
		alpha = min(1.0, (floor(edge / 10.0) + 1.0) * 0.2);
		COLOR = vec4(colour, alpha);
	}
}
