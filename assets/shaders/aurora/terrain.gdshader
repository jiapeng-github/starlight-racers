shader_type spatial;
render_mode cull_disabled;
varying vec3 local_position;
void vertex() { local_position=VERTEX; }
void fragment() {
	float drift = .5+.5*sin(local_position.x*.018+sin(local_position.z*.023)*1.2);
	float contour = sin(local_position.x*.09+sin(local_position.z*.07))*sin(local_position.z*.05)*.014;
	// Pearl snow with lavender hollows; actual warm key / blue fill provide
	// directional contrast instead of a full-screen saturation filter.
	ALBEDO = mix(vec3(.75,.79,.90),vec3(.91,.87,.88),drift*.42)+contour;
	ROUGHNESS = .88;
	SPECULAR = .24;
}
