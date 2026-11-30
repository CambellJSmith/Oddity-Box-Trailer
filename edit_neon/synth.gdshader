// Neon backgrounds.
//   0  synthwave horizon: gradient sky with stars, a striped sun, and a
//      perspective neon grid floor rolling toward the viewer
//   1  warp: star streaks rushing out of the centre
//   2  panel: dark backdrop with a faint grid and slow diagonal scan bands
// `t` is the event time in seconds; `grid` is the neon line colour.
shader_type canvas_item;
uniform int mode = 0;
uniform float t = 0.0;
uniform vec4 grid : source_color = vec4(1.0, 0.16, 0.84, 1.0);
uniform vec4 sky_top : source_color = vec4(0.03, 0.01, 0.10, 1.0);
uniform vec4 sky_low : source_color = vec4(0.38, 0.05, 0.42, 1.0);
uniform vec4 sun_top : source_color = vec4(1.0, 0.86, 0.25, 1.0);
uniform vec4 sun_low : source_color = vec4(1.0, 0.16, 0.56, 1.0);
uniform float horizon = 0.58;
uniform float sun_rise = 1.0;
uniform float speed = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float stars(vec2 uv, float density) {
	vec2 g = uv * vec2(160.0, 90.0);
	vec2 id = floor(g);
	float h = hash(id);
	if (h > density) return 0.0;
	vec2 p = fract(g) - vec2(hash(id + 3.1), hash(id + 7.7));
	float tw = 0.6 + 0.4 * sin(t * 3.0 + h * 60.0);
	return smoothstep(0.08, 0.0, length(p)) * tw;
}

void fragment() {
	vec2 uv = UV;
	vec3 c = vec3(0.0);
	float aspect = 1920.0 / 1080.0;
	if (mode == 0) {
		if (uv.y < horizon) {
			float k = uv.y / horizon;
			c = mix(sky_top.rgb, sky_low.rgb, pow(k, 1.6));
			c += vec3(0.9, 0.85, 1.0) * stars(uv, 0.035) * (1.0 - k);
			// Sun: a disc sitting on the horizon, cut by widening bands.
			float r = 0.24;
			vec2 sc = vec2(0.5, horizon - r * 0.62 * sun_rise + (1.0 - sun_rise) * 0.2);
			vec2 d = uv - sc;
			d.x *= aspect;
			float disc = smoothstep(r, r - 0.004, length(d));
			float sy = (uv.y - (sc.y - r)) / (2.0 * r);
			vec3 sun = mix(sun_top.rgb, sun_low.rgb, clamp(sy, 0.0, 1.0));
			float band = 1.0;
			if (uv.y > sc.y - r * 0.15) {
				float f = fract((uv.y - sc.y) * 46.0 + t * 0.35);
				float thick = clamp((uv.y - sc.y + r * 0.15) / r, 0.0, 1.0) * 0.55;
				band = step(thick, f);
			}
			c = mix(c, sun, disc * band);
			c += sun_low.rgb * 0.35 * smoothstep(0.55, 0.0, length(d)) * (1.0 - disc * band);
		} else {
			float y = uv.y - horizon;
			float z = 0.12 / max(y, 0.0008);
			float x = (uv.x - 0.5) * z * 3.2;
			float zz = z + t * speed * 2.2;
			// Lines a constant ~2.5 px wide on screen (fwidth), with a soft glow.
			vec2 fw = fwidth(vec2(x, zz));
			float dx = abs(fract(x + 0.5) - 0.5) / max(fw.x, 1e-5);
			float dz = abs(fract(zz + 0.5) - 0.5) / max(fw.y, 1e-5);
			float lx = 1.0 - smoothstep(0.6, 1.6, dx);
			float lz = 1.0 - smoothstep(0.6, 1.6, dz);
			float gl = exp(-min(dx, dz) * 0.35) * 0.35;
			float line = max(max(lx, lz), gl);
			float fade = smoothstep(0.0, 0.25, y) * 0.85 + 0.15;
			c = vec3(0.02, 0.0, 0.06) + grid.rgb * line * fade * 1.2;
			c += grid.rgb * 0.45 * exp(-y * 18.0);
		}
		// Horizon glow line.
		c += grid.rgb * 0.9 * smoothstep(0.006, 0.0, abs(uv.y - horizon));
	} else if (mode == 1) {
		vec2 d = uv - 0.5;
		d.x *= aspect;
		float a = atan(d.y, d.x);
		float r = length(d);
		float lane = floor(a / 6.28318 * 220.0);
		float h = hash(vec2(lane, 1.0));
		float pos = fract(h * 13.0 + t * (0.6 + h * 1.4) * speed);
		float streak = smoothstep(0.08 + h * 0.1, 0.0, abs(r - pos * 1.2)) * step(0.55, h);
		c = mix(sky_top.rgb, sky_low.rgb * 0.6, r * 1.3);
		c += mix(vec3(1.0), grid.rgb, 0.5) * streak * r * 1.6;
		c += grid.rgb * 0.25 * smoothstep(0.6, 0.0, r);
	} else {
		vec2 px = uv * vec2(1920.0, 1080.0);
		c = mix(sky_top.rgb * 0.8, sky_top.rgb * 1.6 + vec3(0.02, 0.0, 0.04), uv.y);
		vec2 g = abs(fract(px / 80.0) - 0.5);
		float gl = smoothstep(0.47, 0.5, max(g.x, g.y));
		c += grid.rgb * gl * 0.13;
		float s = fract((px.x * 0.6 + px.y) / 700.0 - t * 0.25);
		c += grid.rgb * 0.06 * smoothstep(0.0, 0.5, s) * smoothstep(1.0, 0.5, s);
	}
	COLOR = vec4(c, 1.0);
}
