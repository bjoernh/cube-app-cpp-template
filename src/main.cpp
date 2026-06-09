#include "AppTemplate.h"

#include <cube/cube.h>

int main() {
    AppTemplate app;
    return cube::run(app);   // blocking; returns the process exit code
}
