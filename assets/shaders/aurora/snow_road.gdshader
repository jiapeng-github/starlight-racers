shader_type spatial;
render_mode cull_disabled;
uniform float marker_spacing = 29.1;
uniform float marker_offset = 3.6375;
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p) {
	vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),f.x),f.y);
}
void fragment() {
	float grain = noise(vec2(UV.x*38.0,UV.y*5.0));
	float broad = noise(vec2(UV.x*7.0,UV.y*.36));
	float shoulder = smoothstep(.32,.49,abs(UV.x-.5));
	vec2 lane_distance = (vec2(UV.x)-vec2(.33,.67))/.065;
	float lanes = exp(-lane_distance.x*lane_distance.x)+exp(-lane_distance.y*lane_distance.y);
	// Blue compressed snow and pale brushed ridges, with a matte snow shoulder.
	float brush = noise(vec2(UV.x*215.0+sin(UV.y*.6)*.6,UV.y*.4));
	brush = smoothstep(.45,.82,brush)*(.35+.65*broad);
	vec3 packed = mix(vec3(.38,.54,.74),vec3(.61,.73,.86),broad*.68+grain*.16);
	packed += vec3(.025,.030,.035)*brush;
	packed -= lanes*vec3(.018,.020,.022);
	vec3 snow = mix(packed,vec3(.87,.89,.95),shoulder*.85);
	// Emissive guardrail inserts are spaced along arc length. Their soft warm
	// pools belong to the road material, not extra lights or road markings.
	float phase = mod(UV.y*5.0-marker_offset+marker_spacing*.5,marker_spacing)-marker_spacing*.5;
	// Squaring explicitly also handles the negative half of each light pool on
	// GLES implementations where pow(negative, 2.0) has undefined results.
	float along_pool = phase/5.5;
	float across_pool = (1.0-abs(UV.x-.5)*2.0)/.26;
	float pool = exp(-along_pool*along_pool)*exp(-across_pool*across_pool);
	ALBEDO = mix(snow,vec3(.95,.66,.30),pool*.46);
	EMISSION = vec3(.30,.125,.015)*pool*.58;
	ROUGHNESS = mix(.56,.87,shoulder)-lanes*.035+grain*.035;
	SPECULAR = .38;
}
