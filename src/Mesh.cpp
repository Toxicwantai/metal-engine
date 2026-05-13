#include "Mesh.h"
#include <cmath>

namespace Mesh {

MeshData makeCube() {
    MeshData m;
    m.vertices.reserve(24);
    m.indices.reserve(36);

    struct Face {
        simd_float3 normal;
        simd_float3 v[4]; // CCW when viewed from outside
    };

    const float s = 0.5f;
    Face faces[6] = {
        // +X
        {{ 1, 0, 0}, {{ s,-s, s},{ s,-s,-s},{ s, s,-s},{ s, s, s}}},
        // -X
        {{-1, 0, 0}, {{-s,-s,-s},{-s,-s, s},{-s, s, s},{-s, s,-s}}},
        // +Y
        {{ 0, 1, 0}, {{-s, s, s},{ s, s, s},{ s, s,-s},{-s, s,-s}}},
        // -Y
        {{ 0,-1, 0}, {{-s,-s,-s},{ s,-s,-s},{ s,-s, s},{-s,-s, s}}},
        // +Z
        {{ 0, 0, 1}, {{-s,-s, s},{ s,-s, s},{ s, s, s},{-s, s, s}}},
        // -Z
        {{ 0, 0,-1}, {{ s,-s,-s},{-s,-s,-s},{-s, s,-s},{ s, s,-s}}},
    };

    simd_float2 uvs[4] = { {0,0}, {1,0}, {1,1}, {0,1} };

    for (int f = 0; f < 6; ++f) {
        uint32_t base = (uint32_t)m.vertices.size();
        for (int i = 0; i < 4; ++i) {
            m.vertices.push_back({ faces[f].v[i], faces[f].normal, uvs[i] });
        }
        m.indices.push_back(base + 0);
        m.indices.push_back(base + 1);
        m.indices.push_back(base + 2);
        m.indices.push_back(base + 0);
        m.indices.push_back(base + 2);
        m.indices.push_back(base + 3);
    }
    return m;
}

MeshData makePlane(float size, int subdivisions) {
    if (subdivisions < 1) subdivisions = 1;
    MeshData m;
    int n = subdivisions + 1;
    m.vertices.reserve(n * n);
    m.indices.reserve(subdivisions * subdivisions * 6);

    float half = size * 0.5f;
    for (int z = 0; z < n; ++z) {
        for (int x = 0; x < n; ++x) {
            float fx = (float)x / (float)subdivisions;
            float fz = (float)z / (float)subdivisions;
            Vertex v;
            v.position = { -half + fx * size, 0.0f, -half + fz * size };
            v.normal   = { 0.0f, 1.0f, 0.0f };
            v.uv       = { fx * (float)subdivisions, fz * (float)subdivisions };
            m.vertices.push_back(v);
        }
    }
    for (int z = 0; z < subdivisions; ++z) {
        for (int x = 0; x < subdivisions; ++x) {
            uint32_t i0 = z * n + x;
            uint32_t i1 = i0 + 1;
            uint32_t i2 = i0 + n;
            uint32_t i3 = i2 + 1;
            m.indices.push_back(i0);
            m.indices.push_back(i2);
            m.indices.push_back(i1);
            m.indices.push_back(i1);
            m.indices.push_back(i2);
            m.indices.push_back(i3);
        }
    }
    return m;
}

MeshData makeSphere(float radius, int rings, int segments) {
    MeshData m;
    m.vertices.reserve((rings + 1) * (segments + 1));
    m.indices.reserve(rings * segments * 6);

    const float PI = 3.14159265358979323846f;
    for (int r = 0; r <= rings; ++r) {
        float v = (float)r / (float)rings;
        float phi = v * PI;
        for (int s = 0; s <= segments; ++s) {
            float u = (float)s / (float)segments;
            float theta = u * 2.0f * PI;
            simd_float3 n = {
                sinf(phi) * cosf(theta),
                cosf(phi),
                sinf(phi) * sinf(theta)
            };
            Vertex vert;
            vert.normal   = n;
            vert.position = { n.x * radius, n.y * radius, n.z * radius };
            vert.uv       = { u, v };
            m.vertices.push_back(vert);
        }
    }
    int stride = segments + 1;
    for (int r = 0; r < rings; ++r) {
        for (int s = 0; s < segments; ++s) {
            uint32_t a = r * stride + s;
            uint32_t b = a + 1;
            uint32_t c = a + stride;
            uint32_t d = c + 1;
            m.indices.push_back(a);
            m.indices.push_back(c);
            m.indices.push_back(b);
            m.indices.push_back(b);
            m.indices.push_back(c);
            m.indices.push_back(d);
        }
    }
    return m;
}

} // namespace Mesh
