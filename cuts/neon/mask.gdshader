// Shows a video only inside a forward-leaning parallelogram (in the
// player's 0-1 UV space): rect = (x0, y0, x1, y1), slant = how far the top
// edge sits to the right of the bottom edge. Optional tint toward `tint`.
shader_type canvas_item;
uniform vec4 rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float slant = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_amt = 0.0;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float v = clamp((UV.y - rect.y) / max(rect.w - rect.y, 0.0001), 0.0, 1.0);
	float l = rect.x + slant * (1.0 - v);
	float r = rect.z - slant * v;
	float px = fwidth(UV.x) * 1.5;
	float inside = smoothstep(l - px, l + px, UV.x) * (1.0 - smoothstep(r - px, r + px, UV.x));
	inside *= step(rect.y, UV.y) * step(UV.y, rect.w);
	c.rgb = mix(c.rgb, c.rgb * tint.rgb, tint_amt);
	COLOR = vec4(c.rgb, c.a * inside);
}
