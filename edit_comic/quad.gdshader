// Shows a texture (video or cover art) only inside a comic panel's quad.
// p0..p3 are the panel corners in the node's 0-1 UV space, clockwise from
// top-left.
shader_type canvas_item;
uniform vec2 p0 = vec2(0.0, 0.0);
uniform vec2 p1 = vec2(1.0, 0.0);
uniform vec2 p2 = vec2(1.0, 1.0);
uniform vec2 p3 = vec2(0.0, 1.0);

float edge(vec2 a, vec2 b, vec2 p) {
	vec2 e = b - a;
	return (e.x * (p.y - a.y) - e.y * (p.x - a.x)) / length(e);
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float px = fwidth(UV.x) * 1.2;
	float d = min(min(edge(p0, p1, UV), edge(p1, p2, UV)), min(edge(p2, p3, UV), edge(p3, p0, UV)));
	COLOR = vec4(c.rgb, c.a * smoothstep(-px, px, d));
}
