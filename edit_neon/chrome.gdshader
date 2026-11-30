// 80s chrome lettering for a Label. The Label is set up with marker colours:
// white fill, near-black outline, pure-blue shadow; this shader turns the
// fill into a sky-to-sunset chrome gradient with a hard horizon line and a
// moving shine, the outline into deep ink, and the shadow into a neon glow.
shader_type canvas_item;
uniform float top = 0.0;
uniform float bottom = 100.0;
uniform float shine = -1.0;
uniform vec4 glow : source_color = vec4(1.0, 0.16, 0.84, 1.0);
varying vec2 lp;

void vertex() {
	lp = VERTEX;
}

void fragment() {
	vec4 m = COLOR;
	float a = m.a;
	if (m.b > 0.8 && m.r < 0.3) {
		COLOR = vec4(glow.rgb, a * 0.95);
	} else if (m.r < 0.3) {
		COLOR = vec4(0.06, 0.02, 0.14, a);
	} else {
		float y = clamp((lp.y - top) / (bottom - top), 0.0, 1.0);
		vec3 c;
		if (y < 0.52) {
			c = mix(vec3(0.62, 0.86, 1.0), vec3(1.0), smoothstep(0.0, 0.5, y));
		} else {
			float q = (y - 0.52) / 0.48;
			c = mix(vec3(0.22, 0.08, 0.38), vec3(1.0, 0.55, 0.82), smoothstep(0.0, 0.6, q));
			c = mix(c, vec3(1.0, 0.93, 0.7), smoothstep(0.6, 1.0, q));
		}
		c += vec3(1.0) * smoothstep(0.012, 0.0, abs(y - 0.52)) * 0.0;
		float s = (lp.x * 0.35 + lp.y - shine) / (bottom - top);
		c += vec3(1.0) * smoothstep(0.18, 0.0, abs(s)) * 0.85;
		COLOR = vec4(c, a);
	}
}
