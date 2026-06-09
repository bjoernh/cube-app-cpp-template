#include "AppTemplate.h"

// The app name is load-bearing: it must match manifest.toml/schema.toml, the
// install directory, and the systemd instance (cube-app@apptemplate.service).
// Second argument is the target FPS.
AppTemplate::AppTemplate() : cube::CubeApp("apptemplate", 30) {}

bool AppTemplate::loop() {
    // Hue ranges from 0 to 360.
    static float hue = 0.0F;
    hue += 2.0F;
    if (hue >= 360.0F) {
        hue -= 360.0F;
    }

    const cube::Color textColor = cube::Color::fromHSV(hue, 1.0F, 1.0F);

    // Clear the previous frame.
    clear();

    // Draw each face's name, centred, to show the cube layout.
    using cube::ScreenNumber;
    const cube::Vec2i centered{cube::Font::centered, cube::Font::centered};
    drawText(ScreenNumber::front,  centered, textColor, "0-Front");
    drawText(ScreenNumber::right,  centered, textColor, "1-Right");
    drawText(ScreenNumber::back,   centered, textColor, "2-Back");
    drawText(ScreenNumber::left,   centered, textColor, "3-Left");
    drawText(ScreenNumber::top,    centered, textColor, "4-Top");
    drawText(ScreenNumber::bottom, centered, textColor, "5-Bottom");

    // Returning true presents this frame and continues; false requests a clean
    // shutdown. There is no render() call any more — the runtime presents.
    return true;
}
