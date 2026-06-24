cmake_minimum_required(VERSION 3.10)
project(BedoScope_Async_Dumper)

set(CMAKE_CXX_STANDARD 14)

# Path to Cypress FX3 SDK
set(CYPRESS_SDK_ROOT "C:/Program Files (x86)/Cypress/EZ-USB FX3 SDK/1.3")

# Include Directories
include_directories("${CYPRESS_SDK_ROOT}/library/cpp/inc")

# Executable
add_executable(bedo_scope_dumper main.cpp mongoose.c)

# Libraries
# Link against CyAPI.lib (assuming 64-bit build)
target_link_libraries(bedo_scope_dumper 
    "${CYPRESS_SDK_ROOT}/library/cpp/lib/x64/CyAPI.lib"
    SetupAPI
    ws2_32
)
