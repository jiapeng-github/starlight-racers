shader_type spatial;
render_mode cull_disabled;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 c=floor(p); vec2 f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(c),hash(c+vec2(1,0)),f.x),mix(hash(c+vec2(0,1)),hash(c+vec2(1,1)),f.x),f.y);
}
void fragment() {
	vec2 slab=vec2(UV.x,UV.y*1.15);
	slab.x+=mod(floor(slab.y),2.0)*.5;
	vec2 f=fract(slab);
	vec2 edge=min(f,1.0-f);
	vec2 aa=max(fwidth(slab),vec2(.001));
	float seam=1.0-min(smoothstep(.002,.009+aa.x,edge.x),smoothstep(.002,.009+aa.y,edge.y));
	float variance=(hash(floor(slab))-.5)*.027;
	float mottle=(noise(UV*3.1)*.65+noise(UV*8.3)*.35-.5)*.024;
	vec3 stone=vec3(.69,.655,.565)+variance+mottle;
	float fine=mix(.0,.006,1.0-clamp(length(aa)*3.0,0.0,1.0));
	stone+=(noise(UV*39.0)-.5)*fine;
	ALBEDO=mix(stone,vec3(.58,.54,.46),seam*.48);
	// Shallow slab bevels; derivative fade prevents distant normal sparkle.
	vec2 bevel=(1.0-smoothstep(vec2(.012),vec2(.045)+aa,edge))*sign(f-.5);
	float nearby=1.0-smoothstep(.02,.16,max(aa.x,aa.y));
	NORMAL_MAP=normalize(vec3(bevel.x*.10,-bevel.y*.10,1.0))*.5+.5;
	NORMAL_MAP_DEPTH=nearby*.45;
	ROUGHNESS=.74+(noise(UV*2.3)-.5)*.06;
}
