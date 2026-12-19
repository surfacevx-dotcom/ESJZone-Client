#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

// Liquid Glass specular & ambient rim highlight shader (ported from Kyant0/AndroidLiquidGlass).
// Draws in local logical canvas coordinates after tint and content.

uniform vec2 uSize;
uniform vec4 uCornerRadii;
uniform vec4 uColor;
uniform float uAngle;
uniform float uFalloff;
uniform float uMode;

out vec4 fragColor;

float radiusAt(vec2 coord, vec4 radii) {
    if (coord.x < 0.0) {
        return coord.y < 0.0 ? radii.x : radii.w;
    } else {
        return coord.y < 0.0 ? radii.y : radii.z;
    }
}

vec2 gradSdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
    vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
    vec2 s = vec2(coord.x >= 0.0 ? 1.0 : -1.0, coord.y >= 0.0 ? 1.0 : -1.0);
    vec2 clamped = max(cornerCoord, vec2(0.0));
    float len = length(clamped);
    if (len > 1e-4) {
        return s * (clamped / len);
    }
    if (cornerCoord.x > cornerCoord.y) {
        return vec2(s.x, 0.0);
    } else if (cornerCoord.y > cornerCoord.x) {
        return vec2(0.0, s.y);
    }
    return normalize(s);
}

void main() {
    if (uSize.x <= 0.0 || uSize.y <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 halfSize = uSize * 0.5;
    vec2 centeredCoord = FlutterFragCoord().xy - halfSize;
    float cornerRadius = radiusAt(centeredCoord, uCornerRadii);
    float radius = min(cornerRadius, min(halfSize.x, halfSize.y));
    float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));
    vec2 grad = gradSdRoundedRect(centeredCoord, halfSize, gradRadius);
    vec2 normal = vec2(cos(uAngle), sin(uAngle));
    float falloff = max(uFalloff, 0.001);

    float d = dot(grad, normal);
    float intensity = d != 0.0 ? pow(abs(d), falloff) : 0.0;
    float alpha = clamp(uColor.a * intensity, 0.0, 1.0);
    if (uMode > 0.5) {
        float t = step(0.0, d);
        fragColor = vec4(vec3(t) * alpha, alpha);
    } else {
        fragColor = vec4(uColor.rgb * alpha, alpha);
    }
}
