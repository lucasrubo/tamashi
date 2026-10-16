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
    // Bolhas: centro x, y, raio (0 = não desenha) e o quanto gruda (0 =
    // bubbleSmoothing).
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

// Bolha pequena (entrando ou saindo) gruda menos, para não inchar a moldura.
float addBubble(float d, vec2 p, vec4 b)
{
    if (b.z < 0.5)
        return d;
    float k = b.w > 0.0 ? b.w : bubbleSmoothing;
    return smoothUnion(d, length(p - b.xy) - b.z, k * min(1.0, b.z / 12.0));
}

void main()
{
    vec2 p = qt_TexCoord0 * size;

    float inner = sdRoundBox(p - size * 0.5, size * 0.5 - vec2(thickness), radius);
    float frame = -inner;

    vec2 islandHalf = island.zw * 0.5;
    float isl = sdRoundBox(p - (island.xy + islandHalf), islandHalf, islandRadius);

    float d = smoothUnion(frame, isl, smoothing);
    d = addBubble(d, p, bubble0);
    d = addBubble(d, p, bubble1);
    d = addBubble(d, p, bubble2);
    d = addBubble(d, p, bubble3);
    d = addBubble(d, p, bubble4);
    d = addBubble(d, p, bubble5);
    d = addBubble(d, p, bubble6);
    d = addBubble(d, p, bubble7);
    d = addBubble(d, p, bubble8);
    d = addBubble(d, p, bubble9);
    float aa = max(fwidth(d), 1e-4);
    float a = clamp(0.5 - d / aa, 0.0, 1.0);

    fragColor = color * a * qt_Opacity;
}
