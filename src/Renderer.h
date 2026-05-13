#pragma once

#include "Camera.h"
#include "Mesh.h"
#include <simd/simd.h>
#include <vector>
#include <string>

#ifdef __OBJC__
@class CAMetalLayer;
@protocol MTLDevice;
@protocol MTLCommandQueue;
@protocol MTLLibrary;
@protocol MTLRenderPipelineState;
@protocol MTLDepthStencilState;
@protocol MTLTexture;
@protocol MTLBuffer;
#endif

struct RenderObject {
    simd_float4x4 transform;
    simd_float3   color;
    int           meshIndex; // index into Renderer::meshes_
};

struct GpuMesh {
#ifdef __OBJC__
    id<MTLBuffer> vertexBuffer;
    id<MTLBuffer> indexBuffer;
#else
    void* vertexBuffer;
    void* indexBuffer;
#endif
    uint32_t indexCount;
};

class Renderer {
public:
    Renderer();
    ~Renderer();

    bool init(void* nsWindow, int drawableWidth, int drawableHeight);
    void resize(int drawableWidth, int drawableHeight);

    // Returns mesh index for use in RenderObject::meshIndex.
    int  uploadMesh(const MeshData& m);

    void renderFrame(const Camera& cam,
                     const std::vector<RenderObject>& objects,
                     simd_float3 lightPos,
                     simd_float3 lightColor,
                     double timeSec);

private:
    void buildDepthTexture(int w, int h);

#ifdef __OBJC__
    id<MTLDevice>               device_;
    id<MTLCommandQueue>         commandQueue_;
    id<MTLLibrary>              library_;
    id<MTLRenderPipelineState>  pipeline_;
    id<MTLDepthStencilState>    depthState_;
    id<MTLTexture>              depthTexture_;
    CAMetalLayer*               layer_;
#else
    void* device_;
    void* commandQueue_;
    void* library_;
    void* pipeline_;
    void* depthState_;
    void* depthTexture_;
    void* layer_;
#endif

    std::vector<GpuMesh> meshes_;
    int drawableW_ = 0;
    int drawableH_ = 0;
};
