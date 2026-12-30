import Foundation

/// Additional Metal Shading Language fragment shaders for the 4 signature metallic
/// & audio-reactive LED body finishes (Copper, Copper Dark, Dark Glow, Mint Glow).
/// Compiled alongside `OneTapeBodyShaderSource.msl` into the shared Metal library.
enum OneTapeGlowBodyShaderSource {
    static let msl: String = """
    // Shared precision 5-dot micro LED strip recessed into the upper-right
    // chassis shoulder and a subtle acoustic light-guide along the lower LCD rail.
    static inline float3 evaluateChassisLEDs(
        float2 pos,
        float2 designSize,
        float phase,
        float energy,
        float3 ledColor,
        float3 ledCore,
        float ambientFloor
    ) {
        float pulse = 0.55 + 0.45 * sin(phase * 2.4);
        float level = clamp(ambientFloor + energy * 0.88 + pulse * 0.14 * max(0.25, energy), 0.0, 1.0);
        float3 glow = float3(0.0);

        if (designSize.x > 480.0 && designSize.x > designSize.y) {
            // Wide unfolded Duo unibody (ArrangementView horizontal split):
            // 5-pip audio meter centered in Primary (left) deck's open top shoulder gap
            float leftHalf = designSize.x * 0.5;
            for (int i = 0; i < 5; i++) {
                float fi = float(i);
                float2 center = float2(leftHalf * 0.45 + fi * 15.5, 35.0);
                float d = length(pos - center);
                float lit = smoothstep(fi * 0.19 - 0.08, fi * 0.19 + 0.14, level);
                float pipPower = mix(0.14, 1.0, lit);
                glow += ledCore * exp(-d * d * 0.34) * (0.95 * pipPower)
                      + ledColor * exp(-d * d * 0.018) * (0.34 * pipPower);
            }
            // Twin symmetrical bottom-chin optical light-guides beneath Primary cassette & Secondary crate
            float chinY = designSize.y - 22.0;
            if (pos.x > 96.0 && pos.x < leftHalf - 34.0) {
                float dyL = abs(pos.y - chinY);
                float fadeL = smoothstep(106.0, 152.0, pos.x) * smoothstep(leftHalf - 44.0, leftHalf - 90.0, pos.x);
                float travelL = 0.62 + 0.38 * sin(pos.x * 0.025 - phase * 2.5);
                float intL = fadeL * (0.22 + energy * 0.84 * travelL);
                glow += ledCore * exp(-dyL * dyL * 1.10) * (0.52 * intL)
                      + ledColor * exp(-dyL * dyL * 0.050) * (0.26 * intL);
            }
            if (pos.x > leftHalf + 40.0 && pos.x < designSize.x - 46.0) {
                float dyR = abs(pos.y - chinY);
                float fadeR = smoothstep(leftHalf + 50.0, leftHalf + 98.0, pos.x) * smoothstep(designSize.x - 56.0, designSize.x - 104.0, pos.x);
                float travelR = 0.62 + 0.38 * sin(pos.x * 0.025 - phase * 2.7);
                float intR = fadeR * (0.22 + energy * 0.84 * travelR);
                glow += ledCore * exp(-dyR * dyR * 1.10) * (0.52 * intR)
                      + ledColor * exp(-dyR * dyR * 0.050) * (0.26 * intR);
            }
            // Outer left & right vertical shoulder slits
            if (pos.y > 106.0 && pos.y < designSize.y - 93.0) {
                float fadeV = smoothstep(114.0, 160.0, pos.y) * smoothstep(designSize.y - 101.0, designSize.y - 149.0, pos.y);
                float travelV = 0.65 + 0.35 * sin(pos.y * 0.022 - phase * 3.0);
                float intV = fadeV * (0.18 + energy * 0.78 * travelV);
                float dxL = abs(pos.x - 9.0);
                float dxR = abs(pos.x - (designSize.x - 9.0));
                float dxMin = min(dxL, dxR);
                glow += ledCore * exp(-dxMin * dxMin * 1.15) * (0.44 * intV)
                      + ledColor * exp(-dxMin * dxMin * 0.055) * (0.22 * intV);
            }
            return glow;
        }

        if (designSize.x > 480.0) {
            // Upright unfolded Duo unibody (ArrangementView vertical split):
            // 5-pip meter in Primary top shoulder + bottom chin slit
            for (int i = 0; i < 5; i++) {
                float fi = float(i);
                float2 center = float2(designSize.x * 0.37 + fi * 15.5, 35.0);
                float d = length(pos - center);
                float lit = smoothstep(fi * 0.19 - 0.08, fi * 0.19 + 0.14, level);
                float pipPower = mix(0.14, 1.0, lit);
                glow += ledCore * exp(-d * d * 0.34) * (0.95 * pipPower)
                      + ledColor * exp(-d * d * 0.018) * (0.34 * pipPower);
            }
            float chinY = designSize.y - 18.0;
            if (pos.x > 96.0 && pos.x < designSize.x - 96.0) {
                float dyB = abs(pos.y - chinY);
                float fadeB = smoothstep(106.0, 160.0, pos.x) * smoothstep(designSize.x - 106.0, designSize.x - 160.0, pos.x);
                float travelB = 0.62 + 0.38 * sin(pos.x * 0.025 - phase * 2.6);
                float intB = fadeB * (0.22 + energy * 0.84 * travelB);
                glow += ledCore * exp(-dyB * dyB * 1.10) * (0.52 * intB)
                      + ledColor * exp(-dyB * dyB * 0.050) * (0.26 * intB);
            }
            return glow;
        }

        // Classic 393×852 portrait iPhone LEDs
        for (int i = 0; i < 5; i++) {
            float fi = float(i);
            float2 center = float2(278.0 + fi * 15.5, 34.0);
            float d = length(pos - center);
            float threshold = fi * 0.19;
            float lit = smoothstep(threshold - 0.08, threshold + 0.14, level);
            float pipPower = mix(0.14, 1.0, lit);
            float core = exp(-d * d * 0.34);
            float halo = exp(-d * d * 0.018);
            glow += ledCore * core * (0.95 * pipPower) + ledColor * halo * (0.34 * pipPower);
        }

        // Precision recessed optical light-guide slit along right shoulder & lower LCD edge
        // Segment A: right edge hairline slit (x = 381.5, y: 112..588)
        if (pos.y > 96.0 && pos.y < 606.0) {
            float dyA = abs(pos.x - 381.5);
            float endFadeA = smoothstep(104.0, 148.0, pos.y) * smoothstep(598.0, 554.0, pos.y);
            float travelA = 0.65 + 0.35 * sin(pos.y * 0.022 - phase * 3.1);
            float intensityA = endFadeA * (0.20 + energy * 0.80 * travelA);
            glow += ledCore * exp(-dyA * dyA * 1.15) * (0.48 * intensityA)
                  + ledColor * exp(-dyA * dyA * 0.055) * (0.24 * intensityA);
        }

        // Segment B: lower LCD bezel under-glow slit (y = 832.5, x: 116..352)
        if (pos.x > 100.0 && pos.x < 368.0) {
            float dxB = abs(pos.y - 832.5);
            float endFadeB = smoothstep(110.0, 152.0, pos.x) * smoothstep(358.0, 316.0, pos.x);
            float travelB = 0.60 + 0.40 * sin(pos.x * 0.030 - phase * 2.6);
            float intensityB = endFadeB * (0.22 + energy * 0.85 * travelB);
            glow += ledCore * exp(-dxB * dxB * 1.10) * (0.55 * intensityB)
                  + ledColor * exp(-dxB * dxB * 0.050) * (0.28 * intensityB);
        }

        // Segment C: subtle upper-left deck power pip beside playback mode key (x: 82, y: 34)
        {
            float dP = length(pos - float2(86.0, 34.0));
            float breathe = 0.62 + 0.38 * (0.5 + 0.5 * sin(phase * 1.9 + energy * 1.8));
            glow += ledCore * exp(-dP * dP * 0.42) * (0.72 * breathe)
                  + ledColor * exp(-dP * dP * 0.024) * (0.26 * breathe);
        }

        return glow;
    }

    // 10. Warm Satin Brushed Copper + Amber Micro-LEDs
    fragment half4 copperFragment(
        VertexOut in [[stage_in]],
        constant BodyUniforms& u [[buffer(0)]]
    ) {
        float2 uv = u.uvOffset + in.uv * u.uvScale;
        float2 pos = uv * u.designSize;

        float fineBrush = valueNoise(float2(pos.x * 0.038, pos.y * 2.85));
        float microBrush = valueNoise(float2(pos.x * 0.11 + 27.0, pos.y * 6.4));
        float satin = (fineBrush - 0.5) * 0.042 + (microBrush - 0.5) * 0.022;

        float2 shifted = uv + u.tilt * float2(0.20, 0.13);
        float band1 = exp(-pow((shifted.x * 0.72 + shifted.y * 0.42 - 0.58) * 3.1, 2.0));
        float band2 = exp(-pow((shifted.x * 0.80 - shifted.y * 0.36 - 0.18) * 3.8, 2.0));
        float topLift = clamp(1.0 - uv.y * 0.32, 0.0, 1.0);

        float3 baseCopper = float3(0.68, 0.41, 0.27);
        float3 deepCopper = float3(0.42, 0.22, 0.14);
        float3 brightCopper = float3(0.95, 0.71, 0.54);

        float3 col = mix(deepCopper, baseCopper, 0.46 + 0.44 * topLift + 0.12 * (1.0 - uv.x));
        col = mix(col, brightCopper, clamp(band1 * 0.46 + band2 * 0.24, 0.0, 0.72));
        col += satin * float3(1.05, 0.82, 0.66);

        // Subtle warm white-amber micro LED accents
        col += evaluateChassisLEDs(
            pos, u.designSize, u.phase, u.energy,
            float3(1.0, 0.56, 0.16),
            float3(1.0, 0.88, 0.68),
            0.16
        ) * 0.82;

        float grain = (hash21(pos * 1.15) - 0.5) * u.grain;
        col = clamp(col + grain, 0.0, 1.0);
        return half4(half3(col), half(1.0));
    }

    // 11. Oxidized Dark Copper / Patinated Bronze + Warm Ember LEDs
    fragment half4 copperDarkFragment(
        VertexOut in [[stage_in]],
        constant BodyUniforms& u [[buffer(0)]]
    ) {
        float2 uv = u.uvOffset + in.uv * u.uvScale;
        float2 pos = uv * u.designSize;

        float fineBrush = valueNoise(float2(pos.x * 0.042, pos.y * 2.9));
        float patina = fbm2(pos * 0.011 + float2(4.2, 11.6));
        float satin = (fineBrush - 0.5) * 0.032 + (patina - 0.5) * 0.035;

        float2 shifted = uv + u.tilt * float2(0.22, 0.14);
        float sheen = exp(-pow((shifted.x * 0.68 + shifted.y * 0.44 - 0.56) * 3.0, 2.0));
        float rim = exp(-pow((shifted.x * 0.85 - shifted.y * 0.30 - 0.15) * 4.2, 2.0));

        float3 obsidianBronze = float3(0.115, 0.072, 0.056);
        float3 midCopper = float3(0.26, 0.15, 0.105);
        float3 specCopper = float3(0.64, 0.37, 0.23);

        float3 col = mix(obsidianBronze, midCopper, 0.35 + 0.45 * (1.0 - uv.y * 0.5));
        col = mix(col, specCopper, clamp(sheen * 0.38 + rim * 0.18, 0.0, 0.56));
        col += satin * float3(0.95, 0.68, 0.52);

        col += evaluateChassisLEDs(
            pos, u.designSize, u.phase, u.energy,
            float3(0.98, 0.44, 0.12),
            float3(1.0, 0.78, 0.45),
            0.18
        );

        float grain = (hash21(pos * 1.2) - 0.5) * u.grain;
        col = clamp(col + grain, 0.0, 1.0);
        return half4(half3(col), half(1.0));
    }

    // 12. Dark Glow: Matte Stealth Obsidian + Audio-Reactive Signal-Amber LEDs
    fragment half4 darkGlowFragment(
        VertexOut in [[stage_in]],
        constant BodyUniforms& u [[buffer(0)]]
    ) {
        float2 uv = u.uvOffset + in.uv * u.uvScale;
        float2 pos = uv * u.designSize;

        float microBead = valueNoise(pos * 0.65);
        float2 shifted = uv + u.tilt * float2(0.16, 0.12);
        float softSpec = exp(-pow((shifted.x * 0.75 + shifted.y * 0.45 - 0.55) * 2.8, 2.0));

        float3 col = mix(float3(0.052, 0.055, 0.062), float3(0.088, 0.092, 0.102), 1.0 - uv.y * 0.55);
        col += softSpec * float3(0.042, 0.045, 0.052);
        col += (microBead - 0.5) * 0.012;

        // Precision amber-orange audio-reactive LED array & chassis slits
        col += evaluateChassisLEDs(
            pos, u.designSize, u.phase, u.energy,
            float3(0.98, 0.40, 0.10),
            float3(1.0, 0.78, 0.44),
            0.22
        ) * 1.15;

        float grain = (hash21(pos * 1.25) - 0.5) * u.grain;
        col = clamp(col + grain, 0.0, 1.0);
        return half4(half3(col), half(1.0));
    }

    // 13. Mint Glow: Matte Smoked Graphite + Audio-Reactive Luminous Mint-Cyan LEDs
    fragment half4 mintGlowFragment(
        VertexOut in [[stage_in]],
        constant BodyUniforms& u [[buffer(0)]]
    ) {
        float2 uv = u.uvOffset + in.uv * u.uvScale;
        float2 pos = uv * u.designSize;

        float microBead = valueNoise(pos * 0.65 + float2(17.3, 9.1));
        float2 shifted = uv + u.tilt * float2(0.16, 0.12);
        float softSpec = exp(-pow((shifted.x * 0.72 + shifted.y * 0.48 - 0.54) * 2.8, 2.0));

        float3 col = mix(float3(0.062, 0.082, 0.082), float3(0.095, 0.122, 0.120), 1.0 - uv.y * 0.52);
        col += softSpec * float3(0.036, 0.062, 0.058);
        col += (microBead - 0.5) * 0.012;

        // Luminous mint-emerald LED array & optical slits pulsing with music
        col += evaluateChassisLEDs(
            pos, u.designSize, u.phase, u.energy,
            float3(0.14, 0.90, 0.66),
            float3(0.76, 1.0, 0.92),
            0.22
        ) * 1.12;

        float grain = (hash21(pos * 1.25) - 0.5) * u.grain;
        col = clamp(col + grain, 0.0, 1.0);
        return half4(half3(col), half(1.0));
    }
    """
}
