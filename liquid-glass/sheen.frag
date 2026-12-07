#version 440
// Liquid Glass sheen laid over a pop-out card: a specular rim that catches
// the light at the top left (and faintly at the bottom right), a little glow
// gathered along the rim where the glass is thickest, and, as the card
// springs open, light blooming out from the bar button it came from.
// Compiled to sheen.frag.qsb by build-shader.sh; driven by PopoutSpring.qml.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;   // card size
    float radius;    // card corner radius
    vec2 origin;     // where the card grew from, in card coordinates
    float light;     // 0..1, the opening bloom
    float rim;       // 0..1, the resting rim strength
    float dark;      // 1 on a dark theme
};

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec2 halfSize = itemSize * 0.5;
    vec2 rel = p - halfSize;
    float r = min(radius, min(halfSize.x, halfSize.y));
    float d = sdRoundBox(rel, halfSize, r);
    float aa = max(fwidth(d), 1e-4);
    float inside = 1.0 - smoothstep(-aa, aa, d);

    vec2 q = abs(rel) - halfSize + vec2(r);
    vec2 nq = (q.x > 0.0 || q.y > 0.0)
        ? normalize(max(q, vec2(0.0)) + vec2(1e-5))
        : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    vec2 n = nq * sign(rel + vec2(1e-5));

    vec2 L = normalize(vec2(-0.55, -1.0));
    float facing = dot(n, L);
    float band = exp(-pow((d + 1.6) / 1.0, 2.0));
    float spec = band * (0.15 + 0.85 * pow(max(facing, 0.0), 1.5) + 0.45 * pow(max(-facing, 0.0), 1.5));

    // Glow gathered just inside the rim.
    float thick = exp(d / 9.0) * inside;

    // The bloom from the button.
    float sigma = max(min(itemSize.x, itemSize.y) * 0.55, 1.0);
    vec2 tp = p - origin;
    float glow = exp(-dot(tp, tp) / (2.0 * sigma * sigma)) * light;

    float a = spec * (0.55 * rim + 0.45 * light) * (dark > 0.5 ? 0.6 : 0.9)
            + thick * (0.05 * rim + 0.14 * light)
            + glow * (dark > 0.5 ? 0.14 : 0.24);
    a *= inside;

    fragColor = vec4(a) * qt_Opacity;
}
