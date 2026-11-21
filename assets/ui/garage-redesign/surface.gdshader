shader_type canvas_item;
render_mode unshaded;

uniform vec2 rect_size = vec2(200.0, 80.0);
uniform float bleed = 12.0;
uniform float radius = 24.0;
uniform vec4 top_color : source_color = vec4(1.0, 0.99, 0.96, 1.0);
uniform vec4 bottom_color : source_color = vec4(1.0, 0.96, 0.87, 1.0);
uniform vec4 edge_color : source_color = vec4(0.88, 0.69, 0.34, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 1.0, 0.98, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.75, 0.2, 0.0);
uniform vec4 shadow_color : source_color = vec4(0.32, 0.21, 0.12, 0.15);
uniform vec2 gradient_direction = vec2(0.0, 1.0);
uniform float edge_width = 1.2;
uniform float inner_width = 1.2;
uniform float hover_amount = 0.0;
uniform float pressed_amount = 0.0;
// 0: plain, 1: gold launch ribbon, 2: discreet panel star.
uniform int decoration = 0;

float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + vec2(r);
	return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

float star_shape(vec2 p, float r) {
	bool inside = false;
	vec2 previous = vec2(sin(-0.62831853), -cos(-0.62831853)) * (r * 0.44);
	for (int i = 0; i < 10; i++) {
		float angle = float(i) * 0.62831853;
		float magnitude = (i % 2 == 0) ? r : r * 0.44;
		vec2 current = vec2(sin(angle), -cos(angle)) * magnitude;
		if ((current.y > p.y) != (previous.y > p.y)) {
			float cross_x = (previous.x - current.x) * (p.y - current.y) / (previous.y - current.y) + current.x;
			if (p.x < cross_x) { inside = !inside; }
		}
		previous = current;
	}
	return inside ? 1.0 : 0.0;
}

void fragment() {
	vec2 dimensions = max(rect_size - vec2(bleed * 2.0), vec2(1.0));
	vec2 p = UV * rect_size;
	vec2 local = p - rect_size * 0.5;
	float r = min(radius, min(dimensions.x, dimensions.y) * 0.5);
	float d = rounded_box(local, dimensions * 0.5, r);
	float silhouette = 1.0 - smoothstep(-0.7, 0.7, d);
	vec2 uv = clamp((p - vec2(bleed)) / dimensions, vec2(0.0), vec2(1.0));
	float gradient = clamp(dot(uv, gradient_direction), 0.0, 1.0);
	vec4 fill = mix(top_color, bottom_color, gradient);
	fill.rgb = mix(fill.rgb, vec3(1.0), hover_amount * 0.08);
	fill.rgb *= 1.0 - pressed_amount * 0.08;
	// A broad soft highlight keeps the controls tactile without a strong plastic glare.
	fill.rgb += vec3(pow(1.0 - uv.y, 6.0) * 0.035);
	if (decoration == 1) {
		float motif_radius = dimensions.y * 0.39;
		float star = star_shape(local - vec2(-dimensions.x * 0.34, 0.0), motif_radius);
		float cell = max(15.0, dimensions.y * 0.28);
		vec2 checks = vec2(local.x + local.y * 0.45, local.y) / cell;
		float checker = mod(floor(checks.x) + floor(checks.y), 2.0);
		float ribbon = (1.0 - smoothstep(0.37, 0.60, uv.x)) * smoothstep(0.10, 0.27, uv.x);
		fill.rgb = mix(fill.rgb, vec3(1.0, 0.88, 0.38), star * 0.75);
		fill.rgb = mix(fill.rgb, vec3(0.94, 0.65, 0.08), checker * ribbon * 0.12);
	}
	if (decoration == 2) {
		float motif_radius = min(dimensions.x * 0.105, dimensions.y * 0.12);
		vec2 center = vec2(dimensions.x * 0.35, -dimensions.y * 0.5 + motif_radius * 1.6);
		float star = star_shape(local - center, motif_radius);
		fill.rgb = mix(fill.rgb, vec3(0.97, 0.86, 0.60), star * 0.15);
	}
	float edge = (1.0 - smoothstep(edge_width - 0.6, edge_width + 0.6, -d)) * silhouette;
	fill.rgb = mix(fill.rgb, edge_color.rgb, edge * edge_color.a);
	float inset = 3.2;
	float inner_d = rounded_box(local, max(vec2(0.5), dimensions * 0.5 - vec2(inset)), max(0.1, r - inset));
	float inner_line = 1.0 - smoothstep(inner_width * 0.5, inner_width * 0.5 + 0.8, abs(inner_d));
	fill.rgb = mix(fill.rgb, inner_color.rgb, inner_line * inner_color.a * silhouette);
	float shadow_d = rounded_box(local - vec2(0.0, 3.5), dimensions * 0.5, r);
	float shadow_alpha = exp(-max(shadow_d, 0.0) * 0.28) * shadow_color.a * (1.0 - silhouette);
	float glow_alpha = exp(-max(d, 0.0) * 0.32) * glow_color.a * (1.0 - silhouette);
	vec3 outer_rgb = mix(shadow_color.rgb, glow_color.rgb, glow_alpha / max(shadow_alpha + glow_alpha, 0.001));
	float outer_alpha = min(0.85, shadow_alpha + glow_alpha);
	COLOR = vec4(mix(outer_rgb, fill.rgb, silhouette), mix(outer_alpha, fill.a, silhouette));
}
