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
    // Espessura em cada lado (esquerda, cima, direita, baixo; 0 = sem
    // moldura ali) e raio de cada canto de dentro (só onde os dois lados têm).
    vec4 insets;
    vec4 radii;         // baixo-direita, cima-direita, baixo-esquerda, cima-esquerda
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
    vec4 widget0;       // um por lugar: os 4 cantos e o meio de cada lateral
    vec4 widget1;
    vec4 widget2;
    vec4 widget3;
    vec4 widget4;
    vec4 widget5;
    vec4 widget6;
    vec4 widget7;
    vec4 widgetSmoothingA; // curva de encaixe de cada um (0..3)
    vec4 widgetSmoothingB; // (4..7)
    float widgetRadius;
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

float addWidget(float d, vec2 p, vec4 w, float k)
{
    if (w.z < 0.5 || w.w < 0.5)
        return d;
    return smoothUnion(d, sdRoundBox(p - (w.xy + w.zw * 0.5), w.zw * 0.5, widgetRadius), k);
}

// Retângulo arredondado com um raio por canto (y para baixo):
// r.x baixo-direita, r.y cima-direita, r.z baixo-esquerda, r.w cima-esquerda.
float sdRoundBox4(vec2 p, vec2 halfSize, vec4 r)
{
    r.xy = p.x > 0.0 ? r.xy : r.zw;
    float k = p.y > 0.0 ? r.x : r.y;
    k = min(k, min(halfSize.x, halfSize.y));
    vec2 q = abs(p) - halfSize + k;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - k;
}

void main()
{
    vec2 p = qt_TexCoord0 * size;

    // Lado sem moldura: o vão de dentro passa um pouco da borda da tela.
    vec4 ins = mix(vec4(-2.0), insets, step(0.5, insets));
    vec2 lo = ins.xy, hi = size - ins.zw;
    float inner = sdRoundBox4(p - (lo + hi) * 0.5, (hi - lo) * 0.5, radii);
    float frame = -inner;

    vec2 islandHalf = island.zw * 0.5;
    float isl = sdRoundBox(p - (island.xy + islandHalf), islandHalf, islandRadius);

    float d = smoothUnion(frame, isl, smoothing);
    d = addWidget(d, p, widget0, widgetSmoothingA.x);
    d = addWidget(d, p, widget1, widgetSmoothingA.y);
    d = addWidget(d, p, widget2, widgetSmoothingA.z);
    d = addWidget(d, p, widget3, widgetSmoothingA.w);
    d = addWidget(d, p, widget4, widgetSmoothingB.x);
    d = addWidget(d, p, widget5, widgetSmoothingB.y);
    d = addWidget(d, p, widget6, widgetSmoothingB.z);
    d = addWidget(d, p, widget7, widgetSmoothingB.w);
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
