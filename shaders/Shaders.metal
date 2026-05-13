#include <metal_stdlib>
#include "ShaderTypes.h"

using namespace metal;

struct VSOut {
    float4 clipPos [[position]];
    float3 worldPos;
    float3 normal;
    float2 uv;
};

vertex VSOut vertex_main(uint vid                            [[vertex_id]],
                         const device Vertex*   vertices    [[buffer(0)]],
                         constant     Uniforms& u           [[buffer(1)]])
{
    Vertex v = vertices[vid];
    float4 world = u.model * float4(v.position, 1.0);

    VSOut o;
    o.clipPos  = u.projection * u.view * world;
    o.worldPos = world.xyz;
    o.normal   = u.normalMatrix * v.normal;
    o.uv       = v.uv;
    return o;
}

// Procedural checker texture so we don't need image loading yet.
static float checker(float2 uv, float scale) {
    float2 p = floor(uv * scale);
    return fmod(p.x + p.y, 2.0);
}

fragment float4 fragment_main(VSOut in                              [[stage_in]],
                              constant FragmentUniforms& f          [[buffer(0)]])
{
    float3 N = normalize(in.normal);
    float3 L = normalize(f.lightPos - in.worldPos);
    float3 V = normalize(f.cameraPos - in.worldPos);
    float3 H = normalize(L + V);

    float3 base = f.objectColor;
    // subtle checker pattern for spatial sense
    float c = mix(0.85, 1.0, checker(in.uv, 4.0));
    base *= c;

    float3 ambient  = f.ambientStrength * base;
    float  diff     = max(dot(N, L), 0.0);
    float3 diffuse  = diff * f.lightColor * base;
    float  spec     = pow(max(dot(N, H), 0.0), f.shininess);
    float3 specular = spec * f.lightColor * 0.6;

    // simple distance attenuation
    float  d = length(f.lightPos - in.worldPos);
    float  att = 1.0 / (1.0 + 0.05 * d + 0.01 * d * d);

    float3 color = ambient + (diffuse + specular) * att;
    // gamma-ish (we use sRGB target, this just lifts blacks)
    color = pow(color, float3(0.95));
    return float4(color, 1.0);
}
