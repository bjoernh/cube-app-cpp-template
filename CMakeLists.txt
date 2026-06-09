# Cube 2.0 application template. Build standalone (libcube via pkg-config):
#   PKG_CONFIG_PATH=<libcube-prefix>/lib/pkgconfig cmake -S . -B build
#   cmake --build build
cmake_minimum_required(VERSION 3.20)
project(AppTemplate CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(PkgConfig REQUIRED)
pkg_check_modules(CUBE REQUIRED IMPORTED_TARGET cube)

add_executable(apptemplate src/main.cpp src/AppTemplate.cpp)
target_link_libraries(apptemplate PRIVATE PkgConfig::CUBE)
target_compile_options(apptemplate PRIVATE -Wall -Wextra -Wpedantic)

# Install to the locations cubed expects.
install(TARGETS apptemplate DESTINATION libexec/cube/apps)
install(FILES schema.toml manifest.toml DESTINATION share/cube/apps/apptemplate)
