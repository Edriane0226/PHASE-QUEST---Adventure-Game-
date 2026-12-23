shader_type canvas_item;
// Dissolves text into specks: progress 0 is whole, 1 is gone. The edge of the dissolve glows warm for a moment.
// The noise is read by position on screen, so glyphs of one label dissolve as one surface.
uniform sampler2D noise : repeat_enable, filter_nearest;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec4 edge_colour : source_color = vec4(1.0, 0.86, 0.55, 1.0);
varying vec2 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 colour = COLOR;
	// Whole pixels of noise, so the specks stay crisp in the pixel-art style.
	float n = texture(noise, floor(place / 2.0) * 2.0 / 128.0).r;
	float cut = progress * 1.08 - 0.04;
	if (n < cut) {
		discard;
	}
	if (progress > 0.0 && n < cut + 0.07) {
		colour.rgb = mix(colour.rgb, edge_colour.rgb, 0.85);
	}
	COLOR = colour;
}
