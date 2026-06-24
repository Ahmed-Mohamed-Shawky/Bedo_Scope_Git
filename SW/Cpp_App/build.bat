@echo off
setlocal

echo ==============================================
echo   Bedo Scope Backend - Automated Build Script
echo ==============================================

:: Find vcvarsall.bat automatically
set "vcvars="
for /f "usebackq tokens=*" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do (
  set "vcvars=%%i\VC\Auxiliary\Build\vcvarsall.bat"
)

if not exist "%vcvars%" (
    echo [ERROR] Visual Studio C++ Compiler not found!
    echo Please install the "Desktop development with C++" workload using the Visual Studio Installer.
    pause
    exit /b 1
)

echo [INFO] Found C++ Compiler: "%vcvars%"
call "%vcvars%" x64 >nul

:: Set Paths
set "CYPRESS_INC=C:\Program Files (x86)\Cypress\EZ-USB FX3 SDK\1.3\library\cpp\inc"
set "CYPRESS_LIB=C:\Program Files (x86)\Cypress\EZ-USB FX3 SDK\1.3\library\cpp\lib\x64"

echo [INFO] Compiling main.cpp and mongoose.c...
cl.exe /EHsc /O2 /I"%CYPRESS_INC%" main.cpp mongoose.c /link /LIBPATH:"%CYPRESS_LIB%" CyAPI.lib SetupAPI.lib ws2_32.lib /OUT:BedoScope_Backend.exe

if %errorlevel% neq 0 (
    echo [ERROR] Compilation failed!
    pause
    exit /b %errorlevel%
)

echo [SUCCESS] Build complete! Executable generated: BedoScope_Backend.exe
echo.
pause
