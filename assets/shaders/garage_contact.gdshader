shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
void fragment() {
    vec2 p = (UV - vec2(0.5)) * 2.0;
    float soft = 1.0 - smoothstep(0.3, 1.0, length(p));
    ALBEDO = vec3(0.16, 0.20, 0.22);
    ALPHA = soft * 0.30;
}
