// Printed-comic finish over the whole frame: a slight cyan/magenta plate
// misregistration, newsprint grain and fibres, warm ink, a soft page
// vignette, and a white flash. Kept gentle so faces, text and the QR stay clean.
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float frame = 0.0;
uniform float flash = 0.0;
uniform float misreg = 0.6;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 o = vec2(1.2, 0.8) * misreg / vec2(1920.0, 1080.0);
	vec3 c;
	c.r = texture(screen, uv + o).r;
	c.g = texture(screen, uv).g;
	c.b = texture(screen, uv - o).b;
	float g = hash(floor(FRAGCOORD.xy / 2.0) + floor(frame / 3.0) * 0.37);
	c *= 0.98 + 0.024 * g;
	float fib = hash(vec2(floor(FRAGCOORD.y / 3.0), 3.0));
	c *= 1.0 - 0.012 * step(0.97, fib);
	c = mix(c, c * vec3(1.02, 0.99, 0.94), 0.8);
	vec2 v = uv - 0.5;
	c *= 1.0 - 0.16 * dot(v, v);
	c = mix(c, vec3(1.0), clamp(flash, 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
