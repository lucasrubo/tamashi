#version 440

// Aro da ilha flutuante: uma faixa fina por dentro da borda da ilha (e das
// bolhas ao lado), com a cor do aro dando a volta (até 4 cores em degradê,
// girando com spin) e, com glow, um halo curto para fora. Desenha só numa
// caixa em volta da ilha: girando, não recalcula a tela inteira.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;          // px do item
    vec2 origin;        // canto do item na janela
    vec4 island;        // x, y, w, h na janela
    float islandRadius;
    vec4 bubble0;       // centro, raio e quanto gruda na vizinha
    vec4 bubble1;
    vec4 bubble2;
    vec4 bubble3;
    vec4 bubble4;
    vec4 bubble5;
    vec4 bubble6;
    vec4 bubble7;
    vec4 bubble8;
    vec4 bubble9;
    vec4 color0;
    vec4 color1;
    vec4 color2;
    vec4 color3;
    float stops;        // quantas cores (1..4)
    float rimWidth;     // px
    float glow;         // 0 ou 1
    float time;         // s
    float spin;         // voltas por segundo (0 = parado)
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

// Igual à moldura: as bolhas somam entre si e só encostam na ilha.
float addBubble(float d, vec2 p, vec4 b)
{
    if (b.z < 0.5)
        return d;
    return smoothUnion(d, length(p - b.xy) - b.z, b.w * min(1.0, b.z / 12.0));
}

vec4 pick(int i)
{
    if (i == 0) return color0;
    if (i == 1) return color1;
    if (i == 2) return color2;
    return color3;
}

// Cor na posição t (0..1) da volta: as cores em sequência, voltando à primeira.
vec4 palette(float t)
{
    int n = int(max(1.0, stops));
    if (n == 1)
        return color0;
    float x = fract(t) * float(n);
    int i = int(floor(x));
    return mix(pick(i), pick((i + 1) % n), smoothstep(0.0, 1.0, fract(x)));
}

void main()
{
    vec2 p = origin + qt_TexCoord0 * size;

    vec2 halfSize = island.zw * 0.5;
    vec2 c = island.xy + halfSize;
    float d = (halfSize.x > 0.5 && halfSize.y > 0.5) ? sdRoundBox(p - c, halfSize, islandRadius) : 1e6;
    float bub = 1e6;
    bub = addBubble(bub, p, bubble0);
    bub = addBubble(bub, p, bubble1);
    bub = addBubble(bub, p, bubble2);
    bub = addBubble(bub, p, bubble3);
    bub = addBubble(bub, p, bubble4);
    bub = addBubble(bub, p, bubble5);
    bub = addBubble(bub, p, bubble6);
    bub = addBubble(bub, p, bubble7);
    bub = addBubble(bub, p, bubble8);
    bub = addBubble(bub, p, bubble9);
    d = min(d, bub);
    if (d > 40.0) {
        fragColor = vec4(0.0);
        return;
    }

    float aa = max(fwidth(d), 1e-4);
    float inside = clamp(0.5 - d / aa, 0.0, 1.0);
    float inner = clamp(0.5 - (d + rimWidth) / aa, 0.0, 1.0);
    float rim = inside - inner;
    float halo = glow * exp(-max(d, 0.0) / 5.0) * (1.0 - inside) * 0.6;

    // A cor anda em volta do centro da ilha.
    float ang = atan(p.y - c.y, p.x - c.x) / 6.28318 + 0.5;
    vec4 col = palette(ang + time * spin);

    float a = clamp(rim * col.a + halo * col.a, 0.0, 1.0);
    fragColor = vec4(col.rgb * a, a) * qt_Opacity;
}
