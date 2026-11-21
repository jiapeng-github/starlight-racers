shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Thin-shell approximation for the independent Compatibility showroom preview.
uniform vec3 tint : source_color = vec3(0.18, 0.32, 0.40);
void fragment() {
    float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
    float fresnel = pow(1.0 - facing, 3.0);
    ALBEDO = tint;
    METALLIC = 0.08;
    ROUGHNESS = 0.14;
    SPECULAR = 0.65;
    ALPHA = mix(0.28, 0.78, fresnel);
}
