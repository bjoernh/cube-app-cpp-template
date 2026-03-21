# LEDCube App Template

A ready-to-use CMake project template for writing LED Cube applications with the **libmatrixapplication** framework from the [matrixserver](https://github.com/bjoernh/matrixserver) project.

> **How it works:** Your application is a C++ program that connects to a running `matrixserver` instance. The server acts as a display driver — it receives pixel data from your app and forwards it to the physical LED panels (or the software simulator). Your app only needs to implement a single `loop()` function that is called at a configurable frame rate.

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Setting up matrixserver](#setting-up-matrixserver)
3. [Getting the Template](#getting-the-template)
4. [Build Instructions](#build-instructions)
5. [Running Your Application](#running-your-application)
6. [Template Structure](#template-structure)
7. [Writing Your Application](#writing-your-application)
   - [CubeApplication API Reference](#cubeapplication-api-reference)
   - [Dynamic Parameters (AnimationParams)](#dynamic-parameters-animationparams)
8. [Renaming the Template](#renaming-the-template)

---

## Prerequisites

The following must be installed on your development system before you can build an app with this template:

| Dependency | Minimum Version | Notes |
|---|---|---|
| C++ Compiler | C++17 | GCC 7+, Clang 5+, or MSVC 2017+ |
| CMake | 3.7 | Build system |
| `libmatrixapplication` | 0.4 | From the `matrixserver` project (see below) |
| Boost | 1.58.0 | Components: `thread`, `log` |
| Protobuf | Any | `libprotobuf-dev` + `protobuf-compiler` |
| Eigen3 | Any | Header-only linear algebra library (`libeigen3-dev`) |
| Imlib2 | Any | Image loading (`libimlib2-dev`) |
| pkg-config | Any | Used by CMake to locate Eigen3 and Imlib2 |

**On Ubuntu / Raspbian / Debian**, install all dependencies in one command:

```bash
sudo apt install \
  cmake g++ \
  libboost-all-dev \
  libprotobuf-dev protobuf-compiler \
  libeigen3-dev \
  libimlib2-dev \
  pkg-config
```

---

## Setting up matrixserver

`libmatrixapplication` is part of the [matrixserver](https://github.com/bjoernh/matrixserver) project. You must have this library installed on your system (or available via `CMAKE_PREFIX_PATH`) before building any application with this template.

You have two options:

### Option A — Install a pre-built `.deb` package (recommended)

Pre-compiled Debian packages for `amd64` (desktop/simulator) and `arm64` (Raspberry Pi) are available on the [matrixserver Releases page](https://github.com/bjoernh/matrixserver/releases).

```bash
# Download the .deb package for your platform from the releases page, then:
sudo dpkg -i matrixserver-*.deb
```

This installs `libmatrixapplication` and its headers system-wide — CMake will find it automatically.

### Option B — Build and install from source

```bash
# Clone the matrixserver repository (with submodules)
git clone --recursive https://github.com/bjoernh/matrixserver.git
cd matrixserver

# Build and install to a local prefix
mkdir -p build && cd build
cmake -DCMAKE_INSTALL_PREFIX=$HOME/.local ..
make -j$(nproc)
make install
```

When building your app you will then need to tell CMake where to find it:

```bash
cmake -DCMAKE_PREFIX_PATH=$HOME/.local ..
```

### Running the Simulator

The matrixserver project ships a ready-to-use **Docker-based simulator** so you can test your application without physical LED hardware. Pull and start it with:

```bash
docker run -it --rm \
  -p 2017:2017 \
  -p 1337:1337 \
  -p 5173:5173 \
  ghcr.io/bjoernh/matrixserver-simulator:latest
```

Then open your browser at `https://localhost:5173` (accept the self-signed certificate warning) and connect the CubeWebapp to `wss://localhost:5173/matrix-ws`. Once your application is running, you will see it rendered in the 3D simulator.

*See the [matrixserver README](https://github.com/bjoernh/matrixserver#quick-start-all-in-one-simulator-container) for full Docker Compose instructions and port details.*

---

## Getting the Template

```bash
git clone https://github.com/<your-username>/LEDCube-App-Template.git
cd LEDCube-App-Template
```

---

## Build Instructions

```bash
# 1. Create a build directory
mkdir build && cd build

# 2. Configure with CMake
cmake ..

# If libmatrixapplication is installed to a custom prefix, add:
#   cmake -DCMAKE_PREFIX_PATH=/path/to/install ..

# 3. Compile
cmake --build .
```

The resulting binary is `build/AppTemplate`.

---

## Running Your Application

Make sure `matrixserver` (or the Docker simulator) is already running, then start your app:

```bash
./AppTemplate
```

By default the app connects to `tcp://127.0.0.1:2017`. To connect to a different server address pass it as the first argument:

```bash
./AppTemplate "tcp://192.168.1.100:2017"
```

---

## Template Structure

```
LEDCube-App-Template/
├── CMakeLists.txt        ← Build configuration
└── src/
    ├── main.cpp          ← Entry point, parses server URI, starts the app
    ├── AppTemplate.h     ← Application class declaration
    └── AppTemplate.cpp   ← Application logic — implement your loop() here
```

### `src/main.cpp`

The entry point is minimal by design. It reads an optional server URI from the command line, instantiates your application class, and calls `start()`. The main thread then sleeps — all frame logic runs in the background thread managed by the framework.

### `src/AppTemplate.h` / `src/AppTemplate.cpp`

Your application class inherits from `CubeApplication` and only needs to override one method:

```cpp
bool loop();
```

`loop()` is called repeatedly at the configured frame rate. Return `true` to continue, `false` to stop.

---

## Writing Your Application

### CubeApplication API Reference

Your class inherits from `CubeApplication`, which itself extends `MatrixApplication`. The cube has 6 faces, each 64×64 pixels.

#### Constructor

```cpp
CubeApplication(int fps, std::string serverUri, std::string appName);
```

| Parameter | Default | Description |
|---|---|---|
| `fps` | `40` | Target frame rate (1–200 fps) |
| `serverUri` | `"tcp://127.0.0.1:2017"` | Address of the matrixserver |
| `appName` | `"CubeApp"` | Name shown in the CubeWebapp UI |

#### Screen Identifiers

The six faces of the cube are referenced by the `ScreenNumber` enum:

| Value | Face |
|---|---|
| `front` | Front face |
| `right` | Right face |
| `back` | Back face |
| `left` | Left face |
| `top` | Top face |
| `bottom` | Bottom face |
| `anyScreen` | Wildcard (used by some helper queries) |

#### Frame Lifecycle Methods

| Method | Description |
|---|---|
| `clear()` | Fill all pixels with black |
| `render()` | Flush the current frame to the matrixserver |
| `fillAll(Color col)` | Fill all faces with a single colour |
| `fade(float factor)` | Multiply all pixel values by `factor` (0.0–1.0) for a fade/trail effect |

Always call `clear()` (or `fade()`) at the start of each frame and `render()` at the end.

#### 3D Drawing Methods

Coordinates range from **0 to 63** on each axis (the cube face is 64×64).

```cpp
// Set a single voxel
void setPixel3D(int x, int y, int z, Color col, float intensity = 1.0f, bool add = false);
void setPixel3D(Vector3i pos, Color col, float intensity = 1.0f, bool add = false);

// Set a voxel with sub-pixel (smooth / anti-aliased) positioning
void setPixelSmooth3D(float x, float y, float z, Color color);

// Read back a voxel colour
Color getPixel3D(int x, int y, int z);

// 3D line between two voxels
void drawLine3D(int x1, int y1, int z1, int x2, int y2, int z2, Color col);
void drawLine3D(Vector3i start, Vector3i end, Color col);
```

#### 2D Drawing Methods (per face)

All 2D methods take a `ScreenNumber` to identify which face to draw on.

```cpp
// Line between two points on a face
void drawLine2D(ScreenNumber screenNr, int x0, int y0, int x1, int y1, Color col);

// Circle outline
void drawCircle2D(ScreenNumber screenNr, int x0, int y0, int radius, Color col);

// Rectangle (outline or filled)
void drawRect2D(ScreenNumber screenNr, int x0, int y0, int x1, int y1, Color col,
                bool filled = false, Color fillColor = Color::black());

// Rectangle defined by centre + dimensions
void drawRectCentered2D(ScreenNumber screenNr, int x0, int y0, int w, int h, Color col,
                        bool filled = false, Color fillColor = Color::black());

// Text rendering (6px bitmap font)
void drawText(ScreenNumber screenNr, Vector2i topLeftPoint, Color col, std::string text);

// 1-bit bitmap sprite
void drawBitmap1bpp(ScreenNumber screenNr, Vector2i topLeftPoint, Color col, Bitmap1bpp bitmap);

// Image (loaded via the Image class)
void drawImage(ScreenNumber screenNr, Vector2i topLeftPoint, Image& image, Vector2i imageStartPoint);
```

#### Surface / Geometry Helpers

```cpp
// Check where a 3D point falls on the cube surface
bool isOnSurface(Vector3i point);
ScreenNumber getScreenNumber(Vector3i point);
bool isOnEdge(Vector3i point);
EdgeNumber getEdgeNumber(Vector3i point);
bool isOnCorner(Vector3i point);
CornerNumber getCornerNumber(Vector3i point);

// Get a 3D world position from a 2D screen coordinate
Vector3i getPointOnScreen(ScreenNumber screenNr, Vector2i point);

// Get a random 3D point on a specific face
Vector3i getRandomPointOnScreen(ScreenNumber screenNr);
```

#### MatrixApplication Methods (inherited)

```cpp
void start();           // Start the application (called once in main())
void stop();            // Stop the application loop
bool pause();           // Pause rendering
bool resume();          // Resume after pause

void setFps(int fps);   // Change the frame rate at runtime
int  getFps();

void setBrightness(int b); // 0–100
int  getBrightness();

AppState getAppState(); // starting | running | paused | ended | killed | failure
float    getLoad();     // CPU load factor (0.0 = idle, 1.0 = 100%)
```

#### Useful Constants

| Constant | Value | Description |
|---|---|---|
| `CUBESIZE` | `64` | Pixels per face edge |
| `CUBEMAXINDEX` | `63` | Maximum valid coordinate index |
| `CUBECENTER` | `32` | Centre coordinate |
| `DEFAULTFPS` | `40` | Default frame rate |
| `DEFAULTSERVERURI` | `"tcp://127.0.0.1:2017"` | Default server address |

---

### Dynamic Parameters (AnimationParams)

The framework provides a built-in parameter system (`params`, a `matrixserver::AnimationParams` member) that lets you expose tunable values to the **CubeWebapp UI** without recompiling. Parameters are registered in your constructor and read inside `loop()`.

#### Registering Parameters

Call these in your constructor:

```cpp
// Float slider
params.registerFloat("speed", "Speed", /*min*/ 0.1f, /*max*/ 5.0f, /*default*/ 1.0f, /*step*/ 0.1f, "group");

// Integer slider
params.registerInt("count", "Particle Count", /*min*/ 1, /*max*/ 200, /*default*/ 50, "group");

// Boolean toggle
params.registerBool("rainbow", "Rainbow Mode", /*default*/ true, "group");

// Dropdown / enum
params.registerEnum("mode", "Mode", {"Solid", "Fade", "Strobe"}, /*default*/ "Solid", "group");
```

#### Reading Parameters in `loop()`

```cpp
bool loop() override {
    float speed  = params.getFloat("speed");
    int   count  = params.getInt("count");
    bool  rainbow = params.getBool("rainbow");
    std::string mode = params.getString("mode");
    // ... use them ...
    render();
    return true;
}
```

The CubeWebapp will automatically generate the appropriate sliders, toggles, and dropdowns based on the registered schema. Users can also save and load parameter sets as JSON **Presets** in the UI.

---

## Renaming the Template

To rename the template for your own application, update the following places:

1. **`CMakeLists.txt`** — change the `project()` name and the target name in `add_executable()`:
   ```cmake
   project(MyAwesomeApp VERSION 1.0.0)
   # ...
   set(MAINSRC src/MyAwesomeApp.cpp src/MyAwesomeApp.h src/main.cpp)
   add_executable(MyAwesomeApp ${MAINSRC})
   target_link_libraries(MyAwesomeApp ${MAINLIBS} ${Boost_LIBRARIES})
   ```

2. **`src/`** — rename `AppTemplate.h` / `AppTemplate.cpp` and update the class name inside them.

3. **`src/main.cpp`** — update the `#include` and instantiation to use your new class name.

4. **`CubeApplication` constructor** — update the `appName` string (third parameter). This name appears in the CubeWebapp's parameter panel.
