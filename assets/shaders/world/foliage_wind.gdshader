shader_type canvas_item;
// ADV-07 step 3: wind bends the foliage together. A gust travels across the world from left to right; where it
// passes, the upper part of a tree, reed or flower is drawn one whole pixel to the right. No rotation, no scaling,
// no blending: the art keeps its own pixels (plan section 6A, D8). The foot and the shadow (near the ground) stay.
uniform float wind_clock = 0.0; // seconds, stopped while the game is paused
uniform float strength = 0.0; // 0: still (Reduced Effects, indoors), 1: wind
const float LIFT = 10.0; // pixels above the foot where the bending starts
varying vec2 local;
varying float world_x;
varying vec4 tint;

void vertex() {
	local = VERTEX;
	world_x = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).x;
	tint = COLOR;
}

void fragment() {
	// The gust: a wave that moves right at about 60 world units a second; it bends for 40% of each cycle.
	float gust = step(0.2, sin(wind_clock * 1.6 - world_x * 0.026)) * strength;
	float bend = gust * step(local.y, -LIFT);
	COLOR = texture(TEXTURE, UV - vec2(TEXTURE_PIXEL_SIZE.x * bend, 0.0)) * tint;
}
