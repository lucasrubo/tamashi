#version 440

// Moldura + ilha como um único campo de distância (SDF).
// Moldura = tela menos um retângulo interno arredondado; a ilha é um
// retângulo arredondado preso ao topo. O smooth union entre os dois cria
// as curvas côncavas de encaixe. As bolhas ao lado da ilha são discos
// unidos do mesmo jeito: encostadas, grudam como gotas.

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
    // Bolhas: centro x, y, raio (0 = não desenha) e o quanto gruda na
    // bolha vizinha.
    vec4 bubble0;
    vec4 bubble1;
    vec4 bubble2;
    vec4 bubble3;
    vec4 bubble4;
    vec4 bubble5;
    vec4 bubble6;
    vec4 bubble7;
    vec4 bubble8;
    vec4 bubble9;
    float bubbleSmoothing;
    // Widgets nas bordas (mídia no canto...): retângulos arredondados presos
    // à moldura como mini-ilhas, cada um com a sua curva de encaixe.
    vec4 widget0;
    vec4 widget1;
    float widgetRadius;
    float widgetSmoothing0;
    float widgetSmoothing1;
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

// Bolha pequena (entrando ou saindo) gruda menos, para não inchar a vizinha.
float addBubble(float d, vec2 p, vec4 b)
{
    if (b.z < 0.5)
        return d;
    return smoothUnion(d, length(p - b.xy) - b.z, b.w * min(1.0, b.z / 12.0));
}

void main()
{
    vec2 p = qt_TexCoord0 * size;

    float inner = sdRoundBox(p - size * 0.5, size * 0.5 - vec2(thickness), radius);
    float frame = -inner;

    vec2 islandHalf = island.zw * 0.5;
    float isl = sdRoundBox(p - (island.xy + islandHalf), islandHalf, islandRadius);

    float d = smoothUnion(frame, isl, smoothing);
    if (widget0.z > 0.5 && widget0.w > 0.5)
        d = smoothUnion(d, sdRoundBox(p - (widget0.xy + widget0.zw * 0.5), widget0.zw * 0.5, widgetRadius), widgetSmoothing0);
    if (widget1.z > 0.5 && widget1.w > 0.5)
        d = smoothUnion(d, sdRoundBox(p - (widget1.xy + widget1.zw * 0.5), widget1.zw * 0.5, widgetRadius), widgetSmoothing1);
    // As bolhas somam entre si (b.w) e depois se ligam à moldura e à ilha
    // com bubbleSmoothing (0 = soltas, só encostam).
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
    d = smoothUnion(d, bub, bubbleSmoothing);
    float aa = max(fwidth(d), 1e-4);
    float a = clamp(0.5 - d / aa, 0.0, 1.0);

    fragColor = color * a * qt_Opacity;
}
