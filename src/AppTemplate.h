#ifndef APP_TEMPLATE_H
#define APP_TEMPLATE_H

#include <cube/cube.h>

// Cube 2.0 application template. Subclass cube::CubeApp and override loop();
// cube::run (see main.cpp) owns the frame loop, backend selection, and
// lifecycle. Declare runtime-tunable parameters in schema.toml and read them
// via params() — there is no parameter-registration code in C++.
class AppTemplate : public cube::CubeApp {
public:
    AppTemplate();
    bool loop() override;
};

#endif  // APP_TEMPLATE_H
