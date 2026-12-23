// Her whole drawn body, bent live (docs/ALIVE.md; AmikaCore BodyBend.swift). A SwiftUI distortion shader over the
// finished figure: for each pixel, which point of the picture shows there. One pass, no search. The same steps in the
// same order as BodyBend.shaderSource, which tests hold to BodyBend.Field.source; `u` is Field.uniforms (its comment
// names every slot).
#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

constant float kDomeKnee = 0.9f;
constant float kDomeKneeValue = 0.2877830f;
constant float kDomeTail = 0.2814815f;
constant float kDomeEnd = kDomeKnee + kDomeTail;
constant float kChinLess = 0.35f;
constant float kLeanInDip = 1.6f;
constant float kHeadNear = 1.15f;
constant float kHeadFar = 2.1f;

// Swift's ramp: `a` may be the larger (Metal's smoothstep is undefined then).
static float ramp(float a, float b, float x) {
    float t = clamp((x - a) / (b - a), 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}

static float tame(float x, float a, float limit) {
    float over = abs(x) - a;
    if (over <= 0.0f) { return x; }
    float reach = a + over / (1.0f + over / (limit - a));
    return x < 0.0f ? -reach : reach;
}

[[ stitchable ]] float2 amikaBodyBend(float2 position, device const float *u, int count) {
    if (count < 49 || u[0] <= 0.0f) { return position; }
    float x = (position.x - u[1]) / u[0], y = (position.y - u[2]) / u[0];
    // 1. her body
    float up = ramp(u[3], u[4], y);
    if (up > 0.0f) {
        float aboveWaist = ramp(u[5], u[6], y);
        float torso = ramp(u[4], u[7], y);
        float chest = ramp(u[5], u[8], y);
        float belowChin = 1.0f - ramp(u[6], u[9], y);
        float sx = x - u[13];
        float dx = u[30] * up * (1.0f - aboveWaist) + u[32] * torso;
        float dy = u[31] * up - u[33] * chest;
        dx += sx * u[34] * chest * belowChin;
        float pelvis = ramp(u[10], u[4], y) * (1.0f - ramp(u[4], u[11], y));
        float px = tame(x - u[14], u[15], 2.0f * u[15]), py = y - u[4];
        dx += pelvis * (-u[38] * px - u[37] * py);
        dy += pelvis * (u[37] * px - u[38] * py);
        float girdle = ramp(u[4], u[8], y) * belowChin;
        float cy = y - u[12];
        float gx = tame(sx, 1.2f * u[15], 2.2f * u[15]);
        dx += girdle * (-u[40] * gx - u[39] * cy);
        dy += girdle * (u[39] * gx - u[40] * cy);
        float shrug = ramp(u[8], u[6], y) * belowChin * ramp(0.25f * u[15], 0.9f * u[15], abs(sx));
        dy -= u[35] * shrug;
        float grown = u[36] * ramp(u[5], u[7], y);
        dx += sx * grown;
        dy += (y - u[5] + kLeanInDip * (u[5] - u[7])) * grown;
        x -= dx;
        y -= dy;
    }
    // 2. what hangs from it
    {
        float fx = abs(x - u[17]);
        float dx = 0.0f, dy = 0.0f;
        float head = (1.0f - ramp(u[9], u[6], y)) * (1.0f - ramp(kHeadNear * u[19], kHeadFar * u[19], fx));
        if (head > 0.0f) {
            float nx = x - u[16], ny = y - u[7];
            dx += head * (-u[42] * nx - u[41] * ny + u[43]);
            dy += head * (u[41] * nx - u[42] * ny + u[44]);
        }
        float hair = ramp(u[21], u[22], y) * (1.0f - ramp(u[22], u[23], y)) * ramp(u[24], (u[24] + u[25]) / 2.0f, fx)
            * (1.0f - ramp(u[25], 1.3f * u[25], fx));
        dx += u[45] * hair;
        if (u[29] > 0.0f) {
            float hx = abs(x - u[14]);
            float hem = ramp(u[26], u[27], y) * (1.0f - ramp(u[27], u[28], y))
                * (0.35f + 0.65f * ramp(0.3f * u[29], 0.8f * u[29], hx)) * (1.0f - ramp(1.15f * u[29], 1.6f * u[29], hx));
            dx += u[46] * hem;
        }
        x -= dx;
        y -= dy;
    }
    // 3. her face
    float ex = (x - u[17]) / u[19], ey = (y - u[18]) / u[20];
    float r2 = ex * ex + ey * ey;
    if (r2 < 1.0f) {
        float rho = sqrt(r2) * kDomeEnd;
        float d;
        if (rho <= kDomeKnee) {
            float root = sqrt(1.0f - rho * rho);
            d = root * sqrt(root);
        } else {
            float t = 1.0f - (rho - kDomeKnee) / kDomeTail;
            d = kDomeKneeValue * t * t;
        }
        float chin = 1.0f - kChinLess * ramp(u[18], u[9], y);
        x -= u[47] * d * chin;
        y -= u[48] * d;
    }
    return float2(x * u[0] + u[1], y * u[0] + u[2]);
}
