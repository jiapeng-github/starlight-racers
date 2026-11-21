shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.12, 0.65, 1.0, 1.0);
uniform float strength = 0.0;
uniform float phase = 0.0;
uniform bool halo = false;
void fragment() {
	float mask;
	if (halo) {
		float r = length(UV * 2.0 - 1.0);
		mask = pow(max(0.0, 1.0-r), 2.5) * 0.6;
	} else {
		float tail = pow(max(0.0, 1.0-UV.y), 0.65);
		float flow = 0.76 + 0.24*sin(UV.y*24.0-phase*30.0);
		mask = tail * flow;
	}
	ALBEDO = tint.rgb;
	ALPHA = mask * strength * tint.a * 0.78;
}
