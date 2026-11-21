shader_type spatial;
render_mode cull_disabled;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment() {
	vec2 slab = vec2(UV.x,UV.y*1.35);
	slab.x += mod(floor(slab.y),2.0)*.5;
	vec2 cell = floor(slab);
	vec2 edge = min(fract(slab),1.0-fract(slab));
	vec2 aa = max(fwidth(slab),vec2(.002));
	float seam = 1.0-min(smoothstep(.002,.008+aa.x,edge.x),smoothstep(.002,.008+aa.y,edge.y));
	float variance = (hash(cell)-.5)*.055;
	vec3 stone = vec3(.72,.635,.50)+variance;
	float clouding = sin(UV.x*5.7+UV.y*.45)*sin(UV.y*2.0)*.008;
	ALBEDO = mix(stone+clouding,vec3(.53,.46,.35),seam*.40);
	ROUGHNESS = .78;
}
