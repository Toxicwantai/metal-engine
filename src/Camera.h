#pragma once

#include <simd/simd.h>

class Camera {
public:
    simd_float3 position { 0.0f, 1.6f, 5.0f };
    float yaw   = -90.0f; // degrees, around +Y; -90 looks down -Z
    float pitch =   0.0f;

    float fovYDegrees = 60.0f;
    float zNear       = 0.05f;
    float zFar        = 200.0f;

    float moveSpeed     = 4.0f;   // m/s
    float boostMul      = 2.5f;
    float mouseSensitivity = 0.1f;

    void addYawPitch(float dx, float dy);
    void move(simd_float3 wishLocal, float dt, bool boost);

    simd_float3 forward() const;
    simd_float3 right()   const;
    simd_float3 up()      const;

    simd_float4x4 viewMatrix() const;
    simd_float4x4 projectionMatrix(float aspect) const;
};

// Matrix / math helpers shared by Camera + scene code.
namespace mat {
    simd_float4x4 identity();
    simd_float4x4 translate(simd_float3 t);
    simd_float4x4 scale(simd_float3 s);
    simd_float4x4 rotateY(float radians);
    simd_float4x4 rotateX(float radians);
    simd_float4x4 multiply(simd_float4x4 a, simd_float4x4 b);
    simd_float3x3 normalMatrix(simd_float4x4 model);
}
