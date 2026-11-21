shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float opacity = 0.35;
uniform float inner_radius = 0.72;
void fragment() {
    float distance_from_center = length((UV - vec2(0.5)) * 2.0);
    ALBEDO = vec3(0.12, 0.10, 0.075);
    ALPHA = (1.0 - smoothstep(inner_radius, 1.0, distance_from_center)) * opacity;
}
