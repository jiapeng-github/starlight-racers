shader_type spatial;
uniform bool use_texture = true;
uniform vec4 base_tint : source_color = vec4(1.0);
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D workshop_environment : filter_linear_mipmap;
#include "res://assets/shaders/workshop_reflection.gdshaderinc"
void fragment() {
    // Saturated enamel with broad clearcoat reflections in the independent showroom.
    vec3 source = use_texture ? texture(paint, UV).rgb : base_tint.rgb;
    ALBEDO = source;
    METALLIC = 0.20;
    ROUGHNESS = 0.18;
    SPECULAR = 0.60;
    CLEARCOAT = 0.65;

    vec3 direction = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
    vec2 panorama_uv = vec2(atan(direction.z, direction.x) / 6.2831853 + 0.5, acos(clamp(direction.y,-1.0,1.0)) / 3.14159265);
    vec3 reflection = textureLod(workshop_environment, panorama_uv, 2.0).rgb;
    float edge = pow(1.0-clamp(dot(normalize(NORMAL), normalize(VIEW)),0.0,1.0), 3.0);
    EMISSION = (reflection / (vec3(1.0) + reflection)) * (0.09 + 0.40 * edge) + workshop_softboxes(direction)*0.96;
}
