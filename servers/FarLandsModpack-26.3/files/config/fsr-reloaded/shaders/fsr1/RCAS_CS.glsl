#version 430 core
layout(local_size_x = 16, local_size_y = 16) in;
layout(binding = 0) uniform sampler2D uInput;
layout(binding = 1, rgba8) writeonly uniform image2D uOutput;
uniform float uSharpness;
uniform ivec2 uSize;

// 18x18 tile: 16x16 workgroup + 1-pixel halo on all sides
shared vec3 tile[18][18];

#include "fsr1/RCAS_KERNEL.glsl"

void main() {
    // Flat-loop load: 256 threads fill 324 pixels (18x18 tile)
    uint idx = gl_LocalInvocationIndex;
    while (idx < 324u) {
        uint tx = idx % 18u;
        uint ty = idx / 18u;
        ivec2 tp = ivec2(int(gl_WorkGroupID.x * 16u + tx) - 1,
                         int(gl_WorkGroupID.y * 16u + ty) - 1);
        tile[ty][tx] = texelFetch(uInput, clamp(tp, ivec2(0), uSize - 1), 0).rgb;
        idx += 256u;
    }
    barrier();
    memoryBarrierShared();

    ivec2 p = ivec2(gl_GlobalInvocationID.xy);
    if (p.x >= uSize.x || p.y >= uSize.y) return;

    int lx = int(gl_LocalInvocationID.x);
    int ly = int(gl_LocalInvocationID.y);
    vec3 c = tile[ly + 1][lx + 1];

    if (uSharpness < 0.001) {
        imageStore(uOutput, p, vec4(c, 1.0));
        return;
    }

    float sharp = float(int(uSharpness * 7.0 + 0.5)) / 8.0;
    if (sharp < 0.001) {
        imageStore(uOutput, p, vec4(c, 1.0));
        return;
    }

    vec3 up = tile[ly][lx + 1];
    vec3 dn = tile[ly + 2][lx + 1];
    vec3 lt = tile[ly + 1][lx];
    vec3 rt = tile[ly + 1][lx + 2];

    imageStore(uOutput, p, vec4(fsr1RcasColor(c, up, dn, lt, rt, sharp), 1.0));
}
