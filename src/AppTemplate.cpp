#include "AppTemplate.h"
#include <iostream>

AppTemplate::AppTemplate(std::string serverUri) : CubeApplication(30, serverUri, "AppTemplate") {
    // Initialization code
    // The second parameter to CubeApplication is typical for application ID/type.
    std::cout << "AppTemplate Initialized. Connecting to: " << serverUri << std::endl;
}

bool AppTemplate::loop() {
    // Main loop code. Return true if successful, false to exit.
    
    // Example: access the 'matrix' pointer provided by CubeApplication
    // matrix->fill({0,0,0});
    // matrix->setPixel(0,0,0, {255,0,0});
    // matrix->swapBuffers();
    
    // Do not loop too tightly if there are no updates or you might consume 100% CPU
    sleep(1);
    
    // Returning true tells the underlying threaded engine to continue looping
    return true;
}
