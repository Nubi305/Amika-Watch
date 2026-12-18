// Her skinned arms (alive-body step 4; AmikaCore ArmSkin.swift, docs/ALIVE.md). A SwiftUI layer shader: for each
// pixel of the view, find which point of the painted arm shows there, by the same steps as ArmSkin.shaderInverse
// (tested in AmikaCore against ArmSkin.inverse): three starts, each bone's own inverse, refined by 12 damped steps in
// that bone's frame, kept where the residual is under the tolerance and the painting is opaque; where the arm folds
// over itself the start with more forearm weight wins. `u` is ArmSkin.shaderUniforms, in view points:
// [0..<18] torso, upper arm, forearm (a, b, c, d, tx, ty), [18..<30] each inverse's linear part (a, b, c, d),
// [30..<36] shoulder, elbow, wrist, [36] torso fade, [37] elbow blend, [38] tolerance, [39] upper arm length.
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

static float2 apply(device const float *m, float2 p) {
    return float2(m[0] * p.x + m[2] * p.y + m[4], m[1] * p.x + m[3] * p.y + m[5]);
}

static float2 project(float2 p, float2 a, float2 b) {
    float2 d = b - a;
    float t = clamp(dot(p - a, d) / max(1e-9f, dot(d, d)), 0.0f, 1.0f);
    return float2(t, length(p - (a + d * t)));
}

static float3 weights(float2 p, device const float *u) {
    float2 s = float2(u[30], u[31]), e = float2(u[32], u[33]), w = float2(u[34], u[35]);
    float2 a = project(p, s, e), b = project(p, e, w);
    float arc = a.y <= b.y ? a.x * u[39] : u[39] + b.x * length(w - e);
    float t = 1.0f - smoothstep(0.0f, u[36], arc);
    float f = smoothstep(u[39] - u[37], u[39] + u[37], arc);
    return float3(t, (1.0f - t) * (1.0f - f), (1.0f - t) * f);
}

static float2 forward(float2 p, device const float *u) {
    float3 k = weights(p, u);
    return k.x * apply(u, p) + k.y * apply(u + 6, p) + k.z * apply(u + 12, p);
}

[[ stitchable ]] half4 amikaArmSkin(float2 position, SwiftUI::Layer layer, device const float *u, int count) {
    if (count < 40) { return layer.sample(position); }
    half4 best = half4(0.0h);
    float bestForearm = -1.0f;
    for (int i = 0; i < 3; i++) {
        device const float *m = u + i * 6;
        device const float *b = u + 18 + i * 4;
        float2 q = position - float2(m[4], m[5]);
        float2 p = float2(b[0] * q.x + b[2] * q.y, b[1] * q.x + b[3] * q.y);
        for (int n = 0; n < 12; n++) {
            float2 r = position - forward(p, u);
            p += 0.85f * float2(b[0] * r.x + b[2] * r.y, b[1] * r.x + b[3] * r.y);
        }
        if (length(position - forward(p, u)) >= u[38]) { continue; }
        half4 colour = layer.sample(p);
        if (colour.a <= 0.02h) { continue; }
        float f = weights(p, u).z;
        if (f > bestForearm) { bestForearm = f; best = colour; }
    }
    return best;
}
