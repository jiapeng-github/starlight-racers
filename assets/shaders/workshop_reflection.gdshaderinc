// Art-directed broad area-light reflections, fixed in workshop world space.
// These compensate for area lights absent from the captured panorama (not ray tracing).
vec3 workshop_softboxes(vec3 r) {
    vec3 key = normalize(vec3(-3.0, 5.7, 2.0));
    vec3 fill = normalize(vec3(4.0, 3.7, -4.0));
    vec3 rim = normalize(vec3(-3.0, 2.7, -5.0));
    float a = pow(max(dot(r, key), 0.0), 12.0);
    float b = pow(max(dot(r, fill), 0.0), 18.0);
    float c = pow(max(dot(r, rim), 0.0), 16.0);
    return vec3(1.0,0.92,0.79)*a*0.72 + vec3(0.72,0.87,1.0)*b*0.55 + vec3(1.0,0.97,0.91)*c*0.36;
}
