# iOS-specific dependency configuration for OrcaSlicer
#
# This file configures the build of dependencies for iOS (arm64).
# It excludes desktop-only dependencies (wxWidgets, GLEW, GLFW, OpenCSG, WebView2)
# and configures iOS-appropriate settings for the remaining deps.

# Ensure SDK availability warnings are treated as errors
set(DEP_WERRORS_SDK "-Werror=partial-availability -Werror=unguarded-availability -Werror=unguarded-availability-new")

set(DEP_CMAKE_OPTS
    "-DCMAKE_POSITION_INDEPENDENT_CODE=ON"
    "-DCMAKE_SYSTEM_NAME=iOS"
    "-DCMAKE_OSX_SYSROOT=${CMAKE_OSX_SYSROOT}"
    "-DCMAKE_OSX_DEPLOYMENT_TARGET=${DEP_OSX_TARGET}"
    "-DCMAKE_OSX_ARCHITECTURES=${CMAKE_OSX_ARCHITECTURES}"
    "-DCMAKE_CXX_FLAGS=${DEP_WERRORS_SDK}"
    "-DCMAKE_C_FLAGS=${DEP_WERRORS_SDK}"
    "-DCMAKE_FIND_FRAMEWORK=LAST"
    "-DCMAKE_FIND_APPBUNDLE=LAST"
    "-DBUILD_SHARED_LIBS=OFF"
)

include("deps-unix-common.cmake")

# Note: The following desktop-only dependencies are intentionally excluded:
#   - wxWidgets (no iOS backend; replaced by native SwiftUI/UIKit)
#   - GLEW (OpenGL extension wrangler; iOS uses Metal)
#   - GLFW (desktop window management; iOS uses UIKit)
#   - OpenCSG (desktop OpenGL CSG rendering)
#   - WebView2 (Windows only)
#   - OpenCV (large dependency, not needed for core slicing on iOS)
