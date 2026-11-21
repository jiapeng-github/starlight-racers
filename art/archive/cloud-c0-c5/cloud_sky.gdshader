shader_type sky;


uniform vec4 horizon : source_color = vec4(0.94, 0.87, 0.77, 1.0);
uniform vec4 zenith : source_color = vec4(0.33, 0.60, 0.81, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
    vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.0-2.0*f);
    return mix(mix(hash(i), hash(i+vec2(1,0)), f.x), mix(hash(i+vec2(0,1)), hash(i+vec2(1,1)), f.x), f.y);
}
void sky() {
    vec3 ray = normalize(EYEDIR);
    float height = smoothstep(-0.04, 0.24, ray.y);
    vec3 base = mix(horizon.rgb, zenith.rgb, height);
    vec2 cloud_uv = ray.xz / max(ray.y + 0.22, 0.1) * 2.2;
    float cloud = noise(cloud_uv) * 0.55 + noise(cloud_uv*2.1) * 0.28 + noise(cloud_uv*4.2) * 0.17;
    cloud = smoothstep(0.53, 0.74, cloud) * smoothstep(0.01, 0.13, ray.y) * (1.0-smoothstep(0.55, 0.9, ray.y));
    base = mix(base, mix(vec3(1.0,0.80,0.67),vec3(0.94,0.97,1.0),height), cloud*0.82);
    float sun = max(dot(ray, normalize(vec3(-0.65,0.18,-0.72))), 0.0);
    base += vec3(0.23,0.13,0.04) * pow(sun, 96.0);
    base = mix(base, vec3(1.0,0.93,0.73), smoothstep(0.9992,0.99965,sun));
    float below = 1.0 - smoothstep(-0.30, -0.015, ray.y);
    vec2 sea_uv = ray.xz / max(-ray.y, 0.08) * 1.6;
    float sea = noise(sea_uv)*0.65 + noise(sea_uv*2.8)*0.35;
    vec3 cloud_sea = mix(vec3(0.70,0.79,0.88), vec3(0.91,0.94,0.96), smoothstep(0.20,0.75,sea));
    COLOR = mix(base, cloud_sea, below);
}
