shader_type spatial;
render_mode cull_disabled;
varying vec3 snow_position;
varying vec3 snow_world_normal;

float snow_hash(vec3 p) {
	return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);
}
float snow_noise(vec3 p) {
	vec3 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(mix(snow_hash(i),snow_hash(i+vec3(1,0,0)),f.x),mix(snow_hash(i+vec3(0,1,0)),snow_hash(i+vec3(1,1,0)),f.x),f.y),mix(mix(snow_hash(i+vec3(0,0,1)),snow_hash(i+vec3(1,0,1)),f.x),mix(snow_hash(i+vec3(0,1,1)),snow_hash(i+vec3(1,1,1)),f.x),f.y),f.z);
}
void vertex() { snow_position=VERTEX; snow_world_normal=MODEL_NORMAL_MATRIX*NORMAL; }
void fragment() {
	// Broad wind-packed variation stays subordinate to the actual rounded mesh.
	// No noisy glitter that would sparkle or alias on a small phone screen.
	float drift=snow_noise(snow_position*vec3(.08,.14,.07));
	float grain=snow_noise(snow_position*.75);
	vec3 snow=mix(vec3(.79,.84,.94),vec3(.94,.94,.97),.30+drift*.50)+(grain-.5)*.012;
	// Snow settles on upward-facing shoulders, while steep flanks reveal blue
	// glacial rock. The rounded cornice carries an explicit snow mask in COLOR.
	float cover=max(COLOR.r,smoothstep(.25,.62,normalize(snow_world_normal).y+(drift-.5)*.18));
	vec3 glacier=mix(vec3(.10,.23,.34),vec3(.23,.43,.53),drift)+(grain-.5)*.028;
	ALBEDO=mix(glacier,snow,cover);
	// A very small diffuse lift keeps the overhanging snow underside legible;
	// the form and its cast shadows still come from the sculpted geometry.
	EMISSION=vec3(.035,.044,.060)*mix(.45,1.0,cover);
	ROUGHNESS=mix(.48,.84+grain*.07,cover);
	SPECULAR=.25;
}
