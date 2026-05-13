#import "Renderer.h"
#import "Camera.h"
#import "Mesh.h"

#import <AppKit/AppKit.h>

#define GLFW_INCLUDE_NONE
#define GLFW_EXPOSE_NATIVE_COCOA
#include <GLFW/glfw3.h>
#include <GLFW/glfw3native.h>

#include <cstdio>
#include <cstdlib>
#include <cmath>
#include <chrono>
#include <vector>

// ---- shared input/camera state for GLFW callbacks ----
struct AppState {
    Camera*  cam      = nullptr;
    Renderer* renderer = nullptr;
    bool     firstMouse = true;
    double   lastX = 0.0;
    double   lastY = 0.0;
    bool     mouseCaptured = true;
};

static AppState g_app;

static void framebufferSizeCb(GLFWwindow*, int w, int h) {
    if (g_app.renderer) g_app.renderer->resize(w, h);
}

static void cursorPosCb(GLFWwindow*, double x, double y) {
    if (!g_app.cam || !g_app.mouseCaptured) return;
    if (g_app.firstMouse) {
        g_app.lastX = x;
        g_app.lastY = y;
        g_app.firstMouse = false;
        return;
    }
    double dx = x - g_app.lastX;
    double dy = y - g_app.lastY;
    g_app.lastX = x;
    g_app.lastY = y;
    g_app.cam->addYawPitch((float)dx, (float)dy);
}

static void keyCb(GLFWwindow* w, int key, int /*sc*/, int action, int /*mods*/) {
    if (action != GLFW_PRESS) return;
    if (key == GLFW_KEY_ESCAPE) {
        glfwSetWindowShouldClose(w, GLFW_TRUE);
    } else if (key == GLFW_KEY_TAB) {
        // toggle mouse capture so you can drag the window or click elsewhere
        g_app.mouseCaptured = !g_app.mouseCaptured;
        glfwSetInputMode(w, GLFW_CURSOR,
                         g_app.mouseCaptured ? GLFW_CURSOR_DISABLED : GLFW_CURSOR_NORMAL);
        g_app.firstMouse = true;
    }
}

static void errorCb(int code, const char* desc) {
    fprintf(stderr, "GLFW error %d: %s\n", code, desc);
}

int main(int /*argc*/, char** /*argv*/) {
    glfwSetErrorCallback(errorCb);
    if (!glfwInit()) {
        fprintf(stderr, "glfwInit failed\n");
        return 1;
    }

    glfwWindowHint(GLFW_CLIENT_API, GLFW_NO_API); // we manage Metal ourselves
    glfwWindowHint(GLFW_COCOA_RETINA_FRAMEBUFFER, GLFW_TRUE);
    glfwWindowHint(GLFW_RESIZABLE, GLFW_TRUE);

    int winW = 1280, winH = 800;
    GLFWwindow* window = glfwCreateWindow(winW, winH, "Metal Engine", nullptr, nullptr);
    if (!window) {
        fprintf(stderr, "glfwCreateWindow failed\n");
        glfwTerminate();
        return 1;
    }

    int fbW = 0, fbH = 0;
    glfwGetFramebufferSize(window, &fbW, &fbH);

    // Bridge to NSWindow for the Metal layer.
    NSWindow* nsWindow = glfwGetCocoaWindow(window);

    Camera cam;
    cam.position = { 3.0f, 2.0f, 6.0f };
    cam.yaw   = -110.0f;
    cam.pitch = -10.0f;

    Renderer renderer;
    if (!renderer.init((__bridge void*)nsWindow, fbW, fbH)) {
        fprintf(stderr, "Renderer init failed\n");
        glfwDestroyWindow(window);
        glfwTerminate();
        return 1;
    }

    int groundMesh = renderer.uploadMesh(Mesh::makePlane(40.0f, 20));
    int cubeMesh   = renderer.uploadMesh(Mesh::makeCube());
    int sphereMesh = renderer.uploadMesh(Mesh::makeSphere(0.5f, 24, 32));

    g_app.cam      = &cam;
    g_app.renderer = &renderer;

    glfwSetFramebufferSizeCallback(window, framebufferSizeCb);
    glfwSetCursorPosCallback(window, cursorPosCb);
    glfwSetKeyCallback(window, keyCb);
    glfwSetInputMode(window, GLFW_CURSOR, GLFW_CURSOR_DISABLED);
    if (glfwRawMouseMotionSupported())
        glfwSetInputMode(window, GLFW_RAW_MOUSE_MOTION, GLFW_TRUE);

    using clk = std::chrono::high_resolution_clock;
    auto tStart = clk::now();
    auto tPrev  = tStart;

    while (!glfwWindowShouldClose(window)) {
        glfwPollEvents();

        auto tNow = clk::now();
        float dt = std::chrono::duration<float>(tNow - tPrev).count();
        tPrev = tNow;
        double t = std::chrono::duration<double>(tNow - tStart).count();

        // movement input
        simd_float3 wish = {0, 0, 0};
        if (glfwGetKey(window, GLFW_KEY_W) == GLFW_PRESS) wish.z += 1.0f;
        if (glfwGetKey(window, GLFW_KEY_S) == GLFW_PRESS) wish.z -= 1.0f;
        if (glfwGetKey(window, GLFW_KEY_A) == GLFW_PRESS) wish.x -= 1.0f;
        if (glfwGetKey(window, GLFW_KEY_D) == GLFW_PRESS) wish.x += 1.0f;
        if (glfwGetKey(window, GLFW_KEY_SPACE)         == GLFW_PRESS) wish.y += 1.0f;
        if (glfwGetKey(window, GLFW_KEY_LEFT_CONTROL)  == GLFW_PRESS ||
            glfwGetKey(window, GLFW_KEY_LEFT_SHIFT)    == GLFW_PRESS) {
            // shift = boost handled separately; ctrl = down
        }
        if (glfwGetKey(window, GLFW_KEY_LEFT_CONTROL) == GLFW_PRESS ||
            glfwGetKey(window, GLFW_KEY_Q)            == GLFW_PRESS) wish.y -= 1.0f;
        bool boost = glfwGetKey(window, GLFW_KEY_LEFT_SHIFT) == GLFW_PRESS;
        cam.move(wish, dt, boost);

        // Build scene
        std::vector<RenderObject> objs;

        // Ground
        {
            RenderObject g;
            g.transform = mat::translate({0, 0, 0});
            g.color     = { 0.40f, 0.42f, 0.45f };
            g.meshIndex = groundMesh;
            objs.push_back(g);
        }

        // Three rotating cubes
        simd_float3 cubePositions[] = {
            {-2.0f, 0.5f,  0.0f},
            { 0.0f, 0.5f, -1.5f},
            { 2.2f, 0.5f,  0.5f},
        };
        simd_float3 cubeColors[] = {
            {0.85f, 0.35f, 0.30f},
            {0.30f, 0.70f, 0.85f},
            {0.95f, 0.80f, 0.30f},
        };
        for (int i = 0; i < 3; ++i) {
            RenderObject c;
            simd_float4x4 T = mat::translate(cubePositions[i]);
            simd_float4x4 R = mat::multiply(
                mat::rotateY((float)t * (0.6f + 0.2f * i)),
                mat::rotateX((float)t * 0.3f * (i + 1)));
            c.transform = mat::multiply(T, R);
            c.color     = cubeColors[i];
            c.meshIndex = cubeMesh;
            objs.push_back(c);
        }

        // Tall pillar cube
        {
            RenderObject p;
            p.transform = mat::multiply(
                mat::translate({0.0f, 1.5f, 3.0f}),
                mat::scale({0.6f, 3.0f, 0.6f}));
            p.color     = { 0.55f, 0.55f, 0.60f };
            p.meshIndex = cubeMesh;
            objs.push_back(p);
        }

        // Sphere
        {
            RenderObject s;
            s.transform = mat::translate({-3.0f, 0.5f, -2.0f});
            s.color     = { 0.55f, 0.90f, 0.55f };
            s.meshIndex = sphereMesh;
            objs.push_back(s);
        }

        // Orbiting light + visualize it as a small sphere
        simd_float3 lightPos = {
            (float)cos(t * 0.5) * 5.0f,
            3.5f,
            (float)sin(t * 0.5) * 5.0f
        };
        simd_float3 lightColor = { 1.0f, 0.95f, 0.85f };

        {
            RenderObject l;
            l.transform = mat::multiply(
                mat::translate(lightPos),
                mat::scale({0.4f, 0.4f, 0.4f}));
            l.color     = { 5.0f, 4.5f, 3.5f }; // glow-ish via overdrive
            l.meshIndex = sphereMesh;
            objs.push_back(l);
        }

        int curFbW, curFbH;
        glfwGetFramebufferSize(window, &curFbW, &curFbH);
        renderer.resize(curFbW, curFbH);

        renderer.renderFrame(cam, objs, lightPos, lightColor, t);
    }

    glfwDestroyWindow(window);
    glfwTerminate();
    return 0;
}
