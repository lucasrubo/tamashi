#version 440

// Moldura + ilha como um único campo de distância (SDF).
// Moldura = tela menos um retângulo interno arredondado; a ilha é um
// retângulo arredondado preso ao topo. O smooth union entre os dois cria
// as curvas côncavas de encaixe.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;          // px lógicos
    float thickness;
    float radius;
    float smoothing;
    vec4 island;        // x, y, w, h
    float islandRadius;
    vec4 color;
    // Borda da notificação: um traço vermelho no contorno perto da ilha.
    vec4 glowColor;
    float glow;         // intensidade (0 = apagada)
    float glowSpread;   // 0..1: o traço cresce do centro da ilha para os lados
    float glowReach;    // quanto passa da ilha, ao longo da moldura (px)
};

float sdRoundBox(vec2 p, vec2 halfSize, float r)
{
    r = min(r, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + r;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float smoothUnion(float a, float b, float k)
{
    if (k <= 0.0)
        return min(a, b);
    float h = max(k - abs(a - b), 0.0) / k;
    return min(a, b) - h * h * k * 0.25;
}

void main()
{
    vec2 p = qt_TexCoord0 * size;

    float inner = sdRoundBox(p - size * 0.5, size * 0.5 - vec2(thickness), radius);
    float frame = -inner;

    vec2 islandHalf = island.zw * 0.5;
    float isl = sdRoundBox(p - (island.xy + islandHalf), islandHalf, islandRadius);

    float d = smoothUnion(frame, isl, smoothing);
    float aa = max(fwidth(d), 1e-4);
    float a = clamp(0.5 - d / aa, 0.0, 1.0);

    vec4 base = color * a;
    if (glow > 0.0) {
        // Só o contorno perto da ilha: até glowReach além da caixa dela,
        // e dentro de um raio que cresce com glowSpread (a explosão abre).
        vec2 c = island.xy + islandHalf;
        float near = 1.0 - smoothstep(glowReach * 0.5, glowReach, max(isl, 0.0));
        float r = glowSpread * (max(islandHalf.x, islandHalf.y) + glowReach + 16.0);
        float open = 1.0 - smoothstep(r - 16.0, r, length(p - c));
        // Traço fino logo dentro da borda e um halo curto para fora.
        float line = exp(-pow((d + 1.0) / 1.1, 2.0));
        float halo = d > 0.0 ? exp(-d / 4.0) * 0.55 : 0.0;
        float g = clamp((line + halo) * near * open * glow, 0.0, 1.0);
        base = mix(base, vec4(glowColor.rgb, 1.0), g);
    }
    fragColor = base * qt_Opacity;
}
