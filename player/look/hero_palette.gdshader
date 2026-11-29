shader_type canvas_item;
// The hero's looks: `parts` stores a palette slot per pixel (red channel) and
// the look's colours live in `palette` (64x1). See tools/art/make_looks.py.
// The sprite's own texture is only a fallback; the shape comes from `parts`.

uniform sampler2D parts : filter_nearest;
uniform sampler2D palette : filter_nearest;

varying vec4 tint;

void vertex() {
	// Modulate (the hit flash, fades) arrives as the vertex colour.
	tint = COLOR;
}

void fragment() {
	vec4 idx = texture(parts, UV);
	int slot = int(idx.r * 255.0 + 0.5);
	vec3 c = texelFetch(palette, ivec2(slot, 0), 0).rgb;
	COLOR = vec4(c, idx.a) * tint;
}
