#version 430 core
// FSR3 HUDLess-mode UI composition (AMD FidelityFX frame-generation contract).
//
// The interpolation pass runs on HUDLESS colour, because interpolating the HUD
// would smear/duplicate it (AMD: "UI must not be interpolated"). The UI is then
// re-composited onto the generated frame from the difference between the real
// frame WITH the UI and the real frame WITHOUT it — the same identification AMD's
// HUDLessColor mode performs. The result is that both the real and the generated
// frames carry the exact current HUD, at render rate.
layout(local_size_x = 8, local_size_y = 8) in;

layout(binding = 0, rgba8) readonly  uniform image2D uGenerated;  // interpolated scene (no UI)
layout(binding = 1, rgba8) readonly  uniform image2D uPresent;    // real frame WITH the UI
layout(binding = 2, rgba8) readonly  uniform image2D uHudLess;    // real frame WITHOUT the UI
layout(binding = 3, rgba8) writeonly uniform image2D uOut;

uniform ivec2 uOutputSize;

void main() {
    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    if (p.x >= uOutputSize.x || p.y >= uOutputSize.y) return;

    vec3 present = imageLoad(uPresent, p).rgb;
    vec3 hudless = imageLoad(uHudLess, p).rgb;
    vec3 gen     = imageLoad(uGenerated, p).rgb;

    // UI coverage from the with-UI / without-UI difference. The 8x gain pulls
    // anti-aliased and semi-transparent UI edges (chat background, item counts)
    // up to full opacity over one or two pixels, which keeps text crisp instead
    // of leaving a 1px halo of the interpolated scene around it.
    vec3 diff = abs(present - hudless);
    float uiAlpha = clamp(max(max(diff.r, diff.g), diff.b) * 8.0, 0.0, 1.0);

    imageStore(uOut, p, vec4(mix(gen, present, uiAlpha), 1.0));
}
