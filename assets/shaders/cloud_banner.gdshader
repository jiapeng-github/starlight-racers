shader_type spatial;
render_mode cull_disabled;
uniform float elapsed = 0.0;
uniform float movement = 1.0;
uniform vec4 banner_color : source_color = vec4(.12,.48,.58,1);
void vertex() {
	VERTEX.z += sin(VERTEX.y*2.6+elapsed*1.6)*.13*UV.y*movement;
}
void fragment() {
	vec2 p = UV-vec2(.5,.50);
	float star = step(abs(p.x)*.5+abs(p.y)*.9,.15);
	float border = step(UV.x,.045)+step(.955,UV.x)+step(.94,UV.y);
	ALBEDO = mix(banner_color.rgb,vec3(.95,.77,.40),clamp(star+border,0.,1.));
	ROUGHNESS = .85;
}
