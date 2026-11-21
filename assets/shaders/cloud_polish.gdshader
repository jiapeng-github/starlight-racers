shader_type spatial;
render_mode unshaded, cull_back;
varying vec3 world_normal;
varying vec3 world_position;
void vertex() {
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	world_position=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec3 n=normalize(world_normal);
	float up=smoothstep(-.6,.9,n.y);
	float sun=max(dot(n,normalize(vec3(-.5,.8,.3))),0.0);
	// Cool underplanes and warm crests remain restrained, even in the lower layer.
	vec3 shaded=mix(vec3(.56,.68,.80),vec3(.96,.955,.93),up);
	shaded+=vec3(.026,.017,.002)*sun;
	float far=smoothstep(160.0,680.0,distance(CAMERA_POSITION_WORLD,world_position));
	ALBEDO=mix(shaded,vec3(.77,.85,.91),far*.58);
}
