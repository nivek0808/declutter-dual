#include <metal_stdlib>
#include <SwiftUI/SwiftUI.h>
using namespace metal;

static float hash21(float2 p) {
    p = fract(p * float2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

/// Luminous warm-coral particle dissolve shader used whenever the user swipes an item away.
[[ stitchable ]] half4 dissolveEffect(
    float2 position,
    SwiftUI::Layer layer,
    float2 size,
    float progress
) {
    if (progress <= 0.001) {
        return layer.sample(position);
    }

    float2 safeSize = max(size, float2(1.0, 1.0));
    float2 uv = position / safeSize;

    // Coarse pixel cell noise so fragments dissolve as crisp organic dust motes
    float2 cell = floor(position / 5.5);
    float rnd = hash21(cell);
    float rnd2 = hash21(cell + 19.37);

    // Top of the card dissolves first as the user swipes upward
    float wave = (1.0 - uv.y) * 0.55 + rnd * 0.45;
    float localProgress = clamp((progress * 1.55 - wave * 0.65) / 0.60, 0.0, 1.0);

    // Drift upward & gently scatter sideways
    float2 offset = float2(
        (rnd2 - 0.5) * 62.0 * localProgress * localProgress,
        -118.0 * localProgress * localProgress
    );

    float2 samplePos = position - offset;
    if (samplePos.x < 0.0 || samplePos.y < 0.0 || samplePos.x > safeSize.x || samplePos.y > safeSize.y) {
        return half4(0.0);
    }

    half4 color = layer.sample(samplePos);

    // Warm coral ember rim glow right before each dust particle fades out
    float glowBand = smoothstep(0.08, 0.45, localProgress) * (1.0 - smoothstep(0.55, 0.96, localProgress));
    half3 coralEmber = half3(0.98h, 0.42h, 0.29h);
    half3 litRGB = mix(color.rgb, coralEmber, half(glowBand * 0.78));

    float fade = 1.0 - smoothstep(0.45, 0.98, localProgress);
    half finalAlpha = color.a * half(fade);

    return half4(litRGB * finalAlpha, finalAlpha);
}
