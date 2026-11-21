shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
// Thin-shell approximation for the independent Compatibility showroom preview.
uniform vec3 tint : source_color = vec3(0.11, 0.23, 0.30);
uniform sampler2D workshop_environment : filter_linear_mipmap;
#include "res://assets/shaders/workshop_reflection.gdshaderinc"
void fragment() {
    float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
    float fresnel = pow(1.0 - facing, 3.0);
    ALBEDO = tint;
    METALLIC = 0.08;
    ROUGHNESS = 0.22;
    SPECULAR = 0.65;
    ALPHA = mix(0.82, 0.96, fresnel);
    vec3 direction = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
    vec2 panorama_uv = vec2(atan(direction.z, direction.x) / 6.2831853 + 0.5, acos(clamp(direction.y,-1.0,1.0)) / 3.14159265);
    vec3 reflection = textureLod(workshop_environment, panorama_uv, 2.0).rgb;
    float edge = pow(1.0-clamp(dot(normalize(NORMAL), normalize(VIEW)),0.0,1.0), 3.0);
    EMISSION = (reflection / (vec3(1.0) + reflection)) * (0.14 + 0.34 * edge) + workshop_softboxes(direction);
}
