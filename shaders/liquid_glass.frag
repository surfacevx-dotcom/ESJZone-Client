// Liquid Glass refraction shader for Flutter (Impeller, ImageFilter.shader).
//
// Ported from Kyant0/AndroidLiquidGlass (backdrop library):
//   backdrop/src/commonMain/kotlin/com/kyant/backdrop/internal/Shaders.kt
//   - RoundedRectRefractionShaderString
//   - RoundedRectRefractionWithDispersionShaderString
//   - DefaultHighlightShaderString
//   - vibrancy() color matrix (saturation)
//
// Original work Copyright 2025 Kyant, licensed under the Apache License 2.0.
// http://www.apache.org/licenses/LICENSE-2.0
//
// Float uniform layout (index : meaning)
//   0-1  : uSize               (set by the engine: size of the backdrop texture)
//   2-5  : uRect               (glass rect in backdrop pixels: x, y, w, h)
//   6-9  : uCornerRadii        (tl, tr, br, bl corner radii in px)
//   10   : uRefractionHeight   (px)
//   11   : uRefractionAmount   (px)
//   12   : uDepthEffect        (0 or 1)
//   13   : uChromatic          (dispersion intensity, 0 = off)
//   14   : uSaturation         (vibrancy, 1.0 = unchanged)
//   15   : uBrightness         (0.0 = unchanged)
//   16   : uContrast           (1.0 = unchanged)
//   17   : uDpr                (device pixel ratio)
//   18-19: uOrigin             (explicit glass top-left in uTexture px)
//   20   : uHasExplicitOrigin  (1.0 = use uOrigin, 0.0 = auto heuristic)
//
// The surface tint (onDrawSurface) is painted on the Dart side.

#version 460 core

#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform vec4 uRect;
uniform vec4 uCornerRadii;
uniform float uRefractionHeight;
uniform float uRefractionAmount;
uniform float uDepthEffect;
uniform float uChromatic;
uniform float uSaturation;
uniform float uBrightness;
uniform float uContrast;
uniform float uDpr;
uniform vec2 uOrigin;
uniform float uHasExplicitOrigin;

uniform sampler2D uTexture;

out vec4 fragColor;

float radiusAt(vec2 coord, vec4 radii) {
    if (coord.x < 0.0) {
        return coord.y < 0.0 ? radii.x : radii.w;
    } else {
        return coord.y < 0.0 ? radii.y : radii.z;
    }
}

float sdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
    vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
    float outside = length(max(cornerCoord, 0.0)) - radius;
    float inside = min(max(cornerCoord.x, cornerCoord.y), 0.0);
    return outside + inside;
}

vec2 gradSdRoundedRect(vec2 coord, vec2 halfSize, float radius) {
    vec2 cornerCoord = abs(coord) - (halfSize - vec2(radius));
    vec2 s = vec2(coord.x >= 0.0 ? 1.0 : -1.0, coord.y >= 0.0 ? 1.0 : -1.0);
    if (cornerCoord.x >= 0.0 || cornerCoord.y >= 0.0) {
        vec2 clamped = max(cornerCoord, vec2(0.0));
        float len = length(clamped);
        if (len > 1e-5) {
            return s * (clamped / len);
        }
    }
    float gradX = step(cornerCoord.y, cornerCoord.x);
    return s * vec2(gradX, 1.0 - gradX);
}

float circleMap(float x) {
    return 1.0 - sqrt(max(1.0 - x * x, 0.0));
}

vec4 sampleAt(vec2 px) {
    vec2 uv = clamp(px / uSize, vec2(0.0), vec2(1.0));
#ifdef IMPELLER_TARGET_OPENGLES
    uv.y = 1.0 - uv.y;
#endif
    return texture(uTexture, uv);
}

vec4 sampleDispersed(vec2 refractedCoord, vec2 dispersedCoord) {
    vec4 color = vec4(0.0);

    vec4 red = sampleAt(refractedCoord + dispersedCoord);
    color.r += red.r / 3.5;
    color.a += red.a / 7.0;

    vec4 orange = sampleAt(refractedCoord + dispersedCoord * (2.0 / 3.0));
    color.r += orange.r / 3.5;
    color.g += orange.g / 7.0;
    color.a += orange.a / 7.0;

    vec4 yellow = sampleAt(refractedCoord + dispersedCoord * (1.0 / 3.0));
    color.r += yellow.r / 3.5;
    color.g += yellow.g / 3.5;
    color.a += yellow.a / 7.0;

    vec4 green = sampleAt(refractedCoord);
    color.g += green.g / 3.5;
    color.a += green.a / 7.0;

    vec4 cyan = sampleAt(refractedCoord - dispersedCoord * (1.0 / 3.0));
    color.g += cyan.g / 3.5;
    color.b += cyan.b / 3.0;
    color.a += cyan.a / 7.0;

    vec4 blue = sampleAt(refractedCoord - dispersedCoord * (2.0 / 3.0));
    color.b += blue.b / 3.0;
    color.a += blue.a / 7.0;

    vec4 purple = sampleAt(refractedCoord - dispersedCoord);
    color.r += purple.r / 7.0;
    color.b += purple.b / 3.0;
    color.a += purple.a / 7.0;

    return color;
}

void main() {
    vec2 coord = FlutterFragCoord().xy;

    // Resolve origin:
    // - full/onscreen backdrop texture (uSize significantly larger than uRect and uRect fits): origin = uRect.xy
    // - local subpass texture (e.g. expanded blur subpass or tight clip): center or clamp relative to uSize
    bool fitsInPass =
        uRect.x >= -1.0 &&
        uRect.y >= -1.0 &&
        (uRect.x + uRect.z) <= (uSize.x + 4.0) &&
        (uRect.y + uRect.w) <= (uSize.y + 4.0) &&
        ((uSize.x - uRect.z) > 24.0 || (uSize.y - uRect.w) > 24.0);

    vec2 origin;
    if (uHasExplicitOrigin > 0.5) {
        origin = uOrigin;
    } else if (fitsInPass) {
        origin = uRect.xy;
    } else {
        origin.x = (uSize.x < uRect.z - 1.0)
            ? min(uRect.x, 0.0)
            : (uSize.x - uRect.z) * 0.5;
        origin.y = (uSize.y < uRect.w - 1.0)
            ? min(uRect.y, 0.0)
            : (uSize.y - uRect.w) * 0.5;
    }

    vec2 halfSize = uRect.zw * 0.5;
    vec2 centeredCoord = (coord - origin) - halfSize;
    float cornerRadius = radiusAt(centeredCoord, uCornerRadii);
    float radius = min(cornerRadius, min(halfSize.x, halfSize.y));
    float gradRadius = min(radius * 1.5, min(halfSize.x, halfSize.y));

    float sd = sdRoundedRect(centeredCoord, halfSize, radius);

    vec4 color;
    if (sd >= 1.5 || uRefractionHeight <= 0.0 || uRefractionAmount <= 0.0 || -sd >= uRefractionHeight) {
        color = sampleAt(coord);
    } else {
        float sdc = min(sd, 0.0);
        float d = circleMap(1.0 - -sdc / uRefractionHeight) * -uRefractionAmount;

        vec2 grad = gradSdRoundedRect(centeredCoord, halfSize, gradRadius);
        if (uDepthEffect > 0.0 && length(centeredCoord) > 0.001) {
            grad += uDepthEffect * normalize(centeredCoord);
        }
        if (length(grad) > 0.0) {
            grad = normalize(grad);
        }

        vec2 refractedCoord = coord + d * grad;
        if (uChromatic > 0.0) {
            float dispersionIntensity =
                uChromatic * ((centeredCoord.x * centeredCoord.y) / (halfSize.x * halfSize.y));
            vec2 dispersedCoord = d * grad * dispersionIntensity;
            color = sampleDispersed(refractedCoord, dispersedCoord);
        } else {
            color = sampleAt(refractedCoord);
        }
    }

    // colorControls(): vibrancy saturation + contrast + brightness (premultiplied)
    if (uSaturation != 1.0 || uContrast != 1.0 || uBrightness != 0.0) {
        float lum = dot(color.rgb, vec3(0.213, 0.715, 0.072));
        vec3 saturated = mix(vec3(lum), color.rgb, uSaturation);
        vec3 adjusted =
            saturated * uContrast + vec3(0.5 * (1.0 - uContrast) + uBrightness) * color.a;
        color.rgb = clamp(adjusted, vec3(0.0), vec3(color.a));
    }

    fragColor = color;
}
