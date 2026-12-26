@echo off
setlocal
if not exist "%~dp0DeepShelter.exe" goto missing
if not exist "%~dp0DeepShelter.pck" goto missing
start "" "%~dp0DeepShelter.exe" --rendering-method gl_compatibility --windowed --resolution 1024x640
exit /b %errorlevel%

:missing
echo Extract the whole ZIP first. Keep DeepShelter.exe and DeepShelter.pck together.
pause
exit /b 1
