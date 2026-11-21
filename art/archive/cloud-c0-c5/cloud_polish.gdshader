shader_type spatial;
render_mode unshaded, cull_back;
varying vec3 world_normal;
varying vec3 world_position;
void vertex() {
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	world_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	float up = smoothstep(-0.55,0.85,normalize(world_normal).y);
	float sun = max(dot(normalize(world_normal),normalize(vec3(-0.5,0.8,0.3))),0.0);
	vec3 shaded = mix(vec3(.64,.75,.85),vec3(.98,.965,.93),up);
	shaded += vec3(.035,.025,.006)*sun;
	float far = smoothstep(190.0,780.0,distance(CAMERA_POSITION_WORLD,world_position));
	ALBEDO = mix(shaded,vec3(.80,.865,.92),far*.48);
}
