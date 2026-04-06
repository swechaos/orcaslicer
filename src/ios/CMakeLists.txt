cmake_minimum_required(VERSION 3.13)
project(OrcaSlicerIOS)

# iOS Bridge Library - Objective-C++ wrappers around libslic3r
# This produces a static library that Swift/UIKit apps can link against.

if (NOT SLIC3R_IOS)
    message(STATUS "Skipping iOS bridge (SLIC3R_IOS not set)")
    return()
endif()

set(BRIDGE_SOURCES
    OrcaSlicerBridge/OrcaSlicerBridge.h
    OrcaSlicerBridge/OrcaSlicerBridge.mm
)

add_library(OrcaSlicerBridge STATIC ${BRIDGE_SOURCES})

target_include_directories(OrcaSlicerBridge
    PUBLIC
        ${CMAKE_CURRENT_SOURCE_DIR}/OrcaSlicerBridge
    PRIVATE
        ${CMAKE_CURRENT_SOURCE_DIR}/../../src
)

target_link_libraries(OrcaSlicerBridge
    PRIVATE
        libslic3r
)

# Ensure Objective-C++ compilation for .mm files
set_source_files_properties(
    OrcaSlicerBridge/OrcaSlicerBridge.mm
    PROPERTIES
        COMPILE_FLAGS "-fobjc-arc"
)

# Set C++17 standard
target_compile_features(OrcaSlicerBridge PRIVATE cxx_std_17)

message(STATUS "iOS Bridge: OrcaSlicerBridge configured")
