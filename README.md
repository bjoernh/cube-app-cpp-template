# LEDCube App Template

A ready-to-use CMake project template for writing LED Cube applications with
**Cube 2.0** (`libcube`). Your app subclasses `cube::CubeApp`, fills the six
64×64 face buffers inside `loop()`, and hands itself to `cube::run()`.

> **How it works:** In Cube 2.0 your app **owns only the pixels**. `cube::run(app)`
> owns the loop, the backend selection, the frame timing, and the lifecycle. The
> same binary runs in a desktop SDL window, renders over the LAN to a real cube,
> or runs sandboxed under the `cubed` daemon on the hardware — selected at runtime
> from environment variables, with no code change. (This is the successor to the
> Cube 1.x `matrixserver` / `libmatrixapplication` model, where the app owned a
> TCP connection and called `render()`.)

---

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Setting up libcube](#setting-up-libcube)
3. [Getting the Template](#getting-the-template)
4. [Build Instructions](#build-instructions)
5. [Running Your Application](#running-your-application)
6. [Template Structure](#template-structure)
7. [Writing Your Application](#writing-your-application)
   - [CubeApp API Reference](#cubeapp-api-reference)
   - [Dynamic Parameters (schema.toml)](#dynamic-parameters-schematoml)
8. [Joystick Input](#joystick-input)
9. [IMU Input](#imu-input)
10. [Audio Input](#audio-input)
11. [Persistence](#persistence)
12. [Packaging & Deployment](#packaging--deployment)
13. [Exit Codes](#exit-codes)
14. [Renaming the Template](#renaming-the-template)

---

## Prerequisites

| Dependency | Minimum Version | Notes |
|---|---|---|
| C++ Compiler | **C++20** | GCC 10+ or Clang 10+ (the API uses `std::string_view`, `std::span`) |
| CMake | 3.20 | Build system |
| `libcube` | 2.0 | The Cube 2.0 application library (provides `cube.pc` + headers) |
| SDL2 | Any | Pulled in transitively by `libcube` (desktop backend) |
| pkg-config | Any | Used by CMake to locate `libcube` |

**On Ubuntu / Raspberry Pi OS / Debian:**

```bash
sudo apt install cmake g++ pkg-config
# plus libcube installed from the libcube project (see below)
```

Add `libeigen3-dev`, `libimlib2-dev`, etc. only if *your* app needs them — the
template itself depends on nothing beyond `libcube`.

---

## Setting up libcube

`libcube` provides the `cube::CubeApp` API and the `cube.pc` pkg-config file that
CMake uses to find it. Install it one of two ways.

### Option A — Install from the apt repository (recommended, arm64)

`libcube2` (runtime) and `libcube-dev` (headers, `.so` symlink, `cube.pc`) are published in the
LED Cube apt repository. On the cube or any arm64 Debian trixie machine:

```bash
sudo install -d -m 0755 /etc/apt/keyrings
curl -fsSL https://apt.64b.de/matrixserver.gpg | sudo gpg --dearmor -o /etc/apt/keyrings/apt-64b.gpg
echo "deb [signed-by=/etc/apt/keyrings/apt-64b.gpg] https://apt.64b.de stable main" \
  | sudo tee /etc/apt/sources.list.d/led-cube.list
sudo apt update && sudo apt install libcube-dev
```

The packages are arm64-only. On x86-64 or macOS use Option B.

### Option B — Build and install from source

```bash
git clone https://github.com/bjoernh/libcube && cd libcube
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
sudo cmake --install build            # installs to /usr/local
```

If you install to a custom prefix, point pkg-config at it when building your app:

```bash
export PKG_CONFIG_PATH=<prefix>/lib/pkgconfig
```

### The dev simulator

No hardware or daemon is needed for development: the default **SDL backend**
opens a window showing the six faces as a 384×64 strip. Just run your binary
(see [Running](#running-your-application)). The SDL backend seeds parameter
defaults from `schema.toml`.


---

## Getting the Template

```bash
git clone https://github.com/bjoernh/cube-app-template my-cube-app
cd my-cube-app
```

---

## Build Instructions

```bash
# libcube must be discoverable via pkg-config (PKG_CONFIG_PATH if in a custom prefix)
cmake -B build
cmake --build build -j$(nproc)
```

The resulting binary is `build/apptemplate`. The build enforces
`-Wall -Wextra -Wpedantic` — zero warnings is the standard.

---

## Running Your Application

```bash
# Desktop dev (default SDL backend). Run from the source dir so schema.toml is found:
./build/apptemplate

# Headless smoke test (used in CI):
SDL_VIDEODRIVER=dummy ./build/apptemplate
```

`libcube` picks its backend at runtime from environment variables — no recompile:

| `$CUBE_BACKEND` | `$CUBE_HOST` | `$CUBE_FRAME_HOST` | Backend | Use |
|---|---|---|---|---|
| unset / `sdl` | — | — | **SDL window** | Desktop dev |
| `local` | `/run/cube/ctl` (default) | — | **Local** (SCM_RIGHTS) | On the cube, under systemd |
| `remote` | forwarded admin socket | `ip:port` | **Remote** (UDP frames) | Dev box rendering to a real cube |

**On the cube (production)** you don't launch the binary directly — install it and
drive it through the daemon:

```bash
cubectl ls
cubectl launch apptemplate
cubectl set apptemplate <key> <value>   # if your app declares params
cubectl stop apptemplate
```

`cubed` starts it as `cube-app@apptemplate.service` under the sandboxed
`cube-app` user.

---

## Template Structure

```
LEDCube-App-Template/
├── CMakeLists.txt        ← Build (find libcube via pkg-config; install rules)
├── manifest.toml         ← App metadata cubed lists without launching
├── schema.toml           ← Declared runtime parameters (none by default)
├── debian/               ← Debian packaging (cube-app-apptemplate)
├── scripts/build-deb.sh  ← Containerised .deb build + deploy to the cube
└── src/
    ├── main.cpp          ← Entry point: `return cube::run(app);`
    ├── AppTemplate.h     ← Application class declaration
    └── AppTemplate.cpp   ← Application logic — implement loop() here
```

### `src/main.cpp`

Minimal by design — construct your app and hand it to `cube::run`, which blocks
until shutdown and returns the process exit code:

```cpp
#include "AppTemplate.h"
#include <cube/cube.h>

int main() {
    AppTemplate app;
    return cube::run(app);
}
```

### `src/AppTemplate.{h,cpp}`

Your class inherits from `cube::CubeApp` and must override `loop()`:

```cpp
bool loop() override;   // one frame; return true to continue, false to shut down
```

There is **no `render()` call** — returning from `loop()` *is* the present.

---

## Writing Your Application

### CubeApp API Reference

Include the umbrella header `<cube/cube.h>` (it pulls in `CubeApp`, `Color`,
`Geometry`, `Screen`, `Font`, `Params`, `Joystick`, `Imu`, `Audio`, `Midi`,
`GameStartMenu`, and `run`). Everything below lives in namespace `cube`.

#### Constructor

```cpp
cube::CubeApp(std::string appName, int fps = 40);
```

| Parameter | Default | Description |
|---|---|---|
| `appName` | — | Load-bearing: must match `manifest.toml`/`schema.toml`, the install dir, and `cube-app@<name>.service`. Keep it lowercase. |
| `fps` | `40` | Target frame rate; also `setFps(int)` / `getFps()`. |

There is **no hostname argument** (decided at runtime, §Running) and **no
`setBrightness`** (brightness is a global system setting owned by `cubed`).

#### Lifecycle hooks (virtual)

| Hook | When |
|---|---|
| `void onStart()` | once, before the first `loop()` |
| `bool loop()` | once per frame; **must** override |
| `void onPause()` / `void onResume()` | focus changes (composition/transitions) |
| `void onStop()` | clean shutdown |

#### Screen identifiers

```cpp
enum class ScreenNumber : std::uint8_t {
    front, right, back, left, top, bottom, anyScreen
};
```

#### Buffer operations

| Method | Description |
|---|---|
| `clear()` | Fill all six faces with black |
| `fillAll(Color c)` | Fill all faces with one colour |
| `fade(float factor)` | Multiply all pixels by `factor` (0–1) for a trail effect |

Call `clear()` (or `fade()`) at the top of each frame. Do **not** call `render()`.

#### 3D drawing (coordinates 0–63 per axis)

```cpp
void setPixel3D(int x, int y, int z, Color c, float intensity = 1.0F, bool add = false);
void setPixel3D(Vec3i p, Color c, float intensity = 1.0F, bool add = false);
void setPixelSmooth3D(Vec3f p, Color c);                 // anti-aliased
Color getPixel3D(Vec3i p) const;
bool  isActivePixel3D(Vec3i p) const;
void  drawLine3D(Vec3i start, Vec3i end, Color c);
```

#### 2D drawing (per face)

```cpp
void drawLine2D(ScreenNumber face, Vec2i a, Vec2i b, Color c);
void drawCircle2D(ScreenNumber face, int x0, int y0, int r, Color c);
void drawRect2D(ScreenNumber face, int x0, int y0, int x1, int y1, Color c,
                bool filled = false, Color fillColor = Color::black());
void drawRectCentered2D(ScreenNumber face, int x0, int y0, int w, int h, Color c, …);
void drawText(ScreenNumber face, Vec2i topLeft, Color c, std::string_view text);
void drawBitmap1bpp(ScreenNumber face, Vec2i topLeft, Color c, const Bitmap1bpp& bm);
```

For direct pixel access to a face buffer use `screen(face)` — a `cube::Screen`
(64×64 RGB888) with `setPixel` / `getPixel` / `clear` / `fill` / `fade` / `row(y)`.
Out-of-range writes are dropped and reads return black.

#### Text and fonts (`cube::Font`)

`Font::centered` and `Font::right` are layout sentinels you pass in `topLeft`:

```cpp
drawText(face, {cube::Font::centered, cube::Font::centered}, c, "hi");   // centred
drawText(ScreenNumber::top, {cube::Font::right, 58}, c, std::to_string(score));
```

`Font` also offers `fontWidth()`, `fontHeight()`, `getStringWidth(sv)`, and
`getBitmapFromChar(c)`. `Bitmap1bpp` is a `std::vector<Vec2i>` of on-pixels.

#### Colour (`cube::Color`, RGB888)

```cpp
Color c{255, 128, 0};                 // r, g, b
Color h = Color::fromHSV(hue, 1, 1);  // h in [0,360), s/v in [0,1]
Color::black(); white(); red(); green(); blue();
Color::random(); randomRed(); randomGreen(); randomBlue();
// saturating arithmetic: c + c, c - c, c * 0.5F
```

#### Geometry helpers (static)

```cpp
bool isOnSurface(Vec3i);  ScreenNumber getScreenNumber(Vec3i);
bool isOnEdge(Vec3i);     EdgeNumber   getEdgeNumber(Vec3i);
bool isOnCorner(Vec3i);   CornerNumber getCornerNumber(Vec3i);
Vec3i getRandomPointOnScreen(ScreenNumber);
Vec3i getPointOnScreen(ScreenNumber, Vec2i);   // (and Vec2f -> Vec3f)
```

#### Vector types and constants

`cube::Vec2i/Vec2f/Vec3i/Vec3f` are simple aggregates with `+ - *`, `+= -=`,
`==`, and `operator[]`. There is **no Eigen-style `.cast<>()`** — convert
explicitly (`Vec3f{float(v.x), float(v.y), float(v.z)}`).

| Constant | Value |
|---|---|
| `cube::CUBE_SIZE` | `64` |
| `cube::CUBE_MAX_INDEX` | `63` |
| `cube::CUBE_CENTER` | `32` |
| `cube::VIRTUAL_CUBE_MAX_INDEX` | `65` |

---

### Dynamic Parameters (schema.toml)

Cube 2.0 parameters are **declarative**: declare them in `schema.toml` (so `cubed`
can validate and list them offline) and read a thread-safe atomic snapshot via
`params()` inside `loop()`. There is **no registration code in C++**.

#### Declare in `schema.toml`

```toml
schema_version = 1

[params.speed]
key = "speed"
type = "float"        # bool | int | float | string | enum | color | vec2 | vec3
default = 1.0
min = 0.1
max = 5.0
step = 0.1

[params.speed.ui]       # optional UI hints (group, label, description)
group = "Animation"

[params.mode]
key = "mode"
type = "enum"
default = "solid"
enum.values = ["solid", "fade", "strobe"]

[params.mode.ui]
group = "Animation"

[params.rainbow]
key = "rainbow"
type = "bool"
default = true

[params.rainbow.ui]
group = "Animation"
```

Optional fields: `step`, `unit`, `required`, `readonly`, `shareable` (captured in
presets), and UI metadata `label` / `description`.

#### Read in `loop()`

```cpp
bool AppTemplate::loop() override {
    float       speed   = params().getFloat("speed");
    int         count   = params().getInt("count");
    bool        rainbow = params().getBool("rainbow");
    std::string mode    = params().getString("mode");
    // values are constant for the whole frame; reads never lock or tear
    return true;
}
```

Reading a key not in the schema (or with the wrong type) throws
`cube::UnknownParamError` — that's a programming error; fix the key name. Users
tune parameters live with `cubectl set <app> <key> <value>`, MIDI, or presets.

---

## Joystick Input

`cube::Joystick` consumes control-plane input events (not raw evdev). It is a
lightweight handle: construct it as a member; the runtime binds it once
`cube::run` starts, and accessors return safe defaults before then.

```cpp
#include <cube/cube.h>

class MyApp : public cube::CubeApp {
public:
    MyApp() : cube::CubeApp("myapp", 40) {}
    bool loop() override {
        if (joystick_.isConnected()) {
            if (joystick_.justPressed(cube::Btn::A)) { /* … */ }
            float steer = joystick_.axis(cube::Axis::LeftX);  // deadzone applied
        }
        return true;
    }
private:
    cube::Joystick joystick_;
};
```

- Buttons: `cube::Btn` — `A/B/X/Y`, `ShoulderLeft/Right`, `TriggerLeft/Right`,
  `StickLeft/Right`, `DPadUp/Down/Left/Right`.
- Axes: `cube::Axis` — `LeftX/LeftY/RightX/RightY`, `TriggerLeftAnalog/RightAnalog`.
- Edge detection is built in: `justPressed` / `justReleased` / `isHeld`,
  plus `axis(a, deadZone=0.08F)` and `axisAtMax(a)`.

> **Reserved keys.** Back / Home / Power are consumed by `cubed` and never reach
> your app — a global quit is the system's job. For a player-count start menu use
> `cube::GameStartMenu` ticked from `loop()` (see the Snake/Breakout3D examples).

---

## IMU Input

`cube::Imu` reads the Linux IIO accelerometer (`/dev/iio:device*`) directly — no
server round-trip and no config-file orientation step (the mounting-angle
correction is built in). On a desktop / macOS with no sensor it reports
`isAvailable() == false` and returns zero vectors.

```cpp
class MyApp : public cube::CubeApp {
    bool loop() override {
        fade(0.85F);
        setPixel3D(imu_.cubeAccIntersect(), cube::Color::green());  // "down" pixel
        return true;
    }
    cube::Imu imu_;
};
```

API: `isAvailable()`, `acceleration()` (`Vec3f`, g-units, orientation-corrected),
`gyroscope()` (`Vec3f`), `cubeAccIntersect()` (`Vec3i`, where "down" hits the
cube). **Take a fresh read each frame inside `loop()`** — don't cache it.

---

## Audio Input

From `<cube/Audio.h>`. Like the other sensors, these are decoupled from the frame
path; on the Pi ALSA backs SDL, on macOS it's CoreAudio.

```cpp
cube::Microphone mic_;                 // member
bool loop() override {
    if (mic_.isAvailable()) {
        std::uint8_t vol = mic_.volume();              // RMS, 0–255
        std::vector<std::uint8_t> bands = mic_.frequencies();  // Goertzel bands
    }
    return true;
}
```

`cube::Microphone(sampleRate = 44100, bands = 8)` with `setBandCount(int)`.
`cube::Speaker` plays audio: `play(std::span<const int16_t> pcm, int rate)`,
`playFile(wav)`, `stop()`. (For MIDI, `cube::Midi` exists, but the idiomatic path
is to expose tunables as parameters and let `cube-midi-bridge` translate MIDI
into `cubectl set` / preset loads.)

---

## Persistence

Apps run as the `cube-app` user under tight systemd sandboxing (`ProtectHome` —
no home directory, `/etc/cube` is read-only). Write persistent state under the
state directory systemd provisions:

```
/var/lib/cube/apps/<name>/    # read-write, persisted (StateDirectory)
/run/cube/apps/<name>/        # scratch tmpfs, not promised to persist
```

Create parent directories defensively
(`std::filesystem::create_directories(...)`). Do not use `/home/...` or
working-directory-relative paths.

---

## Packaging & Deployment

`debian/` produces a single binary package **`cube-app-apptemplate`** (binary in
`/usr/libexec/cube/apps/`, config in `/usr/share/cube/apps/<name>/`), built with
debhelper's `cmake+ninja` and `Build-Depends: libcube-dev`.

`scripts/build-deb.sh` builds the `.deb` in a Debian-trixie container and optionally
deploys it to the cube:

```bash
./scripts/build-deb.sh                  # build arm64 (the cube device)
LIBCUBE_DEB_DIR=<dir> ./scripts/build-deb.sh amd64   # against locally built libcube debs
./scripts/build-deb.sh arm64 --deploy   # build + scp + dpkg -i on the cube
./scripts/build-deb.sh --deploy --host cube@<cube-ip>
```

By default it installs `libcube2` + `libcube-dev` from the apt repository (arm64); set
`LIBCUBE_DEB_DIR` to use your own libcube `.deb`s instead (any architecture). After the
first deploy of a *new* app, tell the daemon to rescan
(`sudo systemctl kill -s HUP cubed`), then launch: `cubectl launch apptemplate`.

---

## Exit Codes

`cube::run()` returns a process exit code that integrates with systemd:

| Code | Meaning |
|---|---|
| `0` | Clean shutdown (`loop()` returned false, or stopped by supervisor / Back) |
| `1` | Control connection to `cubed` lost |
| `2` | Frame transport (UDP) unrecoverable error — remote path |
| `3` | Uncaught exception in your `loop`/`onStart`/lifecycle code |
| `4` | Internal `libcube` bug |

You normally just `return false` from `loop()` for a clean exit and let setup
exceptions (`cube::ConfigError`, `cube::SchemaParseError`, … from
`<cube/Errors.h>`) propagate.

---

## Renaming the Template

To make this template your own app (e.g. `myapp`), update every place the name
appears — it must stay consistent across all of them:

1. **`src/`** — rename `AppTemplate.{h,cpp}` and the class inside; update
   `src/main.cpp`'s `#include` and type.
2. **Constructor** — `cube::CubeApp("myapp", fps)` (lowercase, load-bearing).
3. **`CMakeLists.txt`** — `project(MyApp …)`, the `add_executable(myapp …)`
   target name, and both `install(... apps/myapp)` paths.
4. **`manifest.toml`** — `name = "myapp"` (must match) and `display_name`.
5. **`debian/`** — rename the binary package to `cube-app-myapp` in `control`,
   the `Source:`/changelog name, and `debian/cube-app-myapp.docs`; update
   `scripts/build-deb.sh` (package + source dir names) and the `.gitignore`
   `debian/cube-app-myapp/` line.
6. **Docs** — update `README.md`.

Then smoke-test headless: `SDL_VIDEODRIVER=dummy ./build/myapp`.


---

## License

MIT — see [LICENSE](LICENSE). Note that applications you build with this template link against
`libcube` (MIT) and run on the LED Cube 2.0 system. The canonical repository is on Forgejo
(`git.64b.de`); the GitHub repository mirrors `main` and tags.
