# OrcaSlicer iOS Port Plan

## Executive Summary

This document outlines a strategy for porting OrcaSlicer to iOS. The core slicing engine (`libslic3r`) is a pure C++ library with no GUI dependencies, making it highly portable. The GUI layer, however, is deeply coupled to wxWidgets and desktop OpenGL, requiring a full replacement with native iOS technologies (SwiftUI/UIKit + Metal).

The recommended approach is a **phased port** that first extracts and cross-compiles the core engine, then builds a new native iOS frontend on top of it.

---

## 1. Architecture Assessment

### What Can Be Reused (Core Engine)

| Component | Path | Portability | Notes |
|-----------|------|-------------|-------|
| Slicing engine | `src/libslic3r/` | High | Pure C++17, no UI deps |
| GCode generation | `src/libslic3r/GCode/` | High | Self-contained |
| Geometry processing | `src/libslic3r/Geometry/` | High | Math-only |
| Infill patterns | `src/libslic3r/Fill/` | High | Algorithmic |
| Support generation | `src/libslic3r/Support/` | High | Algorithmic |
| Configuration system | `src/libslic3r/Config.*`, `Preset.*` | High | Needs path adaptation |
| File format I/O | `src/libslic3r/Format/` | High | 3MF, STL, AMF, OBJ |
| Arrangement | `src/libslic3r/Arrange.*` | High | Pure computation |
| Model data structures | `src/libslic3r/Model.*` | High | Core data model |
| Arachne wall gen | `src/libslic3r/Arachne/` | High | Algorithmic |

### What Must Be Replaced

| Component | Current Tech | iOS Replacement | Effort |
|-----------|-------------|-----------------|--------|
| GUI framework | wxWidgets 3.3 | SwiftUI / UIKit | Very High |
| 3D rendering | OpenGL + GLEW | Metal / MetalKit | High |
| Window management | GLFW + wxFrame | UIKit scenes | High |
| ImGui overlays | ImGui on OpenGL | SwiftUI overlays or reimplemented on Metal | Medium |
| 3D mouse input | Mouse3DController | Touch gestures | Medium |
| File system access | Desktop FS | iOS Files / document picker | Medium |
| Serial/USB comms | Boost.ASIO + hidapi | Network-only (no USB on iOS) | Low |

### Dependencies Requiring iOS Builds

| Dependency | iOS Feasibility | Notes |
|------------|----------------|-------|
| Boost 1.83 | Good | Well-established iOS build recipes |
| TBB (oneTBB) | Good | ARM64 support exists, Grand Central Dispatch as alternative |
| CGAL | Moderate | Header-heavy; needs careful configuration |
| Eigen3 | Excellent | Header-only, no build needed |
| OpenCASCADE (OCCT) | Moderate | Large; consider deferring STEP support |
| OpenVDB | Moderate | May need Blosc and other sub-deps |
| libcurl | Excellent | iOS builds well-documented; or use URLSession |
| OpenSSL | Good | Or use Apple Security framework |
| zlib/libpng/libjpeg | Excellent | Trivial iOS builds |
| Cereal | Excellent | Header-only serialization |
| NLopt | Good | Small C library, easy to cross-compile |
| GMP/MPFR | Good | Established ARM64 builds |
| Clipper2 | Excellent | Small, self-contained |

---

## 2. Phased Implementation Plan

### Phase 1: Core Engine Extraction & Cross-Compilation (8-12 weeks)

**Goal:** Build `libslic3r` as a static library for iOS (arm64).

#### 1.1 Create iOS CMake Toolchain File

Create `cmake/ios.toolchain.cmake`:
- Set `CMAKE_SYSTEM_NAME` to `iOS`
- Set `CMAKE_OSX_ARCHITECTURES` to `arm64`
- Set `CMAKE_OSX_DEPLOYMENT_TARGET` to `16.0` (minimum)
- Set `CMAKE_OSX_SYSROOT` to `iphoneos`
- Disable features unavailable on iOS (serial ports, desktop GL)

#### 1.2 Build Dependencies for iOS

Priority order:
1. **Boost** - Use bootstrap with `--with-toolset=clang` and iOS sysroot
2. **Eigen3** - Header-only, just set include paths
3. **Clipper2** - Small, straightforward cross-compile
4. **zlib/libpng** - Standard iOS builds
5. **TBB** - Build with iOS ARM64 target (or provide GCD adapter)
6. **CGAL** - Header-heavy, configure with GMP/MPFR iOS builds
7. **GMP/MPFR** - Cross-compile with `--host=aarch64-apple-darwin`
8. **NLopt** - Standard CMake cross-compile
9. **Cereal** - Header-only
10. **OpenVDB/Blosc** - If needed for SLA support
11. **OCCT** - Defer to Phase 3 unless STEP import is critical

#### 1.3 Compile libslic3r for iOS

- Modify `src/libslic3r/CMakeLists.txt` to support iOS target
- Add `#if TARGET_OS_IOS` guards where platform-specific code exists
- Extend `Platform.hpp` to include iOS:
  ```cpp
  enum class Platform { Windows, OSX, iOS, Linux, BSDUnix };
  ```
- Disable desktop-only features at compile time:
  - Serial communication (`GCodeSender`)
  - Desktop file system assumptions
  - Any OpenGL-dependent code in libslic3r (minimal)

#### 1.4 Create C/Objective-C++ Bridge Layer

Create `src/ios/OrcaSlicerBridge/`:
- Objective-C++ wrapper around libslic3r C++ classes
- Expose key APIs:
  - Model loading (STL, 3MF, OBJ)
  - Slicing configuration
  - Slice execution with progress callbacks
  - GCode generation and export
  - Preset management

**Deliverable:** `libslic3r.a` (iOS arm64) with Objective-C++ bridge headers.

---

### Phase 2: Minimal iOS App - Slice & Export (8-12 weeks)

**Goal:** Ship a functional iOS app that loads models, configures slicing, and exports GCode.

#### 2.1 Xcode Project Setup

- Create new Xcode project with SwiftUI lifecycle
- Link `libslic3r.a` and all dependency static libraries
- Configure Swift-to-ObjC++ bridging header
- Set up asset catalogs, launch screens, Info.plist

#### 2.2 Swift Package for libslic3r

Create `OrcaSlicerKit` Swift package:
```
OrcaSlicerKit/
  Sources/
    OrcaSlicerKit/
      SlicingEngine.swift      // Swift wrapper around C++ bridge
      ModelLoader.swift         // File import handling
      SliceConfiguration.swift  // Settings interface
      PresetManager.swift       // Printer/material presets
      GCodeExporter.swift       // Export functionality
```

#### 2.3 Core UI Screens (SwiftUI)

| Screen | Purpose | Priority |
|--------|---------|----------|
| Model Browser | Import STL/3MF from Files app | P0 |
| Build Plate View | 2D top-down view of plate layout | P0 |
| Settings Panel | Print/printer/material config | P0 |
| Slice Progress | Progress bar during slicing | P0 |
| GCode Export | Share sheet for GCode file | P0 |
| Preset Picker | Select printer + material presets | P0 |
| Profile Manager | View/edit printer profiles | P1 |

#### 2.4 Model Import Pipeline

- Use `UIDocumentPickerViewController` for file selection
- Support STL, 3MF, OBJ via libslic3r's `Format/` module
- Store imported models in app's document directory
- Implement model thumbnail generation

#### 2.5 2D Build Plate View (Phase 2 - Skip 3D for Now)

- Render top-down 2D view of the build plate using SwiftUI Canvas or Core Graphics
- Show model outlines on the plate
- Support drag to reposition, pinch to scale
- Show plate boundaries based on printer profile

#### 2.6 Slicing Pipeline Integration

```
User taps "Slice" 
  -> SlicingEngine.swift creates Print object via bridge
  -> Background thread executes slicing
  -> Progress callbacks update SwiftUI view
  -> GCode written to temp file
  -> Share sheet or send to printer
```

- Run slicing on background queue (GCD)
- Provide cancellation support
- Memory monitoring (iOS has strict memory limits)

#### 2.7 Preset Bundling

- Bundle essential printer profiles from `resources/profiles/`
- Start with top 10-20 most popular printers
- JSON profile loading via libslic3r's existing system
- User-created presets stored in app documents

**Deliverable:** iOS app that loads STL/3MF, configures print settings, slices, and exports GCode.

---

### Phase 3: 3D Viewport with Metal (10-14 weeks)

**Goal:** Replace the OpenGL 3D viewport with a Metal-based renderer.

#### 3.1 Metal Rendering Engine

Create `src/ios/MetalRenderer/`:

| Component | Replaces | Description |
|-----------|----------|-------------|
| `MetalCanvas.swift` | `GLCanvas3D` | Main 3D viewport |
| `MetalModel.swift` | `GLModel` | Mesh rendering |
| `MetalShaderManager.swift` | `GLShadersManager` | Shader pipeline |
| `SceneRenderer.swift` | `3DScene` | Scene graph management |
| `BedRenderer.swift` | `3DBed` | Print bed visualization |
| `CameraController.swift` | `Camera` | Camera math (port from C++) |

#### 3.2 Shader Porting

Port GLSL shaders from `resources/shaders/` to Metal Shading Language (MSL):
- Gouraud shading for models
- Flat shading for bed/plate
- Line rendering for wireframes
- Toolpath visualization shaders

Key shaders to port:
```
resources/shaders/
  gouraud.vs / gouraud.fs  -> gouraud.metal
  flat.vs / flat.fs         -> flat.metal
  toolpaths.vs / toolpaths.fs -> toolpaths.metal
```

#### 3.3 Touch-Based 3D Interaction

| Gesture | Action | Desktop Equivalent |
|---------|--------|-------------------|
| Single finger drag | Orbit camera | Left mouse drag |
| Two finger drag | Pan camera | Right mouse drag |
| Pinch | Zoom | Scroll wheel |
| Tap | Select object | Left click |
| Long press | Context menu | Right click |
| Double tap | Focus on object | Double click |
| Three finger drag | Move object on plate | Shift+drag |

#### 3.4 GCode Viewer

- Port `GCodeViewer` rendering to Metal
- Layer-by-layer visualization
- Color coding by feature type (perimeter, infill, support)
- Scrubber control for layer navigation

**Deliverable:** Full 3D model viewing and manipulation on iOS with Metal.

---

### Phase 4: Printer Connectivity (6-8 weeks)

**Goal:** Send GCode directly to printers from the iOS app.

#### 4.1 Network Printing Protocols

Adapt from existing `src/slic3r/Utils/` network code:

| Protocol | Source | iOS Approach |
|----------|--------|-------------|
| Bambu Lab Cloud | `BBLNetworkPlugin` | URLSession + WebSocket |
| OctoPrint | `OctoPrint.cpp` | REST API via URLSession |
| Klipper/Moonraker | `Moonraker.cpp` | REST + WebSocket |
| Duet/RepRap | `Duet.cpp` | HTTP API |
| Creality Cloud | `Creality.cpp` | REST API |
| Bonjour/mDNS | `Bonjour.cpp` | NWBrowser (Network.framework) |

#### 4.2 Printer Discovery

- Use `NWBrowser` (Network.framework) for local printer discovery
- Support manual IP entry
- Store printer connections in user defaults
- Background refresh of printer status

#### 4.3 Print Monitoring

- Real-time print progress via WebSocket
- Push notifications for print completion/failure (APNs)
- Camera feed display (where supported by printer)
- Temperature graphs

**Deliverable:** Direct printing from iOS to networked printers.

---

### Phase 5: Advanced Features (Ongoing)

#### 5.1 3D Touch / Apple Pencil Support
- Pressure-sensitive painting for supports/seams
- Apple Pencil for precise model placement
- Hover preview on iPad (Apple Pencil 2)

#### 5.2 AR Preview (ARKit)
- Preview print on physical surface using AR
- Scale verification before printing
- Build plate placement visualization

#### 5.3 iPad-Specific Features
- Split view / multitasking support
- Keyboard + trackpad support
- Stage Manager compatibility
- Larger viewport with sidebar navigation

#### 5.4 SharePlay / Collaboration
- Share slice preview with others
- Collaborative print farm management

#### 5.5 Shortcuts / Siri Integration
- "Slice this model with PLA at 0.2mm"
- Shortcuts for common workflows
- Background slicing via Shortcuts automation

#### 5.6 STEP File Support
- Requires OCCT iOS build (large dependency)
- Consider cloud-based STEP-to-mesh conversion as alternative
- Defer until demand justifies the binary size cost

---

## 3. Technical Deep Dives

### 3.1 Memory Management on iOS

iOS imposes strict memory limits (~1-2 GB on modern devices, less on older ones). OrcaSlicer desktop routinely uses 2-4+ GB for complex models.

**Mitigations:**
- Implement memory budget monitoring via `os_proc_available_memory()`
- Stream large meshes instead of loading entirely into memory
- Use memory-mapped files for GCode output
- Implement model complexity warnings (triangle count limits)
- Aggressive cache eviction for undo history
- Consider limiting plate count on memory-constrained devices

### 3.2 Threading: TBB vs Grand Central Dispatch

Two options:

**Option A: Keep TBB (Recommended for Phase 1-2)**
- TBB builds on iOS ARM64
- Minimal changes to libslic3r threading code
- Proven performance characteristics

**Option B: GCD Adapter (Long-term consideration)**
- Create `ExecutionGCD` policy alongside existing `ExecutionTBB`
- Maps to `dispatch_apply` for parallel loops
- Better system integration on iOS
- Significant refactoring effort

Recommendation: Start with TBB, evaluate GCD migration later.

### 3.3 File System Architecture

```
App Sandbox/
  Documents/
    Models/          # Imported STL/3MF files
    Projects/        # OrcaSlicer project files
    GCode/           # Generated GCode files
    Presets/
      printer/       # User printer presets
      filament/      # User filament presets
      print/         # User print presets
  Library/
    Caches/
      Thumbnails/    # Model preview thumbnails
      SliceCache/    # Cached slice results
  tmp/
    Slicing/         # Temporary slicing workspace
```

- Use `FileManager` APIs, not POSIX paths
- Support iCloud Drive sync for projects
- Implement proper `UIDocument` subclass for project files
- Register UTI types for .3mf, .stl, .gcode

### 3.4 Binary Size Considerations

Estimated static library sizes (arm64):

| Library | Approx Size | Notes |
|---------|-------------|-------|
| libslic3r | 15-25 MB | Core engine |
| Boost | 8-12 MB | Subset of modules |
| TBB | 2-3 MB | Threading |
| CGAL | 5-8 MB | Geometry (header-heavy, templates) |
| OCCT | 30-50 MB | CAD kernel - defer if possible |
| OpenVDB | 5-8 MB | Volumetric - only if SLA needed |
| Others | 5-10 MB | curl, ssl, zlib, png, etc. |
| **Total (without OCCT)** | **~40-65 MB** | Acceptable for App Store |
| **Total (with OCCT)** | **~80-120 MB** | Borderline; consider on-demand |

Mitigations:
- Use `-dead_strip` and LTO to eliminate unused code
- Defer OCCT (STEP support) to an on-demand resource
- Strip debug symbols for release builds
- Use `BITCODE` generation for App Store optimization

---

## 4. iOS-Specific Architecture

### 4.1 App Architecture Pattern

```
┌─────────────────────────────────────────────┐
│                 SwiftUI Views                │
│   (Model Browser, Build Plate, Settings)    │
├─────────────────────────────────────────────┤
│              View Models (Swift)             │
│  (ObservableObject classes managing state)   │
├─────────────────────────────────────────────┤
│           OrcaSlicerKit (Swift)              │
│  (Swift-friendly API over C++ bridge)       │
├─────────────────────────────────────────────┤
│        Objective-C++ Bridge Layer            │
│  (ObjC++ wrappers around C++ classes)       │
├─────────────────────────────────────────────┤
│          libslic3r (C++ static lib)         │
│  (Core slicing, geometry, GCode gen)        │
├─────────────────────────────────────────────┤
│        C++ Dependencies (static libs)       │
│  (Boost, TBB, CGAL, Eigen, Clipper2, etc.) │
└─────────────────────────────────────────────┘
```

### 4.2 Swift-C++ Interop Strategy

**Primary: Objective-C++ Bridge (Proven, Stable)**
```
Swift <-> Objective-C++ (.mm) <-> C++ (libslic3r)
```

**Alternative: Swift/C++ Interop (Swift 5.9+)**
- Direct C++ interop without Objective-C++ bridge
- Requires careful header exposure
- Less boilerplate but less mature
- Consider for new code paths

### 4.3 Background Processing

- Use `BGProcessingTask` for long-running slicing operations
- Support `UIApplication.beginBackgroundTask` for in-progress slices
- Show progress in Dynamic Island / Live Activities (iOS 16.1+)
- Handle memory warnings gracefully (pause slicing, free caches)

---

## 5. Risk Assessment

| Risk | Impact | Likelihood | Mitigation |
|------|--------|------------|------------|
| Memory limits on complex models | High | High | Progressive loading, complexity limits, memory monitoring |
| TBB iOS stability | Medium | Low | Well-tested on ARM64; GCD fallback available |
| CGAL compile issues on iOS | Medium | Medium | Extensive template usage; may need configuration tweaks |
| Metal shader porting complexity | Medium | Medium | Start with simple shaders; iterate |
| Performance on older iPhones | Medium | Medium | Target iPhone 12+ / A14 chip minimum |
| App Store binary size limits | Low | Low | Without OCCT, well within 200MB limit |
| C++ exception handling on iOS | Low | Low | ObjC++ bridge can catch and convert |
| Boost iOS build issues | Low | Medium | Well-documented community solutions |

---

## 6. Minimum Viable Product (MVP) Definition

**Phase 1+2 MVP delivers:**
- Import STL and 3MF files from iOS Files app
- Select from bundled printer presets (top 20 printers)
- Configure basic print settings (layer height, infill, supports)
- 2D build plate view with model positioning
- Background slicing with progress indication
- Export GCode via share sheet (AirDrop, Files, email)
- Send to OctoPrint / Klipper over local network
- iPad and iPhone support (adaptive layout)

**MVP does NOT include:**
- Full 3D viewport (deferred to Phase 3)
- STEP file import (deferred to Phase 5)
- Multi-plate printing
- SLA print support
- Advanced calibration tools
- Full Bambu Lab cloud integration
- Apple Pencil / AR features

---

## 7. Timeline Estimate

| Phase | Duration | Cumulative |
|-------|----------|------------|
| Phase 1: Core extraction + cross-compile | 8-12 weeks | 8-12 weeks |
| Phase 2: Minimal iOS app | 8-12 weeks | 16-24 weeks |
| Phase 3: Metal 3D viewport | 10-14 weeks | 26-38 weeks |
| Phase 4: Printer connectivity | 6-8 weeks | 32-46 weeks |
| Phase 5: Advanced features | Ongoing | - |

**MVP (Phases 1+2): ~4-6 months** with a focused team of 2-3 developers.

---

## 8. Key Files Reference

These are the critical source files to understand for the port:

### Core Engine (Reuse)
- `src/libslic3r/Print.cpp` - Slicing orchestration
- `src/libslic3r/PrintObject.cpp` - Per-object slicing
- `src/libslic3r/GCode.cpp` - GCode generation (428KB)
- `src/libslic3r/Model.cpp` - Model data structures (148KB)
- `src/libslic3r/Config.cpp` - Configuration system (83KB)
- `src/libslic3r/Preset.cpp` - Preset management
- `src/libslic3r/Platform.hpp` - Platform enum (extend for iOS)
- `src/libslic3r/Thread.hpp` - Threading abstraction

### GUI (Study for Feature Parity, Then Replace)
- `src/slic3r/GUI/GUI_App.cpp` - App lifecycle (309KB)
- `src/slic3r/GUI/Plater.cpp` - Main workspace (796KB)
- `src/slic3r/GUI/GLCanvas3D.cpp` - 3D viewport (458KB)
- `src/slic3r/GUI/Tab.cpp` - Settings UI (378KB)
- `src/slic3r/GUI/GCodeViewer.cpp` - GCode visualization (222KB)
- `src/slic3r/GUI/Camera.cpp` - Camera math (portable)

### Network (Adapt)
- `src/slic3r/Utils/OctoPrint.cpp` - OctoPrint API
- `src/slic3r/Utils/Bonjour.cpp` - mDNS discovery
- `src/slic3r/Utils/Http.cpp` - HTTP client wrapper

### Build System (Modify)
- `CMakeLists.txt` - Root build config
- `src/libslic3r/CMakeLists.txt` - Core library build
- `deps/CMakeLists.txt` - Dependency builds
- `deps/deps-macos.cmake` - Starting point for iOS deps
