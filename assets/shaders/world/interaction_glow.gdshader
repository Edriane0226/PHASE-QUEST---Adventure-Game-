shader_type canvas_item;
render_mode unshaded;
// The glow round the object the explorer can use now (Scripts/World/Runtime/interaction_glow.gd): three hard rings, each
// one art pixel wide and fainter than the one inside it, and a light wash over the object itself.
// The picture is one cell of a sheet, so nothing outside "cell" (its corners in the texture) is read.
uniform vec4 cell;
// One world unit, in the texture's own coordinates.
uniform vec2 unit;
uniform vec4 glow : source_color = vec4(1.0, 0.85, 0.36, 1.0);
uniform float strength = 1.0;

float solid(sampler2D picture, vec2 at) {
	vec2 inside = step(cell.xy, at) * step(at, cell.zw);
	return inside.x * inside.y * step(0.5, textureLod(picture, at, 0.0).a);
}

float four(sampler2D picture, vec2 at, vec2 by) {
	vec2 turned = vec2(-by.y, by.x);
	return max(max(solid(picture, at + by * unit), solid(picture, at - by * unit)),
			max(solid(picture, at + turned * unit), solid(picture, at - turned * unit)));
}

void fragment() {
	vec2 at = (floor((UV - cell.xy) / unit) + 0.5) * unit + cell.xy;
	float self_solid = solid(TEXTURE, at);
	float near = four(TEXTURE, at, vec2(1.0, 0.0));
	float middle = max(four(TEXTURE, at, vec2(1.0, 1.0)), four(TEXTURE, at, vec2(2.0, 0.0)));
	float far = max(four(TEXTURE, at, vec2(3.0, 0.0)), max(four(TEXTURE, at, vec2(2.0, 1.0)), four(TEXTURE, at, vec2(1.0, 2.0))));
	float ring = max(near, max(middle * 0.7, far * 0.35));
	COLOR = vec4(glow.rgb, glow.a * strength * mix(ring, 0.12, self_solid));
}
