#version 440

// Linha da pílula: uma onda fina que corre na horizontal; o volume (level)
// levanta a amplitude. Some nas pontas para não parecer cortada.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;     // segundos
    float level;    // 0..1
    vec4 accent;
    vec2 size;      // px
};

// Soma de senos (duas frequências) e a derivada, em px.
float wave(float x, out float slope)
{
    float amp = size.y * (0.05 + 0.40 * level);
    float k1 = 6.2831 * 1.6 / size.x, k2 = 6.2831 * 2.7 / size.x;
    float a = x * k1 - time * 5.0, b = x * k2 + time * 3.3;
    // Envelope: zero nas pontas, cheio no meio.
    float t = x / size.x;
    float env = sin(3.14159 * t);
    float denv = 3.14159 / size.x * cos(3.14159 * t);
    float s = 0.65 * sin(a) + 0.35 * sin(b);
    float ds = 0.65 * k1 * cos(a) + 0.35 * k2 * cos(b);
    slope = amp * (ds * env + s * denv);
    return size.y * 0.5 + amp * s * env;
}

void main()
{
    vec2 p = qt_TexCoord0 * size;
    float slope;
    float y = wave(p.x, slope);
    // Distância até a curva (aprox. de 1ª ordem), traço de ~1 px.
    float d = abs(p.y - y) / sqrt(1.0 + slope * slope);
    float line = 1.0 - smoothstep(0.35, 0.95, d);
    float glow = exp(-d * 1.4) * (0.06 + 0.18 * level);
    float fade = smoothstep(0.0, 0.18, qt_TexCoord0.x) * smoothstep(1.0, 0.82, qt_TexCoord0.x);
    vec3 light = mix(accent.rgb, vec3(1.0), 0.25);
    float a = max(line, glow) * fade;
    fragColor = vec4(light * a, a) * qt_Opacity;
}
