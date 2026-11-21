shader_type sky;
// Static review views can compare geometry under the same aurora phase.
// Normal gameplay leaves this negative, so the curtains drift with real shader time.
uniform float preview_time = -1.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

vec3 curtain(float azimuth, float elevation, float time, float layer) {
	float drift = time * .009;
	// Integer azimuth frequencies close across the atan seam.
	// Keep the low sweep inside the normal chase camera's visible sky. Each
	// ribbon takes its own path, so three layers do not become parallel stripes.
	float base = .128 + layer * .052
		+ sin(azimuth * (2.0 + layer) + drift + layer * 1.9) * .068
		+ sin(azimuth * 5.0 - drift * .7 + layer * 2.3) * .030
		+ sin(azimuth * 11.0 + drift * .8 + layer * 2.2) * .013;
	float fold_phase = azimuth
		+ sin(elevation * 12.0 + azimuth * 3.0 + layer) * .042
		+ sin(azimuth * 7.0 + drift) * .015;
	// Broad folds carry the light; finer fibres add texture without the dark,
	// evenly spaced picket-fence gaps of the previous curtain.
	float folds = .63 + .19 * sin(fold_phase * 29.0 + layer * 4.0 + time * .021)
		+ .12 * sin(fold_phase * 61.0 - time * .014)
		+ .06 * sin(fold_phase * 137.0 + time * .009);
	float rise = elevation - base;
	float hem_distance = rise / .018;
	float hem = exp(-hem_distance * hem_distance);
	float glow_distance = rise / .065;
	float glow = exp(-glow_distance * glow_distance);
	float height = .105 + layer * .014 + .026 * sin(fold_phase * 17.0 + layer * 2.1);
	float veil = smoothstep(-.010, .018, rise) * exp(-max(rise, 0.0) / height);
	float upper_fade = 1.0 - smoothstep(.17, .36, rise);
	float opening = .58 + .42 * (.5 + .5 * sin(azimuth * 3.0 + layer * 2.3));
	float strength = (hem * .24 + glow * .15 + veil * folds * 1.10) * upper_fade * opening;
	vec3 mint = vec3(.13, 1.00, .52);
	vec3 cyan = vec3(.06, .68, 1.00);
	vec3 violet = vec3(.83, .14, .90);
	vec3 lower_tint = mix(mint, cyan, smoothstep(.0, 1.0, layer));
	lower_tint = mix(lower_tint, violet, smoothstep(1.0, 2.0, layer));
	vec3 tint = mix(lower_tint, violet, smoothstep(.050, .24, rise) * .65);
	return tint * strength;
}

void sky() {
	vec3 ray = normalize(EYEDIR);
	float elevation = ray.y;
	float azimuth = atan(ray.z, ray.x);
	// Three separate twilight layers avoid an additive magenta stripe. Their
	// brightness falls toward the zenith: peach-gold, pale rose, then indigo.
	// The same inexpensive gradient supplies the cubemap's snow reflections.
	vec3 color = mix(vec3(.88, .57, .48), vec3(.44, .36, .58), smoothstep(-.025, .055, elevation));
	// Confine the peach to the horizon; the lower hemisphere stays lavender
	// instead of becoming a solid orange fill in gaps between mountain ridges.
	color = mix(vec3(.42, .40, .56), color, smoothstep(-.14, -.045, elevation));
	color = mix(color, vec3(.065, .090, .25), smoothstep(.050, .29, elevation));
	color = mix(color, vec3(.018, .045, .17), smoothstep(.35, .85, elevation));
	if (!AT_CUBEMAP_PASS) {
		float time = preview_time >= 0.0 ? preview_time : TIME;
		vec3 aurora = curtain(azimuth, elevation, time, 0.0)
			+ curtain(azimuth, elevation, time, 1.0) * .92
			+ curtain(azimuth, elevation, time, 2.0) * .86;
		color += aurora * smoothstep(.015, .065, elevation);
		// Jittered sparse pinpoints avoid visible rows and oversized star sprites.
		vec2 grid = vec2((azimuth + 3.14159265359) / TAU * 420.0, elevation * 260.0);
		vec2 cell = floor(grid);
		vec2 star_at = vec2(hash(cell + 7.1), hash(cell + 23.8)) * .74 + .13;
		vec2 pin = fract(grid) - star_at;
		float star = step(.966, hash(cell)) * exp(-dot(pin, pin) * 260.0);
		color += star * smoothstep(.035, .20, elevation) * vec3(.58, .66, .82);
		float moon = dot(ray, normalize(vec3(-.5, .38, -.7)));
		color += pow(max(moon, 0.0), 128.0) * vec3(.035, .055, .09);
		color = mix(color, vec3(.77, .86, 1.0), smoothstep(.99970, .99984, moon));
	}
	COLOR = color;
}
