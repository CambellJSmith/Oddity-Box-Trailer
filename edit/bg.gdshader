// Animated retro backgrounds: 0 solid, 1 starburst, 2 halftone, 3 stripes,
// 4 checker. Colours a/b; `t` is the event time in seconds.
shader_type canvas_item;
uniform int mode = 1;
uniform vec4 col_a : source_color = vec4(1.0, 0.18, 0.53, 1.0);
uniform vec4 col_b : source_color = vec4(1.0, 0.82, 0.25, 1.0);
uniform float t = 0.0;
uniform float rays = 14.0;
uniform vec2 center = vec2(0.5, 0.5);
uniform float dot_scale = 26.0;

void fragment() {
	vec2 px = UV * vec2(1920.0, 1080.0);
	vec4 c = col_a;
	if (mode == 1) {
		vec2 d = UV - center;
		d.x *= 1920.0 / 1080.0;
		float a = atan(d.y, d.x) + t * 0.6;
		float s = step(0.5, fract(a / 6.28318 * rays));
		c = mix(col_a, col_b, s);
		c.rgb *= 1.0 - 0.35 * smoothstep(0.2, 1.1, length(d));
	} else if (mode == 2) {
		vec2 g = px / dot_scale;
		g.x += t * 0.8;
		vec2 cell = fract(g) - 0.5;
		float r = 0.18 + 0.22 * UV.y;
		c = mix(col_a, col_b, 1.0 - step(r, length(cell)));
	} else if (mode == 3) {
		float s = step(0.5, fract((px.x + px.y) / 90.0 - t * 1.2));
		c = mix(col_a, col_b, s);
	} else if (mode == 4) {
		vec2 g = floor((px + vec2(t * 120.0, 0.0)) / 120.0);
		c = mix(col_a, col_b, mod(g.x + g.y, 2.0));
	}
	COLOR = c;
}
