#include <metal_stdlib>
#include <SwiftUI/SwiftUI_Metal.h>
using namespace metal;

// One travelling crest followed by a shallow trough. Attenuate at the edge
// so a card never samples its neighbour or develops a transparent seam.
[[ stitchable ]] half4 touchWave(float2 p, SwiftUI::Layer layer, float4 bounds,
                                 float2 origin, float t) {
    float2 size = max(bounds.zw, float2(1));
    float2 local = p - bounds.xy;
    // Negative coordinates encode a normalized origin for action-driven pulses.
    origin = saturate(origin.x <= -1.0 ? -origin - 1.0 : origin / size);
    float2 delta = local - origin * size;
    float r = length(delta);
    float reach = length(max(origin, 1.0 - origin) * size);
    float width = clamp(reach * 0.21, 15.0, 72.0);
    float phase = (r - (reach + width) * (1.0 - powr(max(0.0,1.0-t), 1.5))) / width;
    float2 edge = min(local, size - local);
    float envelope = smoothstep(0.0, 7.0, min(edge.x,edge.y)) *
                     smoothstep(0.0, 0.07, t) * (1.0 - smoothstep(0.45,1.0,t));
    float wave = exp(-phase*phase*2.6) * envelope;
    float strength = min(6.0, width * 0.14);
    float2 offset = delta / max(r,1.0) * (strength * sin(phase*4.6) * wave);
    half4 c = layer.sample(p + offset);
    c.rgb += half(0.09 * wave) * (c.a - c.rgb);
    return c;
}
