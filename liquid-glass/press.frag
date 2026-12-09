#version 440
// Liquid Glass press bubble: a capsule of glass that swells out of a bar
// button, lifts the button's content into it, magnifies it like a lens, and
// lights up from the point that was pressed. Compiled to press.frag.qsb by
// build-shader.sh; the QML side is LiquidGlassPress.qml.
//
// Coordinates are logical pixels in the ShaderEffect item, y down.

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 itemSize;       // size of the ShaderEffect item
    vec2 center;         // bubble center
    vec2 halfSize;       // bubble half extents
    float radius;        // bubble corner radius
    vec2 contentCenter;  // where the lifted content is centered
    vec4 contentRect;    // where the content texture sits at rest (x, y, w, h)
    float mag;           // content magnification; 0 while the QML side
                         // redraws the content itself (text-only buttons)
    float refraction;    // extra lens bend toward the rim
    vec2 touch;          // the pressed point
    float light;         // 0..1, how lit up the glass is
    float glass;         // 0..1, how present the glass is
    float dark;          // 1 on a dark theme
    vec4 tint;           // glass body color, straight alpha
};

layout(binding = 1) uniform sampler2D content;

float sdRoundBox(vec2 p, vec2 b, float r) {
    vec2 q = abs(p) - b + vec2(r);
    return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

vec4 over(vec4 src, vec4 dst) {
    return src + dst * (1.0 - src.a);
}

void main() {
    vec2 p = qt_TexCoord0 * itemSize;
    vec2 rel = p - center;
    float d = sdRoundBox(rel, halfSize, radius);
    float aa = max(fwidth(d), 1e-4);
    float inside = 1.0 - smoothstep(-aa, aa, d);
    float minHalf = max(min(halfSize.x, halfSize.y), 1.0);

    // 0 deep inside, 1 at the rim.
    float rim = 1.0 - clamp(-d / (minHalf * 0.6), 0.0, 1.0);

    // Analytic outward normal of the rounded box. Derivatives would flip with
    // the backend's framebuffer orientation; this doesn't.
    vec2 q = abs(rel) - halfSize + vec2(radius);
    vec2 nq = (q.x > 0.0 || q.y > 0.0)
        ? normalize(max(q, vec2(0.0)) + vec2(1e-5))
        : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
    vec2 n = nq * sign(rel + vec2(1e-5));

    // The lifted content, magnified about its center and bent harder near
    // the rim like the edge of a thick lens.
    // Only a thin band at the rim bends; a wider one garbles text that runs
    // close to the edge, like the clock's.
    vec4 c = vec4(0.0);
    if (mag > 0.0) {
        float lensRim = 1.0 - clamp(-d / min(3.5, minHalf * 0.3), 0.0, 1.0);
        float lens = 1.0 + refraction * lensRim * lensRim * inside;
        vec2 srcP = contentCenter + (p - contentCenter) / (mag * lens);
        vec2 uv = (srcP - contentRect.xy) / contentRect.zw;
        c = texture(content, uv);
        c *= step(0.0, uv.x) * step(0.0, uv.y) * step(uv.x, 1.0) * step(uv.y, 1.0);
        // Carried by the glass, the content is cut to it; as the glass melts
        // away it is whole again, ready to hand back.
        c *= mix(1.0, inside, glass);
    }

    // Soft lift shadow under the bubble. Kept under 0.1 alpha so hyprglass's
    // alpha mask on the bar layer doesn't turn it into glass.
    float ds = sdRoundBox(rel - vec2(0.0, 2.0), halfSize, radius);
    float shadowA = (1.0 - smoothstep(-2.0, 9.0, ds)) * (1.0 - inside) * 0.06;

    // Body: tinted, a little brighter toward the top, brighter while lit.
    float vert = clamp(rel.y / max(halfSize.y, 1.0), -1.0, 1.0);
    float bodyA = tint.a * (1.0 + 0.45 * light) * (0.88 - 0.22 * vert);
    vec4 body = vec4(tint.rgb * bodyA, bodyA);

    // Thickness: the glass gathers light toward its rim.
    float innerA = rim * rim * rim * (dark > 0.5 ? 0.16 : 0.34);
    body = over(vec4(innerA), body);

    // Light blooming out from the pressed point.
    float sigma = minHalf * 0.95;
    vec2 tp = p - touch;
    float glow = exp(-dot(tp, tp) / (2.0 * sigma * sigma)) * light;
    body = over(vec4(glow * (dark > 0.5 ? 0.22 : 0.38)), body);
    body *= inside;

    // Specular rim: a hairline just inside the edge, strongest where it faces
    // the light (top left) with a fainter bounce on the far side.
    vec2 L = normalize(vec2(-0.55, -1.0));
    float facing = dot(n, L);
    float band = exp(-pow((d + 0.85) / 0.75, 2.0));
    float spec = band * (0.25 + 0.75 * pow(max(facing, 0.0), 1.5) + 0.5 * pow(max(-facing, 0.0), 1.5));
    spec *= (dark > 0.5 ? 0.7 : 1.0) * (0.75 + 0.25 * light);

    // A faint dark outline so the glass reads against a light bar.
    float edgeLine = exp(-pow((d - 0.1) / 0.5, 2.0)) * (dark > 0.5 ? 0.10 : 0.07);

    vec4 col = vec4(0.0, 0.0, 0.0, shadowA * glass);
    col = over(body * glass, col);
    col = over(vec4(0.0, 0.0, 0.0, edgeLine * glass), col);
    // Content stays fully opaque: it is the button itself, carried by the
    // glass, and must match the real button exactly once the glass is gone.
    col = over(c, col);
    col = over(vec4(spec * glass), col);

    fragColor = col * qt_Opacity;
}
