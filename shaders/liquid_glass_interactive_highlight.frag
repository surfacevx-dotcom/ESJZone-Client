#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

// Interactive press & drag radial highlight shader (ported from Kyant0/AndroidLiquidGlass InteractiveHighlight).

uniform vec2 uSize;
uniform vec2 uPosition;
uniform float uRadius;
uniform vec4 uColor;

out vec4 fragColor;

void main() {
    vec2 coord = FlutterFragCoord().xy;
    float dist = distance(coord, uPosition);
    float radius = max(uRadius, 1.0);
    float intensity = 1.0 - smoothstep(radius * 0.5, radius, dist);
    float alpha = clamp(uColor.a * intensity, 0.0, 1.0);
    fragColor = vec4(uColor.rgb * alpha, alpha);
}
