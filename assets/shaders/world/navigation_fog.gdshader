shader_type canvas_item;
render_mode unshaded;
// The Hush. Each level is locked, open or revealed; the picture below a closed level is never shown.
// Everything is cut on whole art pixels and in flat tones from the palette.
uniform sampler2D owners : filter_nearest, repeat_disable;
uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform vec2 extent = vec2(21120.0, 10340.0);
uniform float top = -260.0;
uniform float owner_step = 13.0;
// 0 no level, 1 zone locked, 2 locked, 3 open, 4 revealed. Index 0 is the open sea.
uniform int levels[19];
uniform vec2 beacons[19];
uniform float clock = 0.0;
uniform float pulse = 0.0;
uniform vec2 player = vec2(0.0);
uniform int clearing = 0;
uniform float clear_radius = 0.0;
const vec3 MIST[5] = { vec3(0.914, 0.906, 0.859), vec3(0.761, 0.773, 0.733), vec3(0.627, 0.655, 0.631), vec3(0.494, 0.533, 0.525), vec3(0.373, 0.412, 0.451) };
const vec3 BANK[5] = { vec3(0.627, 0.655, 0.631), vec3(0.494, 0.533, 0.525), vec3(0.373, 0.412, 0.451), vec3(0.263, 0.290, 0.345), vec3(0.169, 0.184, 0.247) };
const vec3 TINT[3] = { vec3(0.302, 0.416, 0.580), vec3(0.122, 0.384, 0.278), vec3(0.322, 0.227, 0.612) };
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
		COLOR = vec4(near == 1 ? BANK[0] : MIST[0], 0.5);
	} else {
		vec3 data = texture(field, place(p)).rgb;
		float shade = data.b * 255.0 + (fine - 0.5) * 10.0;
		vec2 drift = vec2(floor(clock * 7.0), floor(clock * 3.0));
		float wisp = texture(noise, (p + drift) / vec2(1180.0, 520.0)).r + texture(noise, (p - drift * 0.6) / vec2(430.0, 230.0)).r * 0.5;
		// Water and sea, coast, then land by height.
		int tone = shade < 48.0 ? 1 : (shade < 78.0 ? 3 : (shade < 112.0 ? 2 : (shade < 168.0 ? 3 : 4)));
		if (state == 1) {
			// A locked land is one deep bank. Only its coast and its tallest mark show.
			tone = shade < 48.0 ? 1 : (shade < 78.0 ? 2 : 1);
		} else if (state == 3) {
			tone -= 1;
		}
		// Banks of mist: a lit body over a darker foot.
		if (wisp > 0.9) tone -= 1;
		else if (wisp > 0.87) tone += 1;
		if (wisp > 1.02) tone -= 1;
		tone = clamp(tone, 0, 4);
		vec3 colour = state == 1 ? BANK[tone] : MIST[tone];
		if (tone > 2 || state == 1) colour = mix(colour, TINT[(here - 1) / 6], 0.4 - (state == 1 ? 0.2 : 0.0));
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
			if (edge >= 22.0) {
				if (glow < 128.0 + pulse * 10.0) colour = GLOW;
				else if (glow < 158.0 + pulse * 18.0) colour = mix(colour, GLOW, 0.5);
				else if (glow < 196.0 + pulse * 26.0) colour = mix(colour, GLOW, 0.25);
			}
		}
		if (edge < 0.0) discard;
		if (edge < 10.0) alpha = 0.4;
		else if (edge < 22.0) alpha = 0.75;
		COLOR = vec4(colour, alpha);
	}
}
