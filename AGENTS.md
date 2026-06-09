# LEDCube-App-Template — Claude Code Instructions

## Project

A starting-point template for **Cube 2.0** LED-cube apps, built on `libcube`
(base class `cube::CubeApp`, driven by `cube::run`). It renders a per-face label
demo and demonstrates the minimal app structure, `schema.toml` parameters, and
Debian packaging that new apps copy. This is the successor to the Cube 1.x
`matrixserver` / `libmatrixapplication` template.

Copy this repo to start a new app, then follow §"Renaming the Template" in
`README.md` to rename every occurrence of `apptemplate`.

## Build & run

```bash
# libcube must be on the pkg-config path (PKG_CONFIG_PATH if in a custom prefix)
cmake -B build
cmake --build build -j4              # zero warnings is the standard (-Wall -Wextra -Wpedantic)

./build/apptemplate                  # desktop SDL window
SDL_VIDEODRIVER=dummy ./build/apptemplate   # headless smoke test

sudo cmake --install build           # -> /usr/libexec/cube/apps + /usr/share/cube/apps
cubectl launch apptemplate           # on the cube, via the daemon
```

There is **no hostname argument**, **no `render()` call**, and **no
`setBrightness`**. `main()` is `return cube::run(app);`. Returning `true` from
`loop()` presents the frame; `false` requests a clean shutdown.

## Packaging & deployment

`debian/` produces the single binary package `cube-app-apptemplate`.
`scripts/build-deb.sh` builds the `.deb` in the shared `../docker` container
(installing the prebuilt `libcube2`/`libcube-dev` from `../libcube/dist/<arch>/`)
and, with `--deploy`, `scp`s + `dpkg -i`s it to `$CUBE_HOST`. Relaunch via
`cubectl` after deploying.

## Structure

```
CMakeLists.txt   — find libcube via pkg-config; install to libexec/share
manifest.toml    — app metadata (name MUST be "apptemplate")
schema.toml      — declared params (none by default; read via params())
src/AppTemplate.{h,cpp}  — cube::CubeApp subclass; implement loop()
src/main.cpp     — return cube::run(app);
debian/, scripts/build-deb.sh  — packaging + deploy
```

## Conventions for ports/edits

- API lives in namespace `cube` (`<cube/cube.h>`). Types: `Vec2i/Vec3i/...`,
  `Color` (RGB888, `fromHSV`), `ScreenNumber::front…bottom`. Text layout
  sentinels: `cube::Font::centered` / `right`.
- Parameters are **declarative**: declare in `schema.toml`, read via
  `params().getBool/getInt/getFloat/getString`. No registration code in C++;
  an unknown key throws `cube::UnknownParamError`.
- Sensors/input are decoupled from the frame path: `cube::Joystick`,
  `cube::Imu` (read fresh each frame), `cube::Microphone`/`cube::Speaker`.
- Apps run sandboxed under `cubed` (`cube-app` user, `ProtectHome`, no stdin).
  Persist state under `/var/lib/cube/apps/<name>/`, creating dirs defensively.
- The full API reference is in `README.md`; the authoritative headers are in
  `libcube/include/cube/`; the porting guide is `../PORTING-TO-CUBE-2.0.md`.

## Keeping docs in sync

`AGENTS.md` and `CLAUDE.md` are kept identical. When you change one, update the
other and `README.md` in the same commit.
