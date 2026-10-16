#version 440

// Som na bolha ao lado da ilha: três triângulos girando, colados por
// smooth-min (o "blur + contraste" do loader original), na cor de destaque.
// O disco é a própria bolha (desenhada pela moldura): aqui só as formas.
// level (volume) acelera e deforma.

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
    // Disco de raio 1 ocupa o item todo.
    vec2 p = (qt_TexCoord0 - 0.5) * 2.0;
    float r = length(p);
    float aa = fwidth(r); // ~1 px

    // Giro contínuo e calmo; o som soma velocidade e afasta as formas do
    // centro (mais "gosma"), sem trancos.
    float spin = time * (0.25 + 0.45 * level);
    float wob = 0.06 + 0.16 * level;
    float d = sdTri(rot(spin) * p, 0.40);
    d = smin(d, sdTri(rot(-spin * 1.25 + 2.1) * (p + wob * vec2(sin(time * 0.45), cos(time * 0.35))), 0.34), 0.45);
    d = smin(d, sdTri(rot(spin * 0.75 + 4.2) * (p - wob * vec2(cos(time * 0.3), sin(time * 0.55))), 0.30), 0.45);
    // Cantos arredondados: a bolha fica mole, não pontuda.
    d -= 0.06;

    vec3 light = mix(accent.rgb, vec3(1.0), 0.35);
    vec3 dark = accent.rgb * 0.55;
    vec3 grad = mix(light, dark, smoothstep(-0.8, 0.8, p.y));

    float inside = 1.0 - smoothstep(1.0 - aa, 1.0, r);
    float blob = (1.0 - smoothstep(-aa, aa, d)) * inside;

    // Pré-multiplicado.
    fragColor = vec4(grad, 1.0) * blob * qt_Opacity;
}
