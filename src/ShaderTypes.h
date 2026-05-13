#ifndef SHADER_TYPES_H
#define SHADER_TYPES_H

#include <simd/simd.h>

struct Vertex {
    simd_float3 position;
    simd_float3 normal;
    simd_float2 uv;
};

struct Uniforms {
    simd_float4x4 model;
    simd_float4x4 view;
    simd_float4x4 projection;
    simd_float3x3 normalMatrix;
};

struct FragmentUniforms {
    simd_float3 cameraPos;
    simd_float3 lightPos;
    simd_float3 lightColor;
    simd_float3 objectColor;
    float       shininess;
    float       ambientStrength;
};

#endif
