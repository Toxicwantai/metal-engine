#import "Renderer.h"
#import "ShaderTypes.h"

#import <Metal/Metal.h>
#import <QuartzCore/CAMetalLayer.h>
#import <AppKit/AppKit.h>

#include <cstdio>

Renderer::Renderer() {}
Renderer::~Renderer() {}

bool Renderer::init(void* nsWindowPtr, int drawableWidth, int drawableHeight)
{
    NSWindow* window = (__bridge NSWindow*)nsWindowPtr;

    device_ = MTLCreateSystemDefaultDevice();
    if (!device_) {
        fprintf(stderr, "Metal: no system default device\n");
        return false;
    }

    commandQueue_ = [device_ newCommandQueue];

    // CAMetalLayer attached to the GLFW window's content view.
    layer_ = [CAMetalLayer layer];
    layer_.device          = device_;
    layer_.pixelFormat     = MTLPixelFormatBGRA8Unorm_sRGB;
    layer_.framebufferOnly = YES;
    layer_.opaque          = YES;

    NSView* view = window.contentView;
    view.wantsLayer = YES;
    view.layer      = layer_;

    drawableW_ = drawableWidth;
    drawableH_ = drawableHeight;
    layer_.drawableSize = CGSizeMake(drawableWidth, drawableHeight);

    // Load metallib produced by CMake custom command.
    NSError* err = nil;
    NSString* path = [NSString stringWithUTF8String:METAL_LIB_PATH];
    library_ = [device_ newLibraryWithFile:path error:&err];
    if (!library_) {
        fprintf(stderr, "Metal: failed to load library at %s: %s\n",
                METAL_LIB_PATH,
                err ? err.localizedDescription.UTF8String : "(no error)");
        return false;
    }

    id<MTLFunction> vfn = [library_ newFunctionWithName:@"vertex_main"];
    id<MTLFunction> ffn = [library_ newFunctionWithName:@"fragment_main"];
    if (!vfn || !ffn) {
        fprintf(stderr, "Metal: missing shader functions\n");
        return false;
    }

    MTLRenderPipelineDescriptor* pd = [[MTLRenderPipelineDescriptor alloc] init];
    pd.vertexFunction   = vfn;
    pd.fragmentFunction = ffn;
    pd.colorAttachments[0].pixelFormat = layer_.pixelFormat;
    pd.depthAttachmentPixelFormat      = MTLPixelFormatDepth32Float;
    pd.label = @"MainPipeline";

    pipeline_ = [device_ newRenderPipelineStateWithDescriptor:pd error:&err];
    if (!pipeline_) {
        fprintf(stderr, "Metal: pipeline error: %s\n",
                err ? err.localizedDescription.UTF8String : "(?)");
        return false;
    }

    MTLDepthStencilDescriptor* dd = [[MTLDepthStencilDescriptor alloc] init];
    dd.depthCompareFunction = MTLCompareFunctionLess;
    dd.depthWriteEnabled    = YES;
    depthState_ = [device_ newDepthStencilStateWithDescriptor:dd];

    buildDepthTexture(drawableWidth, drawableHeight);
    return true;
}

void Renderer::buildDepthTexture(int w, int h) {
    if (w <= 0 || h <= 0) return;
    MTLTextureDescriptor* td =
        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatDepth32Float
                                                           width:w
                                                          height:h
                                                       mipmapped:NO];
    td.usage       = MTLTextureUsageRenderTarget;
    td.storageMode = MTLStorageModePrivate;
    depthTexture_  = [device_ newTextureWithDescriptor:td];
    depthTexture_.label = @"DepthBuffer";
}

void Renderer::resize(int drawableWidth, int drawableHeight) {
    if (drawableWidth == drawableW_ && drawableHeight == drawableH_) return;
    drawableW_ = drawableWidth;
    drawableH_ = drawableHeight;
    layer_.drawableSize = CGSizeMake(drawableWidth, drawableHeight);
    buildDepthTexture(drawableWidth, drawableHeight);
}

int Renderer::uploadMesh(const MeshData& m) {
    GpuMesh gm{};
    gm.indexCount = (uint32_t)m.indices.size();

    gm.vertexBuffer = [device_ newBufferWithBytes:m.vertices.data()
                                           length:m.vertices.size() * sizeof(Vertex)
                                          options:MTLResourceStorageModeShared];
    gm.indexBuffer  = [device_ newBufferWithBytes:m.indices.data()
                                           length:m.indices.size() * sizeof(uint32_t)
                                          options:MTLResourceStorageModeShared];
    meshes_.push_back(gm);
    return (int)meshes_.size() - 1;
}

void Renderer::renderFrame(const Camera& cam,
                           const std::vector<RenderObject>& objects,
                           simd_float3 lightPos,
                           simd_float3 lightColor,
                           double /*timeSec*/)
{
    @autoreleasepool {
        id<CAMetalDrawable> drawable = [layer_ nextDrawable];
        if (!drawable) return;

        MTLRenderPassDescriptor* rpd = [MTLRenderPassDescriptor renderPassDescriptor];
        rpd.colorAttachments[0].texture     = drawable.texture;
        rpd.colorAttachments[0].loadAction  = MTLLoadActionClear;
        rpd.colorAttachments[0].storeAction = MTLStoreActionStore;
        rpd.colorAttachments[0].clearColor  = MTLClearColorMake(0.06, 0.07, 0.10, 1.0);

        rpd.depthAttachment.texture     = depthTexture_;
        rpd.depthAttachment.loadAction  = MTLLoadActionClear;
        rpd.depthAttachment.storeAction = MTLStoreActionDontCare;
        rpd.depthAttachment.clearDepth  = 1.0;

        id<MTLCommandBuffer> cmd = [commandQueue_ commandBuffer];
        id<MTLRenderCommandEncoder> enc = [cmd renderCommandEncoderWithDescriptor:rpd];
        enc.label = @"MainPass";

        [enc setRenderPipelineState:pipeline_];
        [enc setDepthStencilState:depthState_];
        [enc setCullMode:MTLCullModeBack];
        [enc setFrontFacingWinding:MTLWindingCounterClockwise];

        float aspect = (drawableH_ > 0) ? (float)drawableW_ / (float)drawableH_ : 1.0f;
        simd_float4x4 V = cam.viewMatrix();
        simd_float4x4 P = cam.projectionMatrix(aspect);

        for (const RenderObject& obj : objects) {
            const GpuMesh& gm = meshes_[obj.meshIndex];

            Uniforms u;
            u.model        = obj.transform;
            u.view         = V;
            u.projection   = P;
            u.normalMatrix = mat::normalMatrix(obj.transform);

            FragmentUniforms f;
            f.cameraPos       = cam.position;
            f.lightPos        = lightPos;
            f.lightColor      = lightColor;
            f.objectColor     = obj.color;
            f.shininess       = 48.0f;
            f.ambientStrength = 0.18f;

            [enc setVertexBuffer:gm.vertexBuffer offset:0 atIndex:0];
            [enc setVertexBytes:&u length:sizeof(u) atIndex:1];
            [enc setFragmentBytes:&f length:sizeof(f) atIndex:0];

            [enc drawIndexedPrimitives:MTLPrimitiveTypeTriangle
                            indexCount:gm.indexCount
                             indexType:MTLIndexTypeUInt32
                           indexBuffer:gm.indexBuffer
                     indexBufferOffset:0];
        }

        [enc endEncoding];
        [cmd presentDrawable:drawable];
        [cmd commit];
    }
}
