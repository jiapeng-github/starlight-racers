shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.12, 0.65, 1.0, 1.0);
uniform float strength = 0.0;
uniform float phase = 0.0;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = tint.rgb;
	ALPHA = pow(max(0.0, 1.0-r), 2.5) * 0.45 * strength;
}
