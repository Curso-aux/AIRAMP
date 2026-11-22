@echo off
set "ANDROID_HOME=%LOCALAPPDATA%\Android\Sdk"
set "ANDROID_SDK_ROOT=%LOCALAPPDATA%\Android\Sdk"
set "ANDROID_AVD_HOME=%USERPROFILE%\.android\avd"
cd /d "%LOCALAPPDATA%\Android\Sdk\emulator"
start emulator.exe -avd Pixel_10_Pro_XL
