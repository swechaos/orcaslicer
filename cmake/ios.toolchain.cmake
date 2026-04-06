# iOS CMake Toolchain File for OrcaSlicer
#
# Usage:
#   cmake -DCMAKE_TOOLCHAIN_FILE=cmake/ios.toolchain.cmake \
#         -DIOS_PLATFORM=OS \
#         -DCMAKE_BUILD_TYPE=Release \
#         ..
#
# Variables:
#   IOS_PLATFORM    - Target platform: OS (device) or SIMULATOR (x86_64/arm64 sim)
#   IOS_DEPLOYMENT_TARGET - Minimum iOS version (default: 16.0)
#   IOS_ARCH        - Target architecture (default: arm64)

# Standard settings
set(CMAKE_SYSTEM_NAME iOS)
set(CMAKE_SYSTEM_VERSION 1)
set(CMAKE_CROSSCOMPILING TRUE)

# Platform selection
if(NOT DEFINED IOS_PLATFORM)
    set(IOS_PLATFORM "OS")
endif()

# Minimum iOS deployment target
if(NOT DEFINED IOS_DEPLOYMENT_TARGET)
    set(IOS_DEPLOYMENT_TARGET "16.0")
endif()
set(CMAKE_OSX_DEPLOYMENT_TARGET "${IOS_DEPLOYMENT_TARGET}" CACHE STRING "Minimum iOS deployment version" FORCE)

# Architecture
if(NOT DEFINED IOS_ARCH)
    set(IOS_ARCH "arm64")
endif()
set(CMAKE_OSX_ARCHITECTURES "${IOS_ARCH}" CACHE STRING "Target iOS architecture" FORCE)

# SDK selection
if(IOS_PLATFORM STREQUAL "OS")
    set(CMAKE_OSX_SYSROOT "iphoneos" CACHE STRING "iOS SDK" FORCE)
    set(IOS_SDK_NAME "iphoneos")
elseif(IOS_PLATFORM STREQUAL "SIMULATOR")
    set(CMAKE_OSX_SYSROOT "iphonesimulator" CACHE STRING "iOS Simulator SDK" FORCE)
    set(IOS_SDK_NAME "iphonesimulator")
else()
    message(FATAL_ERROR "Unsupported IOS_PLATFORM value: ${IOS_PLATFORM}. Use OS or SIMULATOR.")
endif()

# Find the SDK path
execute_process(
    COMMAND xcrun --sdk ${IOS_SDK_NAME} --show-sdk-path
    OUTPUT_VARIABLE IOS_SDK_PATH
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
)
if(IOS_SDK_PATH)
    set(CMAKE_OSX_SYSROOT "${IOS_SDK_PATH}" CACHE STRING "iOS SDK path" FORCE)
endif()

# Compiler settings
set(CMAKE_C_COMPILER_WORKS TRUE)
set(CMAKE_CXX_COMPILER_WORKS TRUE)

# Find compilers via xcrun
execute_process(
    COMMAND xcrun --sdk ${IOS_SDK_NAME} --find clang
    OUTPUT_VARIABLE IOS_C_COMPILER
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
)
execute_process(
    COMMAND xcrun --sdk ${IOS_SDK_NAME} --find clang++
    OUTPUT_VARIABLE IOS_CXX_COMPILER
    OUTPUT_STRIP_TRAILING_WHITESPACE
    ERROR_QUIET
)

if(IOS_C_COMPILER)
    set(CMAKE_C_COMPILER "${IOS_C_COMPILER}" CACHE FILEPATH "C compiler" FORCE)
endif()
if(IOS_CXX_COMPILER)
    set(CMAKE_CXX_COMPILER "${IOS_CXX_COMPILER}" CACHE FILEPATH "C++ compiler" FORCE)
endif()

# Build settings
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_MACOSX_BUNDLE YES)

# iOS-specific compile flags
set(IOS_COMMON_FLAGS "-fembed-bitcode -miphoneos-version-min=${IOS_DEPLOYMENT_TARGET}")
if(IOS_PLATFORM STREQUAL "SIMULATOR")
    if(IOS_ARCH STREQUAL "arm64")
        set(IOS_COMMON_FLAGS "${IOS_COMMON_FLAGS} --target=arm64-apple-ios${IOS_DEPLOYMENT_TARGET}-simulator")
    else()
        set(IOS_COMMON_FLAGS "${IOS_COMMON_FLAGS} --target=x86_64-apple-ios${IOS_DEPLOYMENT_TARGET}-simulator")
    endif()
endif()

set(CMAKE_C_FLAGS_INIT "${IOS_COMMON_FLAGS}")
set(CMAKE_CXX_FLAGS_INIT "${IOS_COMMON_FLAGS} -std=c++17")
set(CMAKE_OBJC_FLAGS_INIT "${IOS_COMMON_FLAGS}")
set(CMAKE_OBJCXX_FLAGS_INIT "${IOS_COMMON_FLAGS} -std=c++17")

# Linker flags
set(CMAKE_EXE_LINKER_FLAGS_INIT "-fembed-bitcode")
set(CMAKE_SHARED_LINKER_FLAGS_INIT "-fembed-bitcode")
set(CMAKE_MODULE_LINKER_FLAGS_INIT "-fembed-bitcode")

# Static libraries only for iOS
set(BUILD_SHARED_LIBS OFF CACHE BOOL "Build shared libraries" FORCE)

# Search paths - only search within the SDK and prefix path
set(CMAKE_FIND_ROOT_PATH "${CMAKE_OSX_SYSROOT}" "${CMAKE_PREFIX_PATH}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

# Disable features not available on iOS
set(SLIC3R_GUI OFF CACHE BOOL "Disable GUI for iOS library build" FORCE)
set(BUILD_TESTS OFF CACHE BOOL "Disable tests for iOS cross-compile" FORCE)
set(SLIC3R_BUILD_SANDBOXES OFF CACHE BOOL "Disable sandboxes for iOS" FORCE)
set(ORCA_TOOLS OFF CACHE BOOL "Disable tools for iOS" FORCE)

# Define iOS target for conditional compilation
add_definitions(-DTARGET_OS_IOS_ORCA=1)
add_definitions(-DSLIC3R_IOS=1)

# Disable desktop-only dependencies
set(SLIC3R_IOS ON CACHE BOOL "Building for iOS" FORCE)

message(STATUS "")
message(STATUS "=== OrcaSlicer iOS Toolchain ===")
message(STATUS "  Platform:          ${IOS_PLATFORM}")
message(STATUS "  Architecture:      ${IOS_ARCH}")
message(STATUS "  Deployment Target: ${IOS_DEPLOYMENT_TARGET}")
message(STATUS "  SDK:               ${CMAKE_OSX_SYSROOT}")
message(STATUS "  C Compiler:        ${CMAKE_C_COMPILER}")
message(STATUS "  CXX Compiler:      ${CMAKE_CXX_COMPILER}")
message(STATUS "================================")
message(STATUS "")
