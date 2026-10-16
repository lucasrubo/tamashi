#version 440

// Bolha da pílula: três triângulos girando dentro de um disco, colados por
// smooth-min (o "blur + contraste" do loader original), com aro e halo na
// cor de destaque. level (volume) acelera, deforma e acende.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float time;     // segundos
    float level;    // 0..1
    vec4 accent;
};

// Triângulo equilátero (SDF) centrado na origem.
float sdTri(vec2 p, float r)
{
    const float k = sqrt(3.0);
    p.x = abs(p.x) - r;
    p.y = p.y + r / k;
    if (p.x + k * p.y > 0.0)
        p = vec2(p.x - k * p.y, -k * p.x - p.y) / 2.0;
    p.x -= clamp(p.x, -2.0 * r, 0.0);
    return -length(p) * sign(p.y);
}

mat2 rot(float a)
{
    float c = cos(a), s = sin(a);
    return mat2(c, -s, s, c);
}

float smin(float a, float b, float k)
{
    float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
    return mix(b, a, h) - k * h * (1.0 - h);
}

void main()
{
    // Disco de raio 1 ocupa 72% do item; o resto é do halo.
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0 / 0.72;
    float r = length(p);
    float aa = 2.0 / 0.72 / 22.0 * 1.5; // ~1.5 px

    float spin = time * (0.9 + 2.6 * level);
    float wob = 0.10 + 0.38 * level;
    float d = sdTri(rot(spin) * (p - vec2(0.0, 0.06)), 0.44);
    d = smin(d, sdTri(rot(-spin * 1.3 + 2.1) * (p + wob * vec2(sin(time * 1.7), cos(time * 1.3))), 0.36), 0.35);
    d = smin(d, sdTri(rot(spin * 0.8 + 4.2) * (p - wob * vec2(cos(time * 1.1), sin(time * 1.9))), 0.30), 0.35);

    vec3 light = mix(accent.rgb, vec3(1.0), 0.45);
    vec3 dark = accent.rgb * 0.5;
    float vy = smoothstep(-0.7, 0.7, p.y);
    vec3 grad = mix(light, dark, vy);

    float inside = 1.0 - smoothstep(1.0 - aa, 1.0 + aa, r);
    float blob = (1.0 - smoothstep(-aa, aa, d)) * inside;
    float ring = (1.0 - smoothstep(0.0, aa * 1.5, abs(r - 0.98))) * 0.85;
    float halo = (1.0 - inside) * exp(-max(r - 1.0, 0.0) * (7.0 - 3.5 * level)) * (0.18 + 0.55 * level);

    // Pré-multiplicado, de trás para frente: halo, disco, formas, aro.
    vec4 c = vec4(accent.rgb * halo, halo);
    vec4 disc = vec4(grad, 1.0) * (inside * 0.22);
    c = disc + c * (1.0 - disc.a);
    vec4 shape = vec4(grad, 1.0) * blob;
    c = shape + c * (1.0 - shape.a);
    vec4 rim = vec4(grad, 1.0) * ring;
    c = rim + c * (1.0 - rim.a);
    fragColor = c * qt_Opacity;
}
