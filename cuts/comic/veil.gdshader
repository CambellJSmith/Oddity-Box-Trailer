// Page veil for the panel-to-panel camera: covers everything but the focused
// panel's quad (p0..p3, page pixels, clockwise from top-left) with plain
// newsprint so neighbouring panels and the banner don't peek into frame.
// The rect spans 3x the page (offset by one page) to cover the desk too.
shader_type canvas_item;
uniform vec2 p0;
uniform vec2 p1;
uniform vec2 p2;
uniform vec2 p3;
uniform float amount = 0.0;
uniform vec4 tint : source_color = vec4(1.0, 0.84, 0.04, 1.0);

float edge(vec2 a, vec2 b, vec2 p) {
	vec2 e = b - a;
	return (e.x * (p.y - a.y) - e.y * (p.x - a.x)) / length(e);
}

void fragment() {
	vec2 px = UV * vec2(5760.0, 3240.0) - vec2(1920.0, 1080.0);
	float d = min(min(edge(p0, p1, px), edge(p1, p2, px)), min(edge(p2, p3, px), edge(p3, p0, px)));
	float inside = smoothstep(-1.0, 1.0, d);
	vec3 paper = vec3(0.97, 0.93, 0.84);
	vec2 cell = fract(px / 9.0) - 0.5;
	vec3 c = mix(paper, tint.rgb, step(length(cell), 0.18) * 0.18);
	COLOR = vec4(c, amount * (1.0 - inside));
}
