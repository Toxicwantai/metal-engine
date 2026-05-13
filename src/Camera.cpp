#include "Camera.h"
#include <cmath>
#include <algorithm>

namespace mat {

simd_float4x4 identity() {
    return (simd_float4x4){
        (simd_float4){1, 0, 0, 0},
        (simd_float4){0, 1, 0, 0},
        (simd_float4){0, 0, 1, 0},
        (simd_float4){0, 0, 0, 1},
    };
}

simd_float4x4 translate(simd_float3 t) {
    simd_float4x4 m = identity();
    m.columns[3] = (simd_float4){ t.x, t.y, t.z, 1.0f };
    return m;
}

simd_float4x4 scale(simd_float3 s) {
    return (simd_float4x4){
        (simd_float4){s.x, 0, 0, 0},
        (simd_float4){0, s.y, 0, 0},
        (simd_float4){0, 0, s.z, 0},
        (simd_float4){0,   0, 0, 1},
    };
}

simd_float4x4 rotateY(float a) {
    float c = cosf(a), s = sinf(a);
    return (simd_float4x4){
        (simd_float4){ c, 0,-s, 0},
        (simd_float4){ 0, 1, 0, 0},
        (simd_float4){ s, 0, c, 0},
        (simd_float4){ 0, 0, 0, 1},
    };
}

simd_float4x4 rotateX(float a) {
    float c = cosf(a), s = sinf(a);
    return (simd_float4x4){
        (simd_float4){1, 0, 0, 0},
        (simd_float4){0, c, s, 0},
        (simd_float4){0,-s, c, 0},
        (simd_float4){0, 0, 0, 1},
    };
}

simd_float4x4 multiply(simd_float4x4 a, simd_float4x4 b) {
    return simd_mul(a, b);
}

simd_float3x3 normalMatrix(simd_float4x4 model) {
    simd_float3x3 m3 = (simd_float3x3){
        (simd_float3){ model.columns[0].x, model.columns[0].y, model.columns[0].z },
        (simd_float3){ model.columns[1].x, model.columns[1].y, model.columns[1].z },
        (simd_float3){ model.columns[2].x, model.columns[2].y, model.columns[2].z },
    };
    return simd_transpose(simd_inverse(m3));
}

} // namespace mat

static constexpr float DEG2RAD = 3.14159265358979323846f / 180.0f;

void Camera::addYawPitch(float dx, float dy) {
    yaw   += dx * mouseSensitivity;
    pitch -= dy * mouseSensitivity; // invert: moving mouse up looks up
    if (pitch >  89.0f) pitch =  89.0f;
    if (pitch < -89.0f) pitch = -89.0f;
}

simd_float3 Camera::forward() const {
    float y = yaw * DEG2RAD;
    float p = pitch * DEG2RAD;
    return simd_normalize((simd_float3){
        cosf(y) * cosf(p),
        sinf(p),
        sinf(y) * cosf(p),
    });
}

simd_float3 Camera::right() const {
    return simd_normalize(simd_cross(forward(), (simd_float3){0, 1, 0}));
}

simd_float3 Camera::up() const {
    return simd_normalize(simd_cross(right(), forward()));
}

void Camera::move(simd_float3 wishLocal, float dt, bool boost) {
    float len = simd_length(wishLocal);
    if (len < 1e-6f) return;
    wishLocal /= len;
    simd_float3 fwd = forward();
    // ground-plane forward so W/S doesn't fly when looking down
    simd_float3 fwdFlat = simd_normalize((simd_float3){fwd.x, 0.0f, fwd.z});
    simd_float3 r = right();
    simd_float3 worldDir =
          r       * wishLocal.x
        + (simd_float3){0,1,0} * wishLocal.y
        + fwdFlat * wishLocal.z;
    if (simd_length(worldDir) > 1e-6f) worldDir = simd_normalize(worldDir);
    float speed = moveSpeed * (boost ? boostMul : 1.0f);
    position += worldDir * speed * dt;
}

simd_float4x4 Camera::viewMatrix() const {
    simd_float3 eye    = position;
    simd_float3 fwd    = forward();
    simd_float3 center = eye + fwd;
    simd_float3 worldUp = {0, 1, 0};

    simd_float3 f = simd_normalize(center - eye);
    simd_float3 s = simd_normalize(simd_cross(f, worldUp));
    simd_float3 u = simd_cross(s, f);

    simd_float4x4 v;
    v.columns[0] = (simd_float4){ s.x, u.x, -f.x, 0 };
    v.columns[1] = (simd_float4){ s.y, u.y, -f.y, 0 };
    v.columns[2] = (simd_float4){ s.z, u.z, -f.z, 0 };
    v.columns[3] = (simd_float4){
        -simd_dot(s, eye),
        -simd_dot(u, eye),
         simd_dot(f, eye),
         1.0f
    };
    return v;
}

simd_float4x4 Camera::projectionMatrix(float aspect) const {
    // Metal NDC: x,y in [-1,1], z in [0,1]. Right-handed, -Z forward.
    float fy = fovYDegrees * DEG2RAD;
    float ys = 1.0f / tanf(fy * 0.5f);
    float xs = ys / aspect;
    float zs = zFar / (zNear - zFar);

    simd_float4x4 p;
    p.columns[0] = (simd_float4){ xs,  0,         0,  0 };
    p.columns[1] = (simd_float4){  0, ys,         0,  0 };
    p.columns[2] = (simd_float4){  0,  0,        zs, -1 };
    p.columns[3] = (simd_float4){  0,  0, zs * zNear, 0 };
    return p;
}
