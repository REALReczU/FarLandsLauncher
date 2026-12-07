// FSR1 RCAS kernel — shared by the OpenGL compute shader (RCAS_CS.glsl) and
// the Vulkan compute shader (RCAS_VK.comp). The wrappers load the 18x18 tile
// and pass the cross neighbours in; everything below is the real FidelityFX
// RCAS math (5-tap cross, solved negative lobe, noise detector).

vec3 fsr1RcasColor(vec3 c, vec3 up, vec3 dn, vec3 lt, vec3 rt, float sharp) {
    float bL = up.b * 0.5 + (up.r * 0.5 + up.g);
    float dL = lt.b * 0.5 + (lt.r * 0.5 + lt.g);
    float eL = c.b * 0.5 + (c.r * 0.5 + c.g);
    float fL = rt.b * 0.5 + (rt.r * 0.5 + rt.g);
    float hL = dn.b * 0.5 + (dn.r * 0.5 + dn.g);
    float nz = 0.25 * (bL + dL + fL + hL) - eL;

    float lumaMax = max(max(max(bL, dL), max(eL, fL)), hL);
    float lumaMin = min(min(min(bL, dL), min(eL, fL)), hL);
    nz = clamp(abs(nz) / max(lumaMax - lumaMin, 1e-7), 0.0, 1.0);
    nz = -0.5 * nz + 1.0;

    vec3 mn4 = min(min(min(up, dn), lt), rt);
    vec3 mx4 = max(max(max(up, dn), lt), rt);
    float lowerLimiter = clamp(eL / max(min(min(bL, dL), min(fL, hL)), 1e-7), 0.0, 1.0);
    vec3 hitMin = mn4 * (1.0 / max(4.0 * mx4, 1e-7)) * lowerLimiter;
    vec3 hitMax = (vec3(1.0) - mx4) * (1.0 / min(4.0 * mn4 - 4.0, -1e-7));
    vec3 lobeV = max(-hitMin, hitMax);
    float lobe = max(-0.1875, min(max(lobeV.r, max(lobeV.g, lobeV.b)), 0.0)) * sharp;
    lobe *= nz;

    vec3 result = (lobe * (up + dn + lt + rt) + c) / max(4.0 * lobe + 1.0, 1e-7);
    return clamp(result, 0.0, 1.0);
}
