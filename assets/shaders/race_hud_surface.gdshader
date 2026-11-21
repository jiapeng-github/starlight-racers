shader_type canvas_item;
render_mode unshaded;
uniform vec2 panel_size = vec2(128.0);
uniform float radius = 24.0;
uniform vec4 top_color : source_color = vec4(1.0, 0.996, 0.96, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.99, 0.93, 0.79, 1.0);
uniform vec4 edge_color : source_color = vec4(0.88, 0.70, 0.36, 1.0);
uniform float pressed = 0.0;
float rounded_box(vec2 p, vec2 half_size, float r) {
	vec2 q = abs(p) - half_size + r;
	return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}
void fragment() {
	vec2 p = UV * panel_size;
	vec2 center = panel_size * 0.5;
	float r = min(radius, min(panel_size.x, panel_size.y) * 0.5 - 4.0);
	float d = rounded_box(p - center + vec2(0.0, 2.0-pressed*2.0), center-vec2(3.0,5.0), r);
	float shadow = rounded_box(p-center-vec2(0.0,2.0),center-vec2(4.0,5.0),r);
	vec4 col = vec4(0.09,0.20,0.26,(1.0-smoothstep(-1.0,4.0,shadow))*0.26);
	float alpha = 1.0-smoothstep(-0.6,0.6,d);
	float t = clamp(UV.y,0.0,1.0);
	vec3 fill = mix(top_color.rgb,bottom_color.rgb,t);
	float rim = 1.0-smoothstep(-3.0,-2.0,d);
	fill = mix(edge_color.rgb,fill,rim);
	float inner_rim = smoothstep(-6.0,-5.0,d)*(1.0-smoothstep(-4.0,-3.0,d));
	fill = mix(fill,vec3(1.0,0.995,0.95),inner_rim*0.90);
	float sheen = exp(-pow((t-0.12)/0.16,2.0))*0.15*(1.0-pressed);
	fill = mix(fill,vec3(1.0),sheen*rim);
	col = mix(col,vec4(fill,mix(top_color.a,bottom_color.a,t)),alpha);
	COLOR = col;
}
