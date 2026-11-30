// Final retro finish over the whole frame: chromatic fringe, scanlines,
// grain, vignette, plus a white flash amount driven by the timeline.
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float frame = 0.0;
uniform float flash = 0.0;
uniform float split = 1.6;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 o = (uv - 0.5) * split / vec2(1920.0, 1080.0) * 2.0;
	vec3 col;
	col.r = texture(screen, uv + o).r;
	col.g = texture(screen, uv).g;
	col.b = texture(screen, uv - o).b;
	float line = 0.93 + 0.07 * step(1.5, mod(FRAGCOORD.y, 3.0));
	col *= line;
	col += (hash(FRAGCOORD.xy + frame * 1.37) - 0.5) * 0.045;
	vec2 v = uv - 0.5;
	col *= 1.0 - 0.55 * dot(v, v) * 1.6;
	col = mix(col, vec3(1.0), flash);
	COLOR = vec4(col, 1.0);
}
