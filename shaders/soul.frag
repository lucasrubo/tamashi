#version 440

// O disco suave de cada partícula, como o do zip com gl_PointCoord; a saída é
// pré-multiplicada (a luz soma: blend One, One).

layout(location = 0) in vec3 vColor;
layout(location = 1) in float vAlpha;
layout(location = 2) in vec2 vCorner;

layout(location = 0) out vec4 fragColor;

void main() {
    vec2 c = vCorner * 0.5;
    float d2 = dot(c, c) * 4.0;
    if (d2 > 1.0) discard;
    // Como no zip, onde o alpha de cada partícula satura em 1 antes do blend.
    float a = min(1.0, exp(-d2 * 3.0) * (1.0 - d2) * vAlpha);
    fragColor = vec4(vColor * a, a);
}
