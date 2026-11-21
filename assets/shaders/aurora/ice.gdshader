shader_type spatial;
render_mode cull_disabled;

// Opaque layered glacier ice. Smooth absorption and a slightly displaced inner
// layer suggest depth, while sparse frost fractures stay on the outer surface.
// This is a visual approximation of transmission: no screen/depth sampling,
// transparent sorting, extra light pass or screen-space refraction is required.
uniform vec4 deep_ice : source_color = vec4(0.018, 0.26, 0.62, 1.0);
uniform vec4 clear_ice : source_color = vec4(0.09, 0.93, 1.0, 1.0);
uniform vec4 frost_color : source_color = vec4(0.73, 0.98, 1.0, 1.0);
uniform float glow_strength : hint_range(0.0, 0.5) = 0.38;
uniform float fracture_scale : hint_range(0.1, 2.0) = 0.22;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}
float noise21(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float line_distance(vec2 p, vec2 a, vec2 b) {
	vec2 delta = b-a;
	return length(p-a-delta*clamp(dot(p-a,delta)/dot(delta,delta),0.0,1.0));
}

float frost_branches(vec2 p) {
	vec2 key = floor(p);
	vec2 q = fract(p);
	float seed = hash21(key);
	float rotation = hash21(key+vec2(2.6,9.1))*6.2831853;
	float scale = mix(.58,.95,hash21(key+vec2(13.4,27.1)));
	float branch = hash21(key+vec2(19.2,4.7));
	q -= vec2(.5);
	q = mat2(vec2(cos(rotation),sin(rotation)),vec2(-sin(rotation),cos(rotation)))*q/scale;
	q += vec2(.5);
	q.x += sin(q.y*7.0+seed*8.0)*.016;
	vec2 middle = vec2(.40+branch*.15,.43+branch*.09);
	vec2 start = vec2(.32,.16+branch*.13);
	vec2 end = vec2(.57+branch*.09,.75+branch*.13);
	float distance = min(line_distance(q,start,middle),line_distance(q,middle,end));
	distance = min(distance,line_distance(q,middle,mix(middle,vec2(.83,.58),.16+branch*.84)));
	vec2 fork = mix(start,middle,.48);
	distance = min(distance,line_distance(q,fork,mix(fork,vec2(.16,.42),.82-branch*.71)));
	float pixel = length(fwidth(p));
	float width = max(.0035,pixel*.38);
	// Rare small forks vary in angle, size and branch lengths. They stop before
	// cell edges; there is no polygon perimeter or repeating upright Y motif.
	// The far surface fades to the larger ice layers instead of a flickering net.
	return step(.85,seed)*mix(.35,.65,branch)*(1.0-smoothstep(width,width*1.8,distance))*(1.0-smoothstep(.04,.19,pixel));
}

void fragment() {
	// UV is measured in metres along and around the glacier. Colour never uses
	// a cell ID: adjoining polygons belong to one continuous body of ice.
	vec2 p = UV * fracture_scale;
	vec2 warp = vec2(noise21(p*.18+vec2(3.2,1.7)),noise21(p*.21+vec2(17.8,6.3)))-.5;
	float body = noise21(p*vec2(.46,.51)+warp*.75);
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float facing = clamp(abs(dot(n,v)),0.0,1.0);
	float edge = pow(1.0-facing,3.2);
	// A small virtual inner-layer offset changes with the view, independently
	// of the surface veins. It remains subtle enough not to look animated.
	vec2 inner_p = p*vec2(.87,1.12)+warp*1.35+(v.xy-n.xy)*.12;
	float inner = noise21(inner_p+vec2(6.8,24.6));
	float wisps = noise21(inner_p*1.9+vec2(14.2,3.1));
	float crystal = smoothstep(.46,.80,COLOR.r);
	float clarity = smoothstep(.18,.82,body*.50+inner*.50);
	// Unequal, elongated ice strata give the thick glacier a clear luminous
	// interior. They are broad soft layers, not hard vertex-colour facets.
	float layer_phase = dot(p,vec2(1.35,5.2))+warp.x*8.0+inner*3.8;
	float stratum = pow(.5+.5*sin(layer_phase),4.0);
	float secondary = pow(.5+.5*sin(layer_phase*.63+wisps*4.6),6.0);
	float light_layer = smoothstep(.29,.81,inner*.61+wisps*.39);
	float clear_layer = clamp(stratum*.72+secondary*.35,0.0,1.0)*(.5+light_layer*.5);
	float absorption = clamp(.22+clarity*.43+clear_layer*.27+crystal*.13+COLOR.b*.045,0.0,.92);
	vec3 blue = mix(deep_ice.rgb,clear_ice.rgb,absorption);
	blue = mix(blue,frost_color.rgb,clear_layer*light_layer*.085);
	float frost_seam = frost_branches(p*vec2(1.9,1.6)+warp*.25)*smoothstep(.29,.68,wisps);
	float frost = clamp(frost_seam*.52+COLOR.g*.16+edge*.13,0.0,.65);
	ALBEDO = mix(blue, frost_color.rgb, frost);
	ROUGHNESS = mix(.12,.29,body*.35+COLOR.g*.6+frost_seam*.55);
	SPECULAR = .70;
	METALLIC = 0.0;
	float trapped_light = light_layer*(.25+crystal*.42+COLOR.b*.14)+clear_layer*(.75+crystal*.24);
	EMISSION = deep_ice.rgb*.055
		+clear_ice.rgb*glow_strength*(.14+trapped_light+edge*.30)
		+frost_color.rgb*(frost_seam*.24+clear_layer*edge*.08+edge*.055);
}
