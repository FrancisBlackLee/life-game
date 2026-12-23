cmake_minimum_required(VERSION 3.21)

project(proto_native LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# Path to a godot-cpp 4.7 source checkout (the one containing its CMakeLists.txt).
# Can be passed with -DGODOT_CPP_DIR=... or set through the GODOT_CPP_DIR environment variable.
set(GODOT_CPP_DIR "" CACHE PATH "Path to the godot-cpp 4.7 source directory")
if(NOT GODOT_CPP_DIR AND DEFINED ENV{GODOT_CPP_DIR})
    set(GODOT_CPP_DIR "$ENV{GODOT_CPP_DIR}")
endif()
if(NOT GODOT_CPP_DIR AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/../godot-cpp/CMakeLists.txt")
    set(GODOT_CPP_DIR "${CMAKE_CURRENT_SOURCE_DIR}/../godot-cpp")
endif()

get_filename_component(GODOT_CPP_DIR "${GODOT_CPP_DIR}" ABSOLUTE BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
if(NOT EXISTS "${GODOT_CPP_DIR}/CMakeLists.txt")
    message(FATAL_ERROR
        "godot-cpp source directory not found: '${GODOT_CPP_DIR}'\n"
        "Pass its location with -DGODOT_CPP_DIR=<path-to-godot-cpp>, for example:\n"
        "  cmake -S native -B native/build -A x64 -DGODOT_CPP_DIR=D:/path/to/godot-cpp")
endif()

# Godot scans resource directories; keep CMake build output out of the editor import.
file(WRITE "${CMAKE_BINARY_DIR}/.gdignore" "")

# Build godot-cpp as part of this CMake project.
set(GODOTCPP_TARGET "template_release" CACHE STRING "" FORCE)
set(GODOTCPP_API_VERSION "4.7" CACHE STRING "" FORCE)
set(GODOTCPP_USE_STATIC_CPP ON CACHE BOOL "" FORCE)
set(GODOTCPP_ENABLE_TESTING OFF CACHE BOOL "" FORCE)
add_subdirectory("${GODOT_CPP_DIR}" "${CMAKE_BINARY_DIR}/godot-cpp")

add_library(proto_native SHARED)
target_sources(proto_native PRIVATE src/proto_native.cpp)
target_link_libraries(proto_native PRIVATE godot-cpp)

set_target_properties(proto_native PROPERTIES
    PREFIX ""
    OUTPUT_NAME "proto_native.windows.release.x86_64"
    RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_SOURCE_DIR}/bin>"
    LIBRARY_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_SOURCE_DIR}/bin>"
    PDB_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}"
    POSITION_INDEPENDENT_CODE ON
)

# v0.20: OpenMP multithreading for the native kernels (optional fallback).
find_package(OpenMP)
if(OpenMP_CXX_FOUND)
    target_link_libraries(proto_native PRIVATE OpenMP::OpenMP_CXX)
    target_compile_definitions(proto_native PRIVATE PROTO_NATIVE_OPENMP=1)
    message(STATUS "ProtoNative: OpenMP enabled (${OpenMP_CXX_FLAGS})")
else()
    message(WARNING "ProtoNative: OpenMP not found; building serial kernels")
endif()
