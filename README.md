# Prerequisites
- `matrixserver`
- `libmatrixapplication` (installed on the system or accessible via `CMAKE_PREFIX_PATH`)
- `Boost` (thread, log)
- `CMake` 3.7+
- Suitable C++17 compiler

# Build Instructions
1. Clone the repository: `git clone <your-repo-url>`
2. Create a build directory: `mkdir build && cd build`
3. Generate build files: `cmake ..`
    - _Note: If `matrixapplication` is installed to a custom prefix, pass `-DCMAKE_PREFIX_PATH=/path/to/install`_
4. Build the executable: `cmake --build .`

# Running
Ensure `matrixserver` is running, then execute the binary:
```bash
./AppTemplate
```
If your server is running on a different URI than the default (e.g. `tcp://127.0.0.1:5555`), you can pass it as an argument:
```bash
./AppTemplate "tcp://192.168.1.100:5555"
```
