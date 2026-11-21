shader_type spatial;
render_mode shadows_disabled;
uniform sampler2D workshop_environment : filter_linear_mipmap;
#include "res://assets/shaders/workshop_reflection.gdshaderinc"
varying vec3 world_position;
void vertex() { world_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz; }
void fragment() {
    // Quiet stone variation; the car stays the highest-contrast part of the stage.
    float vein = sin(world_position.x*3.1 + world_position.z*1.5 + sin(world_position.z*2.8)*0.7);
    float line = pow(abs(vein),22.0);
    ALBEDO = mix(vec3(0.65,0.62,0.55),vec3(0.52,0.49,0.44),line*0.09);
    METALLIC = 0.10;
    ROUGHNESS = 0.19;
    SPECULAR = 0.60;
    CLEARCOAT = 0.45;
    vec3 direction = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW,NORMAL),0.0)).xyz);
    vec2 panorama_uv = vec2(atan(direction.z,direction.x)/6.2831853+0.5,acos(clamp(direction.y,-1.0,1.0))/3.14159265);
    vec3 environment = textureLod(workshop_environment,panorama_uv,3.0).rgb;
    EMISSION = vec3(0.045,0.04,0.03) + environment/(vec3(1.0)+environment)*0.18 + workshop_softboxes(direction)*0.22;
}
