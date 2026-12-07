// FSR1 EASU kernel — the single source of truth for the edge-adaptive spatial
// upscale math. Both the OpenGL fragment shader (EASU_FRAG.glsl) and the Vulkan
// compute shader (EASU_VK.comp) include this file; only the wrapper differs.
//
// The caller supplies the source sampler and the pixel-center coordinate in
// OUTPUT space, so gl_FragCoord.xy (GL) and vec2(gl_GlobalInvocationID.xy)+0.5
// (Vulkan) produce identical results.

vec3 fsr1EasuFetch(sampler2D src, ivec2 idx, ivec2 inSize) {
    idx = clamp(idx, ivec2(0), inSize - 1);
    return texelFetch(src, idx, 0).rgb;
}

void fsr1EasuTap(inout vec3 aC, inout float aW, vec2 off, vec2 dir, vec2 len, float lob, float clp, vec3 c) {
    vec2 v;
    v.x = dot(off, dir);
    v.y = dot(off, vec2(-dir.y, dir.x));
    v *= len;
    float d2 = min(dot(v, v), clp);
    float wB = 2.0 / 5.0 * d2 - 1.0;
    float wA = lob * d2 - 1.0;
    wB *= wB;
    wA *= wA;
    wB = 25.0 / 16.0 * wB - (25.0 / 16.0 - 1.0);
    float w = wB * wA;
    aC += c * w;
    aW += w;
}

#define FSR1_LUMA(col) dot(col, vec3(0.5, 1.0, 0.5))

vec3 fsr1EasuColor(sampler2D src, vec2 fragCoord, ivec2 inSize, ivec2 outSize) {
    vec2 ip = fragCoord * (vec2(inSize) / vec2(outSize));
    vec2 base = floor(ip - 0.5) + 0.5;
    vec2 f = ip - base;
    // fetch(base + o) samples texel (floor(ip-0.5) + 1 + o); see port notes.
    ivec2 a = ivec2(floor(ip - 0.5)) + 1;

    vec3 b  = fsr1EasuFetch(src, a + ivec2( 0, -1), inSize);
    vec3 c  = fsr1EasuFetch(src, a + ivec2( 1, -1), inSize);
    vec3 e  = fsr1EasuFetch(src, a + ivec2(-1,  0), inSize);
    vec3 f0 = fsr1EasuFetch(src, a + ivec2( 0,  0), inSize);
    vec3 g  = fsr1EasuFetch(src, a + ivec2( 1,  0), inSize);
    vec3 h  = fsr1EasuFetch(src, a + ivec2( 2,  0), inSize);
    vec3 i  = fsr1EasuFetch(src, a + ivec2(-1,  1), inSize);
    vec3 j  = fsr1EasuFetch(src, a + ivec2( 0,  1), inSize);
    vec3 k  = fsr1EasuFetch(src, a + ivec2( 1,  1), inSize);
    vec3 l  = fsr1EasuFetch(src, a + ivec2( 2,  1), inSize);
    vec3 n  = fsr1EasuFetch(src, a + ivec2( 0,  2), inSize);
    vec3 o  = fsr1EasuFetch(src, a + ivec2( 1,  2), inSize);

    float bL = FSR1_LUMA(b), cL = FSR1_LUMA(c), eL = FSR1_LUMA(e), fL = FSR1_LUMA(f0);
    float gL = FSR1_LUMA(g), hL = FSR1_LUMA(h), iL = FSR1_LUMA(i), jL = FSR1_LUMA(j);
    float kL = FSR1_LUMA(k), lL = FSR1_LUMA(l), nL = FSR1_LUMA(n), oL = FSR1_LUMA(o);

    vec2 dir = vec2(0.0);
    float len = 0.0;
    {
        float lenX = max(abs(fL - eL), abs(fL - gL)); float dirX = eL - gL;
        float lenY = max(abs(fL - bL), abs(fL - jL)); float dirY = bL - jL;
        float w = (1.0 - f.x) * (1.0 - f.y);
        dir += vec2(dirX, dirY) * w; len += max(lenX, lenY) * w;
    }
    {
        float lenX = max(abs(gL - fL), abs(gL - hL)); float dirX = fL - hL;
        float lenY = max(abs(gL - cL), abs(gL - kL)); float dirY = cL - kL;
        float w = f.x * (1.0 - f.y);
        dir += vec2(dirX, dirY) * w; len += max(lenX, lenY) * w;
    }
    {
        float lenX = max(abs(jL - iL), abs(jL - kL)); float dirX = iL - kL;
        float lenY = max(abs(jL - fL), abs(jL - nL)); float dirY = fL - nL;
        float w = (1.0 - f.x) * f.y;
        dir += vec2(dirX, dirY) * w; len += max(lenX, lenY) * w;
    }
    {
        float lenX = max(abs(kL - jL), abs(kL - lL)); float dirX = jL - lL;
        float lenY = max(abs(kL - gL), abs(kL - oL)); float dirY = gL - oL;
        float w = f.x * f.y;
        dir += vec2(dirX, dirY) * w; len += max(lenX, lenY) * w;
    }

    float dirR = max(abs(dir.x), abs(dir.y));
    if (dirR < 1.0 / 32768.0) dir = vec2(1.0, 0.0); else dir /= dirR;
    float dirLen = length(dir);
    dir = (dirLen > 1e-5) ? dir / dirLen : vec2(1.0, 0.0);

    len = clamp(len * 2.0, 0.0, 1.0);
    len = len * len;

    vec2 len2 = vec2(1.0 + len, 1.0 - 0.5 * len);
    float lob = 0.5 - 0.29 * len;
    float clp = 1.0 / lob;

    vec3 aC = vec3(0.0);
    float aW = 0.0;
    fsr1EasuTap(aC, aW, vec2( 0.0, -1.0) - f, dir, len2, lob, clp, b);
    fsr1EasuTap(aC, aW, vec2( 1.0, -1.0) - f, dir, len2, lob, clp, c);
    fsr1EasuTap(aC, aW, vec2(-1.0,  0.0) - f, dir, len2, lob, clp, e);
    fsr1EasuTap(aC, aW, vec2( 0.0,  0.0) - f, dir, len2, lob, clp, f0);
    fsr1EasuTap(aC, aW, vec2( 1.0,  0.0) - f, dir, len2, lob, clp, g);
    fsr1EasuTap(aC, aW, vec2( 2.0,  0.0) - f, dir, len2, lob, clp, h);
    fsr1EasuTap(aC, aW, vec2(-1.0,  1.0) - f, dir, len2, lob, clp, i);
    fsr1EasuTap(aC, aW, vec2( 0.0,  1.0) - f, dir, len2, lob, clp, j);
    fsr1EasuTap(aC, aW, vec2( 1.0,  1.0) - f, dir, len2, lob, clp, k);
    fsr1EasuTap(aC, aW, vec2( 2.0,  1.0) - f, dir, len2, lob, clp, l);
    fsr1EasuTap(aC, aW, vec2( 0.0,  2.0) - f, dir, len2, lob, clp, n);
    fsr1EasuTap(aC, aW, vec2( 1.0,  2.0) - f, dir, len2, lob, clp, o);

    vec3 color = (aW > 1e-5) ? aC / aW : f0;
    vec3 mn = min(min(f0, g), min(j, k));
    vec3 mx = max(max(f0, g), max(j, k));
    return clamp(color, mn, mx);
}
