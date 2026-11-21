shader_type spatial;
render_mode cull_disabled;

uniform float elapsed = 0.0;

void fragment() {
    float streak = sin(UV.x*38.0 + sin(UV.y*12.0 - elapsed*2.0)*0.8);
    float foam = smoothstep(0.52,0.92,sin(UV.y*75.0 - elapsed*7.5 + UV.x*9.0));
    float edge = smoothstep(0.0,0.12,UV.x)*(1.0-smoothstep(0.88,1.0,UV.x));
    vec3 deep = vec3(0.23,0.56,0.67);
    vec3 light = vec3(0.70,0.89,0.91);
    ALBEDO = mix(light, mix(deep, light, 0.52 + streak*0.16 + foam*0.22), edge);
    ROUGHNESS = 0.58;
    METALLIC = 0.0;
    EMISSION = ALBEDO*0.06;
}
