#version 430 core
uniform sampler2D uInput;
uniform ivec2 uInSize;
uniform ivec2 uOutSize;
layout(location = 0) out vec4 fragColor;
#include "fsr1/EASU_KERNEL.glsl"

void main() {
    ivec2 p = ivec2(gl_FragCoord.xy);
    if (p.x >= uOutSize.x || p.y >= uOutSize.y) { discard; }
    fragColor = vec4(fsr1EasuColor(uInput, gl_FragCoord.xy, uInSize, uOutSize), 1.0);
}
