// VHS finish over the whole frame: chroma bleed, line wobble, a rolling
// tracking band, glitch slices on cuts, scanlines, tape noise, a purple
// grade, vignette, a white flash, and a CRT power-on squash.
// `clean` (0-1) calms everything for the end card so the QR code reads.
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float frame = 0.0;
uniform float flash = 0.0;
uniform float glitch = 0.0;
uniform float squash = 0.0;
uniform float track = 0.0;
uniform float noise_amt = 0.04;
uniform float clean = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	float k = 1.0 - clean;
	float sq = clamp(squash, 0.0, 1.0);
	if (sq > 0.0) {
		float sy = mix(1.0, 0.006, sq);
		float sx = mix(1.0, 0.85, sq * sq);
		uv = (uv - 0.5) / vec2(sx, sy) + 0.5;
	}
	float t = frame / 30.0;
	uv.x += k * 0.0011 * sin(uv.y * 38.0 + t * 5.0);
	float bandy = fract(t * 0.11 + 0.3);
	float band = smoothstep(0.035, 0.0, abs(uv.y - bandy)) * k * (0.35 + track);
	float row = floor(uv.y * 270.0);
	uv.x += band * 0.014 * (hash(vec2(row, frame)) - 0.5);
	if (glitch > 0.01) {
		float r = floor(uv.y * 22.0);
		float h = hash(vec2(r, floor(frame / 2.0)));
		if (h < glitch * 0.55) uv.x += (hash(vec2(r, frame)) - 0.5) * 0.14 * glitch;
	}
	float split = (0.0016 + 0.007 * glitch + 0.004 * band) * k + 0.0006;
	vec3 c;
	c.r = texture(screen, uv + vec2(split, 0.0)).r;
	c.g = texture(screen, uv).g;
	c.b = texture(screen, uv - vec2(split, 0.0)).b;
	if (uv.y < 0.0 || uv.y > 1.0 || uv.x < 0.0 || uv.x > 1.0) c = vec3(0.0);
	c += vec3(0.85, 0.9, 1.0) * sq * smoothstep(0.006, 0.0, abs(SCREEN_UV.y - 0.5));
	float line = 0.92 + 0.08 * step(1.5, mod(FRAGCOORD.y, 3.0));
	c *= mix(1.0, line, 0.5 + 0.5 * k);
	float n = hash(FRAGCOORD.xy + frame * 1.37);
	c += (n - 0.5) * (noise_amt * k + 0.012);
	c += band * 0.12 * n;
	c = c * vec3(1.03, 0.97, 1.06) + vec3(0.012, 0.0, 0.025) * k;
	vec2 v = SCREEN_UV - 0.5;
	c *= 1.0 - dot(v, v) * mix(0.35, 0.9, k);
	c = mix(c, vec3(1.0), clamp(flash, 0.0, 1.0));
	COLOR = vec4(c, 1.0);
}
