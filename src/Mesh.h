#pragma once

#include "ShaderTypes.h"
#include <vector>
#include <cstdint>

struct MeshData {
    std::vector<Vertex>   vertices;
    std::vector<uint32_t> indices;
};

namespace Mesh {
    MeshData makeCube();
    MeshData makePlane(float size, int subdivisions = 1);
    MeshData makeSphere(float radius, int rings = 16, int segments = 24);
}
