shader_type canvas_item;
uniform vec2 rect_size = vec2(320.0,180.0);
uniform float radius = 18.0;
varying vec2 local_position;
void vertex() { local_position = VERTEX; }
void fragment() {
    vec4 source = COLOR;
    vec2 q = abs(local_position - rect_size * 0.5) - (rect_size * 0.5 - radius);
    float distance_to_edge = length(max(q,vec2(0.0))) + min(max(q.x,q.y),0.0) - radius;
    source.a *= 1.0 - smoothstep(-1.0,0.0,distance_to_edge);
    COLOR = source;
}
