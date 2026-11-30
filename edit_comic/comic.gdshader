// Comic-book backgrounds.
//   0  paper: warm newsprint with a faint dot screen
//   1  action lines: radial speed lines bursting from `center`
//   2  Ben-Day dots: big printed dots in col_b on col_a, swelling across the frame
//   3  zipatone stripes: diagonal hatching that slides
shader_type canvas_item;
uniform int mode = 0;
uniform float t = 0.0;
uniform vec4 col_a : source_color = vec4(1.0, 0.84, 0.04, 1.0);
uniform vec4 col_b : source_color = vec4(0.9, 0.22, 0.27, 1.0);
uniform vec2 center = vec2(0.5, 0.5);
uniform float dot_scale = 34.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 px = UV * vec2(1920.0, 1080.0);
	vec3 paper = vec3(0.97, 0.93, 0.84);
	vec3 c = paper;
	if (mode == 0) {
		vec2 g = px / 9.0;
		vec2 cell = fract(g) - 0.5;
		float d = step(length(cell), 0.18);
		c = mix(paper, col_a.rgb, d * 0.18);
	} else if (mode == 1) {
		vec2 d = UV - center;
		d.x *= 1920.0 / 1080.0;
		float a = atan(d.y, d.x);
		float lane = floor(a / 6.28318 * 140.0);
		float h = hash(vec2(lane, floor(t * 6.0)));
		float fr = fract(a / 6.28318 * 140.0);
		float width = 0.08 + 0.5 * h * h;
		float line = step(abs(fr - 0.5), width * 0.5);
		float r = length(d);
		float reach = 0.16 + 0.25 * hash(vec2(lane, 9.0));
		line *= smoothstep(reach, reach + 0.08, r);
		c = mix(col_a.rgb, vec3(0.07), line * step(0.35, h));
	} else if (mode == 2) {
		vec2 g = px / dot_scale;
		g.x += t * 0.6;
		vec2 cell = fract(g) - 0.5;
		float rr = mix(0.12, 0.42, clamp(UV.x * 0.6 + UV.y * 0.5, 0.0, 1.0));
		float aa = 1.5 / dot_scale;
		c = mix(col_a.rgb, col_b.rgb, smoothstep(rr + aa, rr - aa, length(cell)));
	} else {
		float s = step(0.5, fract((px.x + px.y) / 46.0 - t * 0.8));
		c = mix(col_a.rgb, col_b.rgb, s);
	}
	COLOR = vec4(c, 1.0);
}
