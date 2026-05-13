cmake_minimum_required(VERSION 3.20)
project(metal_engine LANGUAGES CXX OBJCXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_OBJCXX_STANDARD 17)
set(CMAKE_OBJCXX_STANDARD_REQUIRED ON)

find_package(glfw3 REQUIRED CONFIG)

add_executable(metal_engine
    src/main.mm
    src/Renderer.mm
    src/Mesh.cpp
    src/Camera.cpp
)

target_include_directories(metal_engine PRIVATE src)

set_source_files_properties(
    src/main.mm
    src/Renderer.mm
    PROPERTIES COMPILE_FLAGS "-fobjc-arc"
)

target_link_libraries(metal_engine PRIVATE
    glfw
    "-framework Metal"
    "-framework MetalKit"
    "-framework Foundation"
    "-framework QuartzCore"
    "-framework Cocoa"
    "-framework AppKit"
)

# --- Metal shader compilation: .metal -> .air -> .metallib ---
set(METAL_SRC   ${CMAKE_SOURCE_DIR}/shaders/Shaders.metal)
set(METAL_HDR   ${CMAKE_SOURCE_DIR}/src/ShaderTypes.h)
set(METAL_AIR   ${CMAKE_BINARY_DIR}/Shaders.air)
set(METAL_LIB   ${CMAKE_BINARY_DIR}/default.metallib)

add_custom_command(
    OUTPUT  ${METAL_AIR}
    COMMAND xcrun -sdk macosx metal -I${CMAKE_SOURCE_DIR}/src -c ${METAL_SRC} -o ${METAL_AIR}
    DEPENDS ${METAL_SRC} ${METAL_HDR}
    COMMENT "Compiling Metal shader -> AIR"
)

add_custom_command(
    OUTPUT  ${METAL_LIB}
    COMMAND xcrun -sdk macosx metallib ${METAL_AIR} -o ${METAL_LIB}
    DEPENDS ${METAL_AIR}
    COMMENT "Linking Metal AIR -> metallib"
)

add_custom_target(metal_shaders ALL DEPENDS ${METAL_LIB})
add_dependencies(metal_engine metal_shaders)

target_compile_definitions(metal_engine PRIVATE
    METAL_LIB_PATH="${CMAKE_BINARY_DIR}/default.metallib"
)
